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

  // SYNC ALL MEDICINES TO FIRESTORE
  Future<bool> syncAllMedicines(List<Map<String, dynamic>> medicines) async {
    try {
      if (_userId == null) {
        print("⚠ No user logged in, cannot sync medicines");
        return false;
      }

      // Use batch write for efficiency
      WriteBatch batch = _firestore.batch();

      for (var medicine in medicines) {
        final medicineId = medicine['id'].toString();
        final docRef = _firestore
            .collection('users')
            .doc(_userId)
            .collection('medicines')
            .doc(medicineId);

        batch.set(docRef, {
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
      }

      await batch.commit();

      print("✓ All ${medicines.length} medicines synced to Firestore");
      return true;
    } catch (e) {
      print("✗ Error syncing all medicines: $e");
      return false;
    }
  }

  // DELETE MEDICINE FROM FIRESTORE
  Future<bool> deleteMedicineFromCloud(int medicineId) async {
    try {
      if (_userId == null) {
        print("⚠ No user logged in, cannot delete medicine from cloud");
        return false;
      }

      await _firestore
          .collection('users')
          .doc(_userId)
          .collection('medicines')
          .doc(medicineId.toString())
          .delete();

      print("✓ Medicine $medicineId deleted from Firestore");
      return true;
    } catch (e) {
      print("✗ Error deleting medicine from cloud: $e");
      return false;
    }
  }

  // SYNC MEDICINE HISTORY ENTRY TO FIRESTORE
  Future<bool> syncMedicineHistory(Map<String, dynamic> historyEntry) async {
    try {
      if (_userId == null) {
        print("⚠ No user logged in, cannot sync medicine history");
        return false;
      }

      await _firestore
          .collection('users')
          .doc(_userId)
          .collection('medicine_history')
          .add({
            'medicineId': historyEntry['medicineId'],
            'medicineName': historyEntry['medicineName'],
            'dosage': historyEntry['dosage'],
            'compartmentNumber': historyEntry['compartmentNumber'] ?? 0,
            'scheduledDateTime': historyEntry['scheduledDateTime'],
            'actionDateTime': historyEntry['actionDateTime'],
            'status': historyEntry['status'],
            'snoozeCount': historyEntry['snoozeCount'] ?? 0,
            'notes': historyEntry['notes'] ?? '',
            'lastSyncedAt': FieldValue.serverTimestamp(),
          });

      print("✓ Medicine history synced to Firestore");
      return true;
    } catch (e) {
      print("✗ Error syncing medicine history: $e");
      return false;
    }
  }

  // GET MEDICINE HISTORY FROM FIRESTORE
  Future<List<Map<String, dynamic>>> getMedicineHistoryFromCloud() async {
    try {
      if (_userId == null) {
        print("⚠ No user logged in, cannot fetch medicine history from cloud");
        return [];
      }

      final snapshot = await _firestore
          .collection('users')
          .doc(_userId)
          .collection('medicine_history')
          .orderBy('actionDateTime', descending: true)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {...data, 'cloudId': doc.id};
      }).toList();
    } catch (e) {
      print("✗ Error fetching medicine history from cloud: $e");
      return [];
    }
  }

  // GET MEDICINE HISTORY FOR A SPECIFIC PATIENT (for caretaker view)
  Future<List<Map<String, dynamic>>> getMedicineHistoryForPatient(String patientUid) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(patientUid)
          .collection('medicine_history')
          .orderBy('actionDateTime', descending: true)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {...data, 'cloudId': doc.id};
      }).toList();
    } catch (e) {
      print("✗ Error fetching medicine history for patient $patientUid: $e");
      return [];
    }
  }

  // GET ALL MEDICINES FROM FIRESTORE
  Future<List<Map<String, dynamic>>> getMedicinesFromCloud() async {
    try {
      if (_userId == null) {
        print("⚠ No user logged in, cannot fetch medicines from cloud");
        return [];
      }

      final snapshot = await _firestore
          .collection('users')
          .doc(_userId)
          .collection('medicines')
          .get();

      final medicines = snapshot.docs
          .map(
            (doc) => {
              ...doc.data(),
              'id': int.parse(doc.id), // Convert ID back to int
            },
          )
          .toList();

      print("✓ Fetched ${medicines.length} medicines from Firestore");
      return medicines;
    } catch (e) {
      print("✗ Error fetching medicines from cloud: $e");
      return [];
    }
  }

  // LISTEN TO REAL-TIME CHANGES IN MEDICINES
  Stream<List<Map<String, dynamic>>> medicinesStream() {
    if (_userId == null) {
      print("⚠ No user logged in, cannot listen to medicines");
      return Stream.empty();
    }

    return _firestore
        .collection('users')
        .doc(_userId)
        .collection('medicines')
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => {...doc.data(), 'id': int.parse(doc.id)})
              .toList();
        });
  }

  // CREATE USER PROFILE IN FIRESTORE
  Future<bool> createUserProfile() async {
    try {
      if (_userId == null) {
        print("⚠ No user logged in, cannot create profile");
        return false;
      }

      await _firestore.collection('users').doc(_userId).set({
        'uid': _userId,
        'email': _userEmail,
        'createdAt': FieldValue.serverTimestamp(),
        'lastUpdated': FieldValue.serverTimestamp(),
        'caretakers': [], // initialize caretakers list
      }, SetOptions(merge: true));

      print("✓ User profile created/updated in Firestore");
      return true;
    } catch (e) {
      print("✗ Error creating user profile: $e");
      return false;
    }
  }

  // GET USER PROFILE
  Future<Map<String, dynamic>?> getUserProfile() async {
    try {
      if (_userId == null) {
        print("⚠ No user logged in, cannot fetch profile");
        return null;
      }

      final doc = await _firestore.collection('users').doc(_userId).get();
      if (doc.exists) {
        print("✓ User profile fetched from Firestore");
        return doc.data();
      }
      return null;
    } catch (e) {
      print("✗ Error fetching user profile: $e");
      return null;
    }
  }

  // ----- CARETAKER / SHARING HELPERS -----

  // Add a caretaker UID to current user's caretakers list
  Future<bool> addCaretaker(String caretakerUid) async {
    try {
      if (_userId == null) {
        print("⚠ No user logged in, cannot add caretaker");
        return false;
      }

      await _firestore.collection('users').doc(_userId).set({
        'caretakers': FieldValue.arrayUnion([caretakerUid]),
      }, SetOptions(merge: true));

      print("✓ Caretaker $caretakerUid added for user $_userId");
      return true;
    } catch (e) {
      print("✗ Error adding caretaker: $e");
      return false;
    }
  }

  // Add a caretaker email to current user's caretakers list
  Future<bool> addCaretakerByEmail(String caretakerEmail) async {
    try {
      if (_userId == null) {
        print("⚠ No user logged in, cannot add caretaker");
        return false;
      }

      final normalizedEmail = caretakerEmail.trim().toLowerCase();
      if (normalizedEmail.isEmpty) {
        return false;
      }

      await _firestore.collection('users').doc(_userId).set({
        'caretakers': FieldValue.arrayUnion([normalizedEmail]),
      }, SetOptions(merge: true));

      print("✓ Caretaker email $normalizedEmail added for user $_userId");
      return true;
    } catch (e) {
      print("✗ Error adding caretaker by email: $e");
      return false;
    }
  }

  // Remove a caretaker UID from current user's caretakers list
  Future<bool> removeCaretaker(String caretakerUid) async {
    try {
      if (_userId == null) {
        print("⚠ No user logged in, cannot remove caretaker");
        return false;
      }

      await _firestore.collection('users').doc(_userId).set({
        'caretakers': FieldValue.arrayRemove([caretakerUid]),
      }, SetOptions(merge: true));

      print("✓ Caretaker $caretakerUid removed for user $_userId");
      return true;
    } catch (e) {
      print("✗ Error removing caretaker: $e");
      return false;
    }
  }

  // Get caretakers list for current user
  Future<List<String>> listCaretakers() async {
    try {
      if (_userId == null) {
        print("⚠ No user logged in, cannot list caretakers");
        return [];
      }

      final doc = await _firestore.collection('users').doc(_userId).get();
      if (!doc.exists) return [];

      final data = doc.data() ?? {};
      final List<dynamic>? caretakers = data['caretakers'] as List<dynamic>?;
      return caretakers?.map((e) => e.toString()).toList() ?? [];
    } catch (e) {
      print("✗ Error listing caretakers: $e");
      return [];
    }
  }

  // Get list of owner profiles for which current user is a caretaker
  Future<List<Map<String, String>>> getOwnersForCaretaker() async {
    try {
      if (_userId == null) {
        print("⚠ No user logged in, cannot fetch owners for caretaker");
        return [];
      }

      final ownersByUid = await _firestore
          .collection('users')
          .where('caretakers', arrayContains: _userId)
          .get();

      final normalizedEmail = _normalizedUserEmail;
      final ownersByEmail = normalizedEmail == null
          ? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]
          : (await _firestore
                    .collection('users')
                    .where('caretakers', arrayContains: normalizedEmail)
                    .get())
                .docs;

      final ownerMap = <String, Map<String, String>>{};

      for (final doc in [...ownersByUid.docs, ...ownersByEmail]) {
        final data = doc.data();
        ownerMap[doc.id] = {
          'uid': doc.id,
          'email': (data['email'] ?? '').toString(),
        };
      }

      final owners = ownerMap.values.toList();

      print("✓ Found ${owners.length} owners for caretaker $_userId");
      return owners;
    } catch (e) {
      print("✗ Error fetching owners for caretaker: $e");
      return [];
    }
  }

  // Live stream of owner profiles for which current user is a caretaker
  Stream<List<Map<String, String>>> watchOwnersForCaretaker() {
    if (_userId == null) {
      print("⚠ No user logged in, cannot watch owners for caretaker");
      return Stream.value([]);
    }

    late final StreamController<List<Map<String, String>>> controller;
    StreamSubscription? uidSubscription;
    StreamSubscription? emailSubscription;

    Future<void> pushLatestOwners() async {
      final owners = await getOwnersForCaretaker();
      if (!controller.isClosed) {
        controller.add(owners);
      }
    }

    controller = StreamController<List<Map<String, String>>>.broadcast(
      onListen: () {
        pushLatestOwners();

        uidSubscription = _firestore
            .collection('users')
            .where('caretakers', arrayContains: _userId)
            .snapshots()
            .listen((_) => pushLatestOwners(), onError: controller.addError);

        final normalizedEmail = _normalizedUserEmail;
        if (normalizedEmail != null && normalizedEmail.isNotEmpty) {
          emailSubscription = _firestore
              .collection('users')
              .where('caretakers', arrayContains: normalizedEmail)
              .snapshots()
              .listen((_) => pushLatestOwners(), onError: controller.addError);
        }
      },
      onCancel: () async {
        await uidSubscription?.cancel();
        await emailSubscription?.cancel();
      },
    );

    return controller.stream;
  }

  // For a patient: return caretaker emails currently linked to the user
  Future<List<String>> getCaretakerLinksForCurrentUser() async {
    try {
      if (_userId == null) {
        return [];
      }

      final doc = await _firestore.collection('users').doc(_userId).get();
      if (!doc.exists) return [];

      final data = doc.data() ?? {};
      final caretakers = (data['caretakers'] as List<dynamic>?) ?? [];
      return caretakers.map((e) => e.toString()).toList();
    } catch (e) {
      print("✗ Error fetching caretaker links: $e");
      return [];
    }
  }

  // For caretakers: fetch medicines of a specific user (owner)
  Future<List<Map<String, dynamic>>> getMedicinesFromCloudForUser(
    String ownerId,
  ) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(ownerId)
          .collection('medicines')
          .get();

      final medicines = snapshot.docs
          .map(
            (doc) => {
              ...doc.data(),
              'id': int.tryParse(doc.id) ?? doc.data()['id'] ?? 0,
            },
          )
          .toList();

      print(
        "✓ Fetched ${medicines.length} medicines for owner $ownerId from Firestore",
      );
      return medicines;
    } catch (e) {
      print("✗ Error fetching medicines for owner $ownerId: $e");
      return [];
    }
  }

  // Stream medicines for a specific owner (real-time updates for caretakers)
  Stream<List<Map<String, dynamic>>> medicinesStreamForUser(String ownerId) {
    return _firestore
        .collection('users')
        .doc(ownerId)
        .collection('medicines')
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map(
                (doc) => {
                  ...doc.data(),
                  'id': int.tryParse(doc.id) ?? doc.data()['id'] ?? 0,
                },
              )
              .toList();
        });
  }

  // For caretakers: stream real-time medicine history updates for a specific patient
  Stream<List<Map<String, dynamic>>> medicineHistoryStreamForUser(String patientUid) {
    return _firestore
        .collection('users')
        .doc(patientUid)
        .collection('medicine_history')
        .orderBy('actionDateTime', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) {
                final data = doc.data();
                return {...data, 'cloudId': doc.id};
              })
              .toList();
        });
  }

  // For caretakers: write/update a medicine under a specific owner's account
  Future<bool> syncMedicineForOwner(
    Map<String, dynamic> medicine,
    String ownerId,
  ) async {
    try {
      final medicineId = medicine['id'].toString();
      await _firestore
          .collection('users')
          .doc(ownerId)
          .collection('medicines')
          .doc(medicineId)
          .set({
            'id': medicine['id'],
            'name': medicine['name'],
            'dosage': medicine['dosage'],
            'frequency': medicine['frequency'],
            'times': medicine['times'],
            'notes': medicine['notes'],
            'lastSyncedAt': FieldValue.serverTimestamp(),
          });

      print(
        "✓ Medicine ${medicine['name']} synced to Firestore for owner $ownerId",
      );
      return true;
    } catch (e) {
      print("✗ Error syncing medicine for owner $ownerId: $e");
      return false;
    }
  }

  // For caretakers: delete a medicine under specific owner
  Future<bool> deleteMedicineFromCloudForOwner(
    int medicineId,
    String ownerId,
  ) async {
    try {
      await _firestore
          .collection('users')
          .doc(ownerId)
          .collection('medicines')
          .doc(medicineId.toString())
          .delete();

      print("✓ Medicine $medicineId deleted from Firestore for owner $ownerId");
      return true;
    } catch (e) {
      print("✗ Error deleting medicine for owner $ownerId: $e");
      return false;
    }
  }

  // BACKUP ALL DATA TO FIRESTORE (Full sync)
  Future<bool> backupAllData(List<Map<String, dynamic>> medicines) async {
    try {
      print("═══ BACKING UP ALL DATA TO FIRESTORE ═══");

      // Create user profile
      await createUserProfile();

      // Sync all medicines
      await syncAllMedicines(medicines);

      print("═══ BACKUP COMPLETE ═══");
      return true;
    } catch (e) {
      print("✗ Error backing up data: $e");
      return false;
    }
  }

  // RESTORE ALL DATA FROM FIRESTORE
  Future<List<Map<String, dynamic>>> restoreAllData() async {
    try {
      print("═══ RESTORING ALL DATA FROM FIRESTORE ═══");

      final medicines = await getMedicinesFromCloud();

      print("═══ RESTORE COMPLETE ═══");
      print("Restored ${medicines.length} medicines");

      return medicines;
    } catch (e) {
      print("✗ Error restoring data: $e");
      return [];
    }
  }
}
