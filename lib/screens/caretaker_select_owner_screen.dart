import 'package:flutter/material.dart';
import '../services/cloud_sync_service.dart';
import 'caretaker_dashboard_screen.dart';

class CaretakerSelectOwnerScreen extends StatefulWidget {
  const CaretakerSelectOwnerScreen({super.key});

  @override
  State<CaretakerSelectOwnerScreen> createState() =>
      _CaretakerSelectOwnerScreenState();
}

class _CaretakerSelectOwnerScreenState
    extends State<CaretakerSelectOwnerScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Patient'),
        backgroundColor: const Color(0xFF11B5AE),
      ),
      body: StreamBuilder<List<Map<String, String>>>(
        stream: CloudSyncService.instance.watchOwnersForCaretaker(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Failed to load patients: ${snapshot.error}'),
            );
          }

          final owners = snapshot.data ?? const <Map<String, String>>[];

          if (owners.isEmpty) {
            return const Center(child: Text('No patients available'));
          }

          return ListView.builder(
            itemCount: owners.length,
            itemBuilder: (context, index) {
              final owner = owners[index];
              return ListTile(
                leading: const Icon(Icons.person),
                title: Text(owner['email'] ?? owner['uid']!),
                subtitle: Text(owner['uid'] ?? ''),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CaretakerDashboardScreen(
                        ownerId: owner['uid']!,
                        ownerEmail: owner['email'] ?? '',
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
