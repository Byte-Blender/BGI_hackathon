import 'package:flutter/material.dart';
import '../services/cloud_sync_service.dart';

class LinkCaretakerScreen extends StatefulWidget {
  const LinkCaretakerScreen({super.key});

  @override
  State<LinkCaretakerScreen> createState() => _LinkCaretakerScreenState();
}

class _LinkCaretakerScreenState extends State<LinkCaretakerScreen> {
  final TextEditingController caretakerEmailController = TextEditingController();
  bool isSaving = false;

  @override
  void dispose() {
    caretakerEmailController.dispose();
    super.dispose();
  }

  Future<void> _linkCaretaker() async {
    final email = caretakerEmailController.text.trim();
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter the caretaker email')),
      );
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      final success = await CloudSyncService.instance.addCaretakerByEmail(email);
      if (!mounted) return;

