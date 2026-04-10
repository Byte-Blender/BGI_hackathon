import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../database/database_helper.dart';
import '../services/alarm_service.dart';

class AddMedicineScreen extends StatefulWidget {
  final Map<String, dynamic>? medicine;

  const AddMedicineScreen({super.key, this.medicine});

  @override
  State<AddMedicineScreen> createState() => _AddMedicineScreenState();
}

class _AddMedicineScreenState extends State<AddMedicineScreen> {
  // Controllers
  final TextEditingController medicineController = TextEditingController();

  final TextEditingController dosageController = TextEditingController();

  final TextEditingController notesController = TextEditingController();

  // Edit Mode Flag
  bool isEdit = false;

  // Dropdown Value
  String frequency = "Twice a day";

  // Selected Date
  DateTime selectedDate = DateTime.now();

  // Time List
  List<String> medicineTimes = [];

  // Custom frequency count controller (1..50)
  final TextEditingController customCountController = TextEditingController();

  // Pill box assignment
  bool addToPillBox = false;
  int? selectedCompartmentNumber;
  List<int> availableCompartments = [1, 2, 3, 4, 5, 6];
  bool loadingCompartments = true;

  // Selected Days
  List<bool> selectedDays = [false, true, true, true, true, true, false];

  final List<String> days = ["S", "M", "T", "W", "T", "F", "S"];

  // PARSE TIME STRING TO DATETIME
  DateTime parseTime(String time) {
    final now = DateTime.now();

    try {
      final cleaned = time.trim().toUpperCase();

      // Handle 24-hour format (HH:MM)
      if (!cleaned.contains('AM') && !cleaned.contains('PM')) {
        final parts = cleaned.split(':');
        int hour = int.parse(parts[0]);
        int minute = int.parse(parts[1]);

        DateTime alarmDateTime = DateTime(
          now.year,
          now.month,
          now.day,
          hour,
          minute,
        );

        // If the time has already passed today, set it for tomorrow
        if (alarmDateTime.isBefore(now)) {
          alarmDateTime = alarmDateTime.add(const Duration(days: 1));
        }

        return alarmDateTime;
      }

      // Handle old 12-hour format for backwards compatibility
      final parts = cleaned.split(' ');
      final hm = parts[0].split(':');

      int hour = int.parse(hm[0]);
      int minute = int.parse(hm[1]);
      final period = parts[1];

      if (period == 'PM' && hour != 12) {
        hour += 12;
      }

      if (period == 'AM' && hour == 12) {
        hour = 0;
      }

      DateTime alarmDateTime = DateTime(
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );

      // If the time has already passed today, set it for tomorrow
      if (alarmDateTime.isBefore(now)) {
        alarmDateTime = alarmDateTime.add(const Duration(days: 1));
      }

      return alarmDateTime;
    } catch (e) {
      print("TIME PARSE ERROR: $e");
      return now.add(const Duration(minutes: 1));
    }
  }

  @override
  void initState() {
    super.initState();

    if (widget.medicine != null) {
      isEdit = true;

      medicineController.text = widget.medicine!['name'];

      dosageController.text = widget.medicine!['dosage'];

      notesController.text = widget.medicine!['notes'];

      frequency = widget.medicine!['frequency'];

      medicineController.text = widget.medicine!['name']?.toString() ?? '';

      dosageController.text = widget.medicine!['dosage']?.toString() ?? '';

      notesController.text = widget.medicine!['notes']?.toString() ?? '';

      frequency = widget.medicine!['frequency']?.toString() ?? frequency;

      medicineTimes = widget.medicine!['times'].toString().split(',');

      // If the stored frequency isn't one of the built-ins, treat it as Custom
      final freq = widget.medicine!['frequency']?.toString() ?? '';
      if (freq.trim().toLowerCase().startsWith('custom')) {
        frequency = 'Custom';
        customCountController.text = medicineTimes.length.toString();
      }
    } else {
      // CREATE DEFAULT TIME SLOTS
      updateTimeSlots(frequency);
    }

    _loadAvailableCompartments();
  }

  @override
  void dispose() {
    medicineController.dispose();
    dosageController.dispose();
    notesController.dispose();
    customCountController.dispose();
    super.dispose();
  }

  // DATE PICKER
  Future<void> pickDate() async {
    DateTime? pickedDate = await showDatePicker(
      context: context,

      initialDate: selectedDate,

      firstDate: DateTime(2024),

      lastDate: DateTime(2030),
    );

    if (pickedDate != null) {
      setState(() {
        selectedDate = pickedDate;
      });
    }
  }

