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

