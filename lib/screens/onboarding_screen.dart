import 'package:flutter/material.dart';
import 'login_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {

  // Controls page movement
  final PageController _pageController = PageController();

  // Stores current page index
  int currentPage = 0;

  // List of onboarding pages
  final List<Map<String, dynamic>> onboardingData = [

    {
      "title": "MediAdhere",
      "subtitle1": "Smart Medication.",
      "subtitle2": "Better Health.",
      "icon": Icons.favorite,
    },

    {
      "title": "Never Miss Medicines",
      "subtitle1": "Smart reminders for",
      "subtitle2": "every dose.",
      "icon": Icons.watch_later,
    },

    {
      "title": "Track Your Health",
      "subtitle1": "Monitor adherence",
      "subtitle2": "and improve wellness.",
      "icon": Icons.analytics,
    },
  ];

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: Colors.white,

      body: Column(

        children: [

          // Slider Pages
          Expanded(

            child: PageView.builder(

              controller: _pageController,

              onPageChanged: (index) {

                setState(() {
                  currentPage = index;
                });

              },

              itemCount: onboardingData.length,

              itemBuilder: (context, index) {

                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,

                  children: [

                    // Dynamic Icon
                    Icon(
                      onboardingData[index]["icon"] as IconData,
                      size: 90,
                      color: const Color(0xFF11B5AE),
                    ),

                    const SizedBox(height: 20),

                    // Title
                    Text(
                      onboardingData[index]["title"],
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF11B5AE),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Subtitle line 1
                    Text(
                      onboardingData[index]["subtitle1"],
                      style: const TextStyle(
                        fontSize: 18,
                        color: Colors.black87,
                      ),
                    ),

                    const SizedBox(height: 5),

                    // Subtitle line 2
                    Text(
                      onboardingData[index]["subtitle2"],
                      style: const TextStyle(
                        fontSize: 18,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // Bottom Dots
          Row(
            mainAxisAlignment: MainAxisAlignment.center,

            children: List.generate(

              onboardingData.length,

                  (index) => Container(

                margin: const EdgeInsets.symmetric(horizontal: 5),

                width: currentPage == index ? 14 : 10,
                height: currentPage == index ? 14 : 10,

                decoration: BoxDecoration(
                  color: currentPage == index
                      ? const Color(0xFF11B5AE)
                      : const Color(0xFFB2DFDB),

                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),

          const SizedBox(height: 30),

          // Next Button
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),

            child: SizedBox(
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

                  // If not last page
                  if (currentPage < onboardingData.length - 1) {

                    _pageController.nextPage(

                      duration: const Duration(milliseconds: 400),

                      curve: Curves.easeInOut,
                    );

                  }

                  // Last page → Login Screen
                  else {

                    Navigator.push(

                      context,

                      MaterialPageRoute(

                        builder: (context) => const LoginScreen(),
                      ),
                    );
                  }
                },

                child: Text(

                  currentPage == onboardingData.length - 1
                      ? "Get Started"
                      : "Go Ahead",

                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 40),
        ],
      ),
    );
  }
}