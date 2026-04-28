import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/database_helper.dart';
import '../services/cloud_sync_service.dart';
import '../services/alarm_service.dart';
import 'dashboard_screen.dart';
import 'caretaker_select_owner_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {

  // Controllers
  final TextEditingController emailController =
  TextEditingController();

  final TextEditingController passwordController =
  TextEditingController();

  String selectedRole = 'patient';

  DateTime _parseTime(String time) {
    final now = DateTime.now();

    try {
      final cleaned = time.trim().toUpperCase();

      if (!cleaned.contains('AM') && !cleaned.contains('PM')) {
        final parts = cleaned.split(':');
        final hour = int.parse(parts[0]);
        final minute = int.parse(parts[1]);
        return DateTime(now.year, now.month, now.day, hour, minute);
      }

      final parts = cleaned.split(' ');
      if (parts.length < 2) return now;

      final hm = parts[0].split(':');
      var hour = int.parse(hm[0]);
      final minute = int.parse(hm[1]);
      final period = parts[1].trim();

      if (period == 'PM' && hour != 12) hour += 12;
      if (period == 'AM' && hour == 12) hour = 0;

      return DateTime(now.year, now.month, now.day, hour, minute);
    } catch (e) {
      print('TIME PARSE ERROR: $e for time: $time');
      return now;
    }
  }

  Future<void> _restoreCloudDataAndReschedule() async {
    final localMedicines = await DatabaseHelper.instance.getMedicines();
    print('📱 Local medicines count: ${localMedicines.length}');

    if (localMedicines.isNotEmpty) {
      print('Local medicines already exist, skipping cloud restore');
      return;
    }

    print('☁️ No local medicines found, attempting to restore from Firestore...');

    final restored = await DatabaseHelper.instance.restoreFromCloud();
    print('📥 Restore result: $restored');

    if (!restored) {
      print('Cloud restore failed or found no medicines');
      return;
    }

    final medicines = await DatabaseHelper.instance.getMedicines();
    print('📊 Restored ${medicines.length} medicines from cloud');

    for (var medicine in medicines) {
      final times = medicine['times'].toString().split(',').map((e) => e.trim()).toList();

      for (var i = 0; i < times.length; i++) {
        final alarmTime = _parseTime(times[i]);
        if (alarmTime.isBefore(DateTime.now())) continue;

        final alarmId = (medicine['id'] as int) * 1000 + i;
        print('⏰ Scheduling alarm $alarmId for ${medicine['name']}');

        await AlarmService.instance.setAlarm(
          id: alarmId,
          title: 'Medicine Reminder',
          body: '${medicine['name']} - ${medicine['dosage']}',
          alarmTime: alarmTime,
        );
      }
    }
    print('✓ All alarms rescheduled successfully');
  }

  // Login Function
  Future<void> loginUser() async {
    try {
      // Basic validation
      final email = emailController.text.trim();
      final password = passwordController.text.trim();
      if (email.isEmpty || password.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter email and password')),
        );
        return;
      }

      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Create/update user profile in Firestore (non-blocking)
      try {
        await CloudSyncService.instance.createUserProfile();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Warning: could not sync profile to Firestore: $e")),
        );
      }

      // Save selected role to SharedPreferences for persistent login
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_role', selectedRole);
        print('✓ Saved user role: $selectedRole');
      } catch (e) {
        print('✗ Error saving role: $e');
      }

      // Success Message
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Login Successful"),
        ),
      );

      if (selectedRole == 'patient') {
        // Show loading dialog
        if (mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => AlertDialog(
              title: const Text('Restoring data...'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Loading your medicines from cloud...'),
                ],
              ),
            ),
          );
        }

        // Attempt restore
        try {
          print('🔄 Starting cloud restore for patient...');
          await _restoreCloudDataAndReschedule();
          print('✓ Cloud restore completed');
        } catch (e) {
          print('✗ Error during restore: $e');
        }

        if (mounted) {
          Navigator.pop(context); // Close loading dialog
        }

        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => const DashboardScreen(),
            ),
          );
        }
        return;
      }

      final choice = await showDialog<String?>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Caretaker mode'),
          content: const Text('Open the caretaker view to select a patient.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'patient'),
              child: const Text('Continue'),
            ),
          ],
        ),
      );

      if (choice == 'patient') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => const CaretakerSelectOwnerScreen(),
          ),
        );
      } else {
        // default to dashboard
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => const DashboardScreen(),
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Authentication error: ${e.message}')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Login Failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(

      backgroundColor: Colors.white,

      body: SafeArea(

        child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 30,
            ),

            child: SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: MediaQuery.of(context).size.height - MediaQuery.of(context).padding.vertical,
                ),
                child: IntrinsicHeight(
                  child: Column(

                    mainAxisAlignment: MainAxisAlignment.center,

                    children: [

              // Welcome Text
              const Text(
                "Welcome Back!",
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              // Role Selector
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F8F7),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('Patient'),
                        selected: selectedRole == 'patient',
                        selectedColor: const Color(0xFF11B5AE),
                        labelStyle: TextStyle(
                          color: selectedRole == 'patient' ? Colors.white : Colors.black87,
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) {
                          setState(() {
                            selectedRole = 'patient';
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('Caretaker'),
                        selected: selectedRole == 'caretaker',
                        selectedColor: const Color(0xFF11B5AE),
                        labelStyle: TextStyle(
                          color: selectedRole == 'caretaker' ? Colors.white : Colors.black87,
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) {
                          setState(() {
                            selectedRole = 'caretaker';
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              const Text(
                "Login to continue",
                style: TextStyle(
                  fontSize: 18,
                  color: Colors.grey,
                ),
              ),

              const SizedBox(height: 40),

              // Illustration Icon
              const Icon(
                Icons.health_and_safety,
                size: 120,
                color: Color(0xFF11B5AE),
              ),

              const SizedBox(height: 40),

              // Email Field
              TextField(

                controller: emailController,

                decoration: InputDecoration(

                  hintText: "Email",

                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),

                  prefixIcon: const Icon(Icons.email),
                ),
              ),

              const SizedBox(height: 20),

              // Password Field
              TextField(

                controller: passwordController,

                obscureText: true,

                decoration: InputDecoration(

                  hintText: "Password",

                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),

                  prefixIcon: const Icon(Icons.lock),

                  suffixIcon: const Icon(Icons.visibility),
                ),
              ),

              const SizedBox(height: 15),

              // Forgot Password
              Align(

                alignment: Alignment.centerRight,

                child: TextButton(

                  onPressed: () {},

                  child: const Text(
                    "Forgot Password?",
                    style: TextStyle(
                      color: Color(0xFF11B5AE),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Login Button
              SizedBox(

                width: double.infinity,
                height: 55,

                child: ElevatedButton(

                  style: ElevatedButton.styleFrom(

                    backgroundColor: const Color(0xFF11B5AE),

                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),

                  onPressed: () {

                    loginUser();
                  },

                  child: const Text(

                    "Login",

                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 30),

              // Divider Text
              const Text(
                "or continue with",
                style: TextStyle(
                  color: Colors.grey,
                ),
              ),

              const SizedBox(height: 20),

              // Google Button
              OutlinedButton(

                style: OutlinedButton.styleFrom(

                  minimumSize: const Size(
                    double.infinity,
                    55,
                  ),

                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),

                onPressed: () {},

                child: const Text(
                  "Continue with Google",
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.black,
                  ),
                ),
              ),

              const SizedBox(height: 40),

              // Signup Text
              Row(

                mainAxisAlignment: MainAxisAlignment.center,

                children: [

                  const Text(
                    "Don't have an account?",
                  ),

                  TextButton(

                    onPressed: () {},

                    child: const Text(
                      "Sign Up",
                      style: TextStyle(
                        color: Color(0xFF11B5AE),
                      ),
                    ),
                  ),
                ],
              ),
            ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
  }
}