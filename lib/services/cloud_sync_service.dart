import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class CloudSyncService {
  CloudSyncService._privateConstructor();

  static final CloudSyncService instance =
      CloudSyncService._privateConstructor();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Get current user ID
  String? get _userId => _auth.currentUser?.uid;
  String? get _userEmail => _auth.currentUser?.email;

  String? get _normalizedUserEmail => _userEmail?.trim().toLowerCase();

  // SYNC SINGLE MEDICINE TO FIRESTORE
  Future<bool> syncMedicine(Map<String, dynamic> medicine) async {
    try {
      if (_userId == null) {
        print("⚠ No user logged in, cannot sync medicine");
        return false;
      }

      final medicineId = medicine['id'].toString();

      // Create/update medicine document in Firestore
      await _firestore
          .collection('users')
          .doc(_userId)
          .collection('medicines')
          .doc(medicineId)
          .set({
            'id': medicine['id'],
            'name': medicine['name'],
            'dosage': medicine['dosage'],
            'frequency': medicine['frequency'],
            'times': medicine['times'],
            'notes': medicine['notes'],
            'compartmentNumber':
                int.tryParse(medicine['compartmentNumber']?.toString() ?? '') ??
                0,
            'takenStatus': medicine['takenStatus']?.toString() ?? 'not taken',
            'snoozeCount':
                int.tryParse(medicine['snoozeCount']?.toString() ?? '') ?? 0,
            'lastSyncedAt': FieldValue.serverTimestamp(),
          });

      print("✓ Medicine ${medicine['name']} synced to Firestore");
      return true;
    } catch (e) {
      print("✗ Error syncing medicine: $e");
      return false;
    }
  }

