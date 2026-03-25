import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import 'add_medicine_screen.dart';

class MedicinesScreen extends StatefulWidget {
  const MedicinesScreen({super.key});

  @override
  State<MedicinesScreen> createState() => _MedicinesScreenState();
}

class _MedicinesScreenState extends State<MedicinesScreen> {
  List<Map<String, dynamic>> medicines = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchMedicines();
  }

  Future<void> fetchMedicines() async {
    try {
      setState(() {
        isLoading = true;
      });

      final data = await DatabaseHelper.instance.getMedicines();

      setState(() {
        medicines = data;
        isLoading = false;
      });
    } catch (e) {
      print("ERROR FETCHING MEDICINES: $e");
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> deleteMedicine(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Medicine?"),
        content: const Text(
          "This action cannot be undone. Are you sure you want to delete this medicine?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await DatabaseHelper.instance.deleteMedicine(id);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Medicine deleted successfully"),
              backgroundColor: Colors.red,
            ),
          );

          fetchMedicines();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Error deleting medicine: $e"),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