  Future<void> _loadAvailableCompartments() async {
    try {
      final currentMedicineId = widget.medicine?['id'] as int?;
      final compartments = await DatabaseHelper.instance
          .getAvailableCompartments(excludingMedicineId: currentMedicineId);

      if (!mounted) return;

      setState(() {
        availableCompartments = compartments;
        loadingCompartments = false;

        final currentCompartment =
            int.tryParse(
              widget.medicine?['compartmentNumber']?.toString() ?? '',
            ) ??
            0;
        final hasStoredCompartment =
            currentCompartment >= 1 && currentCompartment <= 6;

        if (isEdit && hasStoredCompartment) {
          addToPillBox = true;
          selectedCompartmentNumber = currentCompartment;
          if (!availableCompartments.contains(currentCompartment)) {
            availableCompartments = [
              currentCompartment,
              ...availableCompartments,
            ].toSet().toList()..sort();
          }
        } else if (availableCompartments.isNotEmpty) {
          selectedCompartmentNumber = availableCompartments.first;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loadingCompartments = false;
        availableCompartments = [1, 2, 3, 4, 5, 6];
      });
    }
  }

  // CONVERT 12-HOUR TIME TO 24-HOUR FORMAT
  String convertTo24Hour(String time12) {
    try {
      final parts = time12.trim().split(' ');
      if (parts.length < 2) return time12;

      final timePart = parts[0];
      final period = parts[1].trim().toUpperCase();
      final timeParts = timePart.split(':');

      int hour = int.parse(timeParts[0]);
      int minute = int.parse(timeParts[1]);

      if (period == 'PM' && hour != 12) {
        hour += 12;
      }
      if (period == 'AM' && hour == 12) {
        hour = 0;
      }

      return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return time12;
    }
  }

  // CONVERT 24-HOUR TIME TO 12-HOUR FORMAT FOR DISPLAY
  String convertTo12Hour(String time24) {
    try {
      final parts = time24.split(':');
      int hour = int.parse(parts[0]);
      final minute = parts[1];

      String period = 'AM';
      if (hour >= 12) {
        period = 'PM';
        if (hour > 12) {
          hour -= 12;
        }
      }
      if (hour == 0) {
        hour = 12;
      }

      return '$hour:$minute $period';
    } catch (e) {
      return time24;
    }
  }

  // TIME PICKER
  Future<void> addTime() async {
    TimeOfDay? pickedTime = await showTimePicker(
      context: context,

      initialTime: TimeOfDay.now(),
    );

    if (pickedTime != null) {
      final time12Format = pickedTime.format(context);
      final time24Format = convertTo24Hour(time12Format);

      setState(() {
        medicineTimes.add(time24Format);
      });
    }
  }

  // UPDATE TIME SLOTS BASED ON FREQUENCY
  void updateTimeSlots(String selectedFrequency) {
    int requiredSlots = 1;

    if (selectedFrequency == "Once a day") {
      requiredSlots = 1;
    } else if (selectedFrequency == "Twice a day") {
      requiredSlots = 2;
    } else if (selectedFrequency == "Three times a day") {
      requiredSlots = 3;
    } else if (selectedFrequency == "Weekly") {
      requiredSlots = 1;
    }

    updateTimeSlotsForCount(requiredSlots);
  }

  // Update time slots by explicit count (used for Custom)
  void updateTimeSlotsForCount(int requiredSlots) {
    if (requiredSlots < 1) requiredSlots = 1;
    if (requiredSlots > 50) requiredSlots = 50;

    List<String> updatedTimes = List.from(medicineTimes);

    while (updatedTimes.length < requiredSlots) {
      updatedTimes.add("Select Time");
    }

    while (updatedTimes.length > requiredSlots) {
      updatedTimes.removeLast();
    }

    setState(() {
      medicineTimes = updatedTimes;
    });
  }

  // SAVE MEDICINE
  Future<void> saveMedicine() async {
    if (medicineController.text.isEmpty || dosageController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please fill all required fields")),
      );

      return;
    }

    // VALIDATE ALL TIMINGS SELECTED
    if (medicineTimes.contains("Select Time")) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select all medicine times")),
      );
      return;
    }

    if (addToPillBox) {
      if (availableCompartments.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("No free pill box compartments available"),
          ),
        );
        return;
      }

      if (selectedCompartmentNumber == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please select a compartment number")),
        );
        return;
      }
    }

    final medicineData = {
      'name': medicineController.text,
      'dosage': dosageController.text,
      'frequency': frequency,
      'times': medicineTimes.join(','),
      'notes': notesController.text,
      'compartmentNumber': addToPillBox ? (selectedCompartmentNumber ?? 0) : 0,
      'takenStatus': 'not taken',
      'snoozeCount': 0,
    };
    // Debug: print medicine data types to help diagnose type errors
    try {
      print("DEBUG: Preparing to save medicine with data:");
      medicineData.forEach(
        (k, v) => print("  $k: $v (type: ${v.runtimeType})"),
      );

      // Also print current widget.medicine id when editing
      if (isEdit) {
        print(
          "DEBUG: Editing existing medicine id=${widget.medicine?['id']} (type: ${widget.medicine?['id']?.runtimeType})",
        );
      }

      // Proceed with save
      if (isEdit) {
        // UPDATE EXISTING MEDICINE
        await DatabaseHelper.instance.updateMedicine(
          widget.medicine!['id'],
          medicineData,
        );

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Medicine updated successfully!"),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        // INSERT NEW MEDICINE
        try {
          final insertedId = await DatabaseHelper.instance.insertMedicine(
            medicineData,
          );

          // SET ALARMS FOR EACH MEDICINE TIME
          for (int i = 0; i < medicineTimes.length; i++) {
            final alarmTime = parseTime(medicineTimes[i]);
            final alarmId = insertedId * 1000 + i;
            final displayTime = convertTo12Hour(medicineTimes[i]);

            await AlarmService.instance.setAlarm(
              id: alarmId,
              title: 'Medicine Reminder',
              body: '${medicineController.text} - ${dosageController.text}',
              alarmTime: alarmTime,
            );

            print("ALARM SET FOR: $displayTime AT $alarmTime");
          }
        } catch (e, st) {
          print("ERROR inserting medicine: $e\n$st");
          rethrow;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Medicine added successfully!"),
            backgroundColor: Colors.green,
          ),
        );
      }

      // Clear Fields
      medicineController.clear();
      dosageController.clear();
      notesController.clear();

      // Go Back
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      appBar: AppBar(
        backgroundColor: Colors.white,

        elevation: 0,

        title: Text(
          isEdit ? "Edit Medicine" : "Add Medicine",
          style: const TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),

        iconTheme: const IconThemeData(color: Colors.black),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            // PHOTO SECTION
            Center(
              child: Column(
                children: [
                  Container(
                    height: 120,
                    width: 120,

                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F8F7),

                      shape: BoxShape.circle,

                      border: Border.all(
                        color: const Color(0xFF11B5AE),
                        width: 2,
                      ),
                    ),

                    child: const Icon(
                      Icons.camera_alt,
                      size: 45,
                      color: Color(0xFF11B5AE),
                    ),
                  ),

                  const SizedBox(height: 10),

                  const Text("Add Photo", style: TextStyle(fontSize: 16)),
                ],
              ),
            ),

            const SizedBox(height: 30),

            // MEDICINE NAME
            const Text(
              "Medicine Name",

              style: TextStyle(fontWeight: FontWeight.w600),
            ),

            const SizedBox(height: 10),

            TextField(
              controller: medicineController,

              decoration: InputDecoration(
                hintText: "Paracetamol 500mg",

                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // DOSAGE
            const Text("Dosage", style: TextStyle(fontWeight: FontWeight.w600)),

            const SizedBox(height: 10),

            TextField(
              controller: dosageController,

              decoration: InputDecoration(
                hintText: "1 Tablet",

                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // FREQUENCY
            const Text(
              "Frequency",

              style: TextStyle(fontWeight: FontWeight.w600),
            ),

            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 15),

              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),

                borderRadius: BorderRadius.circular(15),
              ),

              child: DropdownButton(
                value: frequency,

                isExpanded: true,

                underline: const SizedBox(),

                items:
                    [
                      "Once a day",
                      "Twice a day",
                      "Three times a day",
                      "Weekly",
                      "Custom",
                    ].map((item) {
                      return DropdownMenuItem(value: item, child: Text(item));
                    }).toList(),

                onChanged: (value) {
                  setState(() {
                    frequency = value!;
                  });

                  if (value == 'Custom') {
                    // If switching to Custom, initialize count to existing times length (or 1)
                    final currentCount = medicineTimes.isNotEmpty
                        ? medicineTimes.length
                        : 1;
                    customCountController.text = currentCount.toString();
                    updateTimeSlotsForCount(currentCount);
                  } else {
                    updateTimeSlots(value!);
                  }
                },
              ),
            ),

            if (frequency == 'Custom') ...[
              const SizedBox(height: 12),
              const Text(
                'Custom count (1-50)',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: customCountController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        hintText: 'Enter number of times',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      onSubmitted: (val) {
                        int v = int.tryParse(val) ?? 1;
                        if (v < 1) v = 1;
                        if (v > 50) v = 50;
                        customCountController.text = v.toString();
                        updateTimeSlotsForCount(v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF11B5AE),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      int v = int.tryParse(customCountController.text) ?? 1;
                      if (v < 1) v = 1;
                      if (v > 50) v = 50;
                      customCountController.text = v.toString();
                      updateTimeSlotsForCount(v);
                    },
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 14,
                      ),
                      child: Text(
                        'Apply',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 20),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Add to pill box',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Assign this medicine to a free compartment',
              ),
              value: addToPillBox,
              onChanged: loadingCompartments
                  ? null
                  : (value) {
                      setState(() {
                        addToPillBox = value;
                        if (addToPillBox) {
                          selectedCompartmentNumber ??=
                              availableCompartments.isNotEmpty
                              ? availableCompartments.first
                              : null;
                        } else {
                          selectedCompartmentNumber = null;
                        }
                      });
                    },
            ),

            if (addToPillBox) ...[
              const SizedBox(height: 12),
              loadingCompartments
                  ? const Center(child: CircularProgressIndicator())
                  : availableCompartments.isEmpty
                  ? Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: const Text(
                        'No free compartments available in the pill box.',
                        style: TextStyle(color: Colors.red),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Compartment Number',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<int>(
                          initialValue: selectedCompartmentNumber,
                          decoration: InputDecoration(
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          items: availableCompartments
                              .map(
                                (compartment) => DropdownMenuItem<int>(
                                  value: compartment,
                                  child: Text('Compartment $compartment'),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            setState(() {
                              selectedCompartmentNumber = value;
                            });
                          },
                        ),
                      ],
                    ),
            ],

            const SizedBox(height: 20),

            // START DATE
            const Text(
              "Start Date",

              style: TextStyle(fontWeight: FontWeight.w600),
            ),

            const SizedBox(height: 10),

            GestureDetector(
              onTap: pickDate,

              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 18,
                ),

                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),

                  borderRadius: BorderRadius.circular(15),
                ),

                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,

                  children: [
                    Text(
                      "${selectedDate.day}/${selectedDate.month}/${selectedDate.year}",
                    ),

                    const Icon(Icons.calendar_month, color: Color(0xFF11B5AE)),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // TIMES
            const Text("Times", style: TextStyle(fontWeight: FontWeight.w600)),

            const SizedBox(height: 10),

            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: List.generate(medicineTimes.length, (index) {
                return GestureDetector(
                  onTap: () async {
                    TimeOfDay? pickedTime = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.now(),
                    );

                    if (pickedTime != null) {
                      setState(() {
                        medicineTimes[index] = pickedTime.format(context);
                      });
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F8F7),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Text(
                      medicineTimes[index],
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                );
              }),
            ),

            const SizedBox(height: 20),

            // REPEAT
            const Text("Repeat", style: TextStyle(fontWeight: FontWeight.w600)),

            const SizedBox(height: 10),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,

              children: List.generate(days.length, (index) {
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      selectedDays[index] = !selectedDays[index];
                    });
                  },

                  child: Container(
                    height: 45,
                    width: 45,

                    decoration: BoxDecoration(
                      color: selectedDays[index]
                          ? const Color(0xFF11B5AE)
                          : Colors.white,

                      shape: BoxShape.circle,

                      border: Border.all(color: const Color(0xFF11B5AE)),
                    ),

                    child: Center(
                      child: Text(
                        days[index],

                        style: TextStyle(
                          color: selectedDays[index]
                              ? Colors.white
                              : const Color(0xFF11B5AE),

                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),

            const SizedBox(height: 25),

            // NOTES
            const Text(
              "Notes (Optional)",

              style: TextStyle(fontWeight: FontWeight.w600),
            ),

            const SizedBox(height: 10),

            TextField(
              controller: notesController,

              maxLines: 3,

              decoration: InputDecoration(
                hintText: "After food",

                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),

            const SizedBox(height: 35),

            // SAVE BUTTON
            SizedBox(
              width: double.infinity,
              height: 60,

              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF11B5AE),

                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),

                onPressed: () async {
                  await saveMedicine();
                },

                child: const Text(
                  "Save Medicine",

                  style: TextStyle(
                    fontSize: 18,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
