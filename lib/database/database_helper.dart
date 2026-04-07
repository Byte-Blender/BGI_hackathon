import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../services/cloud_sync_service.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();

  static Database? _database;

  DatabaseHelper._init();

  // GET DATABASE
  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    _database = await _initDB('medicines.db');

    return _database!;
  }

  // INITIALIZE DATABASE
  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();

    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 3,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  // CREATE TABLE
  Future _createDB(Database db, int version) async {
    await db.execute('''

      CREATE TABLE medicines (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        name TEXT,
        dosage TEXT,
        frequency TEXT,
        times TEXT,
        notes TEXT,
        compartmentNumber INTEGER NOT NULL DEFAULT 0,
        takenStatus TEXT NOT NULL DEFAULT 'not taken',
        snoozeCount INTEGER NOT NULL DEFAULT 0
      )

    ''');

    await db.execute('''
      CREATE TABLE medicine_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medicineId INTEGER NOT NULL,
        medicineName TEXT NOT NULL,
        dosage TEXT NOT NULL,
        compartmentNumber INTEGER NOT NULL DEFAULT 0,
        scheduledDateTime TEXT NOT NULL,
        actionDateTime TEXT NOT NULL,
        status TEXT NOT NULL,
        snoozeCount INTEGER NOT NULL DEFAULT 0,
        notes TEXT DEFAULT ''
      )
    ''');
  }

  // MIGRATE EXISTING TABLE
  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
        "ALTER TABLE medicines ADD COLUMN compartmentNumber INTEGER NOT NULL DEFAULT 0",
      );
      await db.execute(
        "ALTER TABLE medicines ADD COLUMN takenStatus TEXT NOT NULL DEFAULT 'not taken'",
      );
      await db.execute(
        "ALTER TABLE medicines ADD COLUMN snoozeCount INTEGER NOT NULL DEFAULT 0",
      );
    }

    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS medicine_history (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          medicineId INTEGER NOT NULL,
          medicineName TEXT NOT NULL,
          dosage TEXT NOT NULL,
          compartmentNumber INTEGER NOT NULL DEFAULT 0,
          scheduledDateTime TEXT NOT NULL,
          actionDateTime TEXT NOT NULL,
          status TEXT NOT NULL,
          snoozeCount INTEGER NOT NULL DEFAULT 0,
          notes TEXT DEFAULT ''
        )
      ''');
    }
  }

  Map<String, dynamic> _normalizeMedicine(
    Map<String, dynamic> medicine, {
    int? id,
  }) {
    final safeMedicine = Map<String, dynamic>.from(medicine);
    if (id != null) {
      safeMedicine['id'] = id;
    }

    safeMedicine['name'] = safeMedicine['name']?.toString() ?? '';
    safeMedicine['dosage'] = safeMedicine['dosage']?.toString() ?? '';
    safeMedicine['frequency'] = safeMedicine['frequency']?.toString() ?? '';
    safeMedicine['times'] = safeMedicine['times']?.toString() ?? '';
    safeMedicine['notes'] = safeMedicine['notes']?.toString() ?? '';
    safeMedicine['compartmentNumber'] =
        int.tryParse(safeMedicine['compartmentNumber']?.toString() ?? '') ?? 0;
    safeMedicine['takenStatus'] =
        safeMedicine['takenStatus']?.toString().trim().isNotEmpty == true
        ? safeMedicine['takenStatus'].toString()
        : 'not taken';
    safeMedicine['snoozeCount'] =
        int.tryParse(safeMedicine['snoozeCount']?.toString() ?? '') ?? 0;

    return safeMedicine;
  }

  // INSERT MEDICINE (Local + Cloud Sync)
  Future<int> insertMedicine(Map<String, dynamic> medicine) async {
    final db = await instance.database;

    final safeMedicine = _normalizeMedicine(medicine);

    try {
      print("DEBUG: Inserting into local DB:");
      safeMedicine.forEach(
        (k, v) => print("  $k: $v (type: ${v.runtimeType})"),
      );

      final id = await db.insert('medicines', safeMedicine);

      // Sync to cloud with the assigned ID (use the safe map)
      safeMedicine['id'] = id;
      await CloudSyncService.instance.syncMedicine(safeMedicine);

      return id;
    } catch (e, st) {
      print("ERROR during DB insert: $e\n$st");
      rethrow;
    }
  }

  // UPDATE MEDICINE (Local + Cloud Sync)
  Future<int> updateMedicine(int id, Map<String, dynamic> medicine) async {
    final db = await instance.database;

    final safeMedicine = _normalizeMedicine(medicine, id: id);

    try {
      print("DEBUG: Updating local DB id=$id with:");
      safeMedicine.forEach(
        (k, v) => print("  $k: $v (type: ${v.runtimeType})"),
      );

      final result = await db.update(
        'medicines',
        safeMedicine,
        where: 'id = ?',
        whereArgs: [id],
      );

      // Sync to cloud using the safe map
      await CloudSyncService.instance.syncMedicine(safeMedicine);

      return result;
    } catch (e, st) {
      print("ERROR during DB update: $e\n$st");
      rethrow;
    }
  }

  // GET ALL MEDICINES
  Future<List<Map<String, dynamic>>> getMedicines() async {
    final db = await instance.database;

    return await db.query('medicines', orderBy: 'times ASC');
  }

  Future<List<int>> getAvailableCompartments({int? excludingMedicineId}) async {
    final medicines = await getMedicines();
    final occupied = <int>{};

    for (final medicine in medicines) {
      final medicineId = medicine['id'] as int?;
      if (excludingMedicineId != null && medicineId == excludingMedicineId) {
        continue;
      }

      final compartment =
          int.tryParse(medicine['compartmentNumber']?.toString() ?? '') ?? 0;
      if (compartment >= 1 && compartment <= 6) {
        occupied.add(compartment);
      }
    }

    return [
      1,
      2,
      3,
      4,
      5,
      6,
    ].where((compartment) => !occupied.contains(compartment)).toList();
  }

  Future<Map<String, dynamic>?> getMedicineByAlarmId(int alarmId) async {
    final medicines = await getMedicines();

    for (final medicine in medicines) {
      final medicineId = medicine['id'] as int?;
      if (medicineId == null) continue;

      final times = medicine['times']
          .toString()
          .split(',')
          .map((e) => e.trim())
          .toList();

      for (int i = 0; i < times.length; i++) {
        if (medicineId * 1000 + i == alarmId) {
          return medicine;
        }
      }
    }

    return null;
  }

  Future<void> markMedicinePendingForAlarmId(int alarmId) async {
    final medicine = await getMedicineByAlarmId(alarmId);
    if (medicine == null) return;

    final id = medicine['id'] as int;
    final updatedMedicine = Map<String, dynamic>.from(medicine)
      ..['takenStatus'] = 'not taken'
      ..['snoozeCount'] = 0;
    await updateMedicine(id, updatedMedicine);
  }

  Future<void> markMedicineTakenForAlarmId(int alarmId) async {
    final medicine = await getMedicineByAlarmId(alarmId);
    if (medicine == null) return;

    final id = medicine['id'] as int;
    final updatedMedicine = Map<String, dynamic>.from(medicine)
      ..['takenStatus'] = 'taken';
    await updateMedicine(id, updatedMedicine);
  }

  Future<void> markMedicineNotTakenForAlarmId(int alarmId) async {
    final medicine = await getMedicineByAlarmId(alarmId);
    if (medicine == null) return;

    final id = medicine['id'] as int;
    final updatedMedicine = Map<String, dynamic>.from(medicine)
      ..['takenStatus'] = 'not taken';
    await updateMedicine(id, updatedMedicine);
  }

  Future<int> incrementSnoozeCountForAlarmId(int alarmId) async {
    final medicine = await getMedicineByAlarmId(alarmId);
    if (medicine == null) return 0;

    final id = medicine['id'] as int;
    final currentCount =
        int.tryParse(medicine['snoozeCount']?.toString() ?? '') ?? 0;
    final updatedMedicine = Map<String, dynamic>.from(medicine)
      ..['snoozeCount'] = currentCount + 1;
    await updateMedicine(id, updatedMedicine);
    return currentCount + 1;
  }

  Future<Map<String, dynamic>?> getMedicineAndTimeByAlarmId(int alarmId) async {
    final medicines = await getMedicines();

    for (final medicine in medicines) {
      final medicineId = medicine['id'] as int?;
      if (medicineId == null) continue;

      final times = medicine['times']
          .toString()
          .split(',')
          .map((e) => e.trim())
          .toList();

      for (int i = 0; i < times.length; i++) {
        if (medicineId * 1000 + i == alarmId) {
          return {'medicine': medicine, 'time': times[i], 'timeIndex': i};
        }
      }
    }

    return null;
  }

  Future<int> insertMedicineHistory(Map<String, dynamic> history) async {
    final db = await instance.database;

    final safeHistory = Map<String, dynamic>.from(history);
    safeHistory['medicineId'] =
        int.tryParse(safeHistory['medicineId']?.toString() ?? '') ?? 0;
    safeHistory['medicineName'] = safeHistory['medicineName']?.toString() ?? '';
    safeHistory['dosage'] = safeHistory['dosage']?.toString() ?? '';
    safeHistory['compartmentNumber'] =
        int.tryParse(safeHistory['compartmentNumber']?.toString() ?? '') ?? 0;
    safeHistory['scheduledDateTime'] =
        safeHistory['scheduledDateTime']?.toString() ?? '';
    safeHistory['actionDateTime'] =
        safeHistory['actionDateTime']?.toString() ?? '';
    safeHistory['status'] = safeHistory['status']?.toString() ?? 'not taken';
    safeHistory['snoozeCount'] =
        int.tryParse(safeHistory['snoozeCount']?.toString() ?? '') ?? 0;
    safeHistory['notes'] = safeHistory['notes']?.toString() ?? '';

    return await db.insert('medicine_history', safeHistory);
  }

  Future<void> recordMedicineHistoryForAlarmId({
    required int alarmId,
    required String status,
  }) async {
    final lookup = await getMedicineAndTimeByAlarmId(alarmId);
    if (lookup == null) return;

    final medicine = lookup['medicine'] as Map<String, dynamic>;
    final scheduledTime = lookup['time']?.toString() ?? '';
    final now = DateTime.now();

    final historyEntry = {
      'medicineId': medicine['id'],
      'medicineName': medicine['name'],
      'dosage': medicine['dosage'],
      'compartmentNumber': medicine['compartmentNumber'] ?? 0,
      'scheduledDateTime': _composeScheduledDateTime(scheduledTime),
      'actionDateTime': now.toIso8601String(),
      'status': status,
      'snoozeCount': medicine['snoozeCount'] ?? 0,
      'notes': medicine['notes'] ?? '',
    };

    await insertMedicineHistory(historyEntry);
    await CloudSyncService.instance.syncMedicineHistory(historyEntry);
  }

  String _composeScheduledDateTime(String timeString) {
    final now = DateTime.now();
    try {
      final cleaned = timeString.trim().toUpperCase();

      if (!cleaned.contains('AM') && !cleaned.contains('PM')) {
        final parts = cleaned.split(':');
        final hour = int.parse(parts[0]);
        final minute = int.parse(parts[1]);
        return DateTime(
          now.year,
          now.month,
          now.day,
          hour,
          minute,
        ).toIso8601String();
      }

      final parts = cleaned.split(' ');
      if (parts.length < 2) return now.toIso8601String();

      final hm = parts[0].split(':');
      var hour = int.parse(hm[0]);
      final minute = int.parse(hm[1]);
      final period = parts[1].trim();

      if (period == 'PM' && hour != 12) hour += 12;
      if (period == 'AM' && hour == 12) hour = 0;

      return DateTime(
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      ).toIso8601String();
    } catch (_) {
      return now.toIso8601String();
    }
  }

  Future<List<Map<String, dynamic>>> getMedicineHistory() async {
    final db = await instance.database;

    return await db.query(
      'medicine_history',
      orderBy: 'actionDateTime DESC, id DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getMedicineHistoryForDate(
    DateTime date,
  ) async {
    final history = await getMedicineHistory();
    final dateKey = DateTime(date.year, date.month, date.day);

    return history.where((entry) {
      final action = DateTime.tryParse(
        entry['actionDateTime']?.toString() ?? '',
      );
      if (action == null) return false;
      return action.year == dateKey.year &&
          action.month == dateKey.month &&
          action.day == dateKey.day;
    }).toList();
  }

  // DELETE MEDICINE (Local + Cloud Sync)
  Future<int> deleteMedicine(int id) async {
    final db = await instance.database;

    final result = await db.delete(
      'medicines',
      where: 'id = ?',
      whereArgs: [id],
    );

    // Delete from cloud
    await CloudSyncService.instance.deleteMedicineFromCloud(id);

    return result;
  }

  // SYNC ALL LOCAL MEDICINES TO CLOUD
  Future<bool> syncToCloud() async {
    try {
      print("═══ SYNCING ALL MEDICINES TO CLOUD ═══");
      final medicines = await getMedicines();
      final success = await CloudSyncService.instance.syncAllMedicines(
        medicines,
      );
      print("═══ SYNC COMPLETE ═══");
      return success;
    } catch (e) {
      print("✗ Error syncing to cloud: $e");
      return false;
    }
  }

  // RESTORE ALL MEDICINES FROM CLOUD
  Future<bool> restoreFromCloud() async {
    try {
      print("═══ RESTORING FROM CLOUD ═══");

      final medicines = await CloudSyncService.instance.getMedicinesFromCloud();

      if (medicines.isEmpty) {
        print("No medicines found in cloud");
        return true;
      }

      final db = await instance.database;

      // Clear local database
      await db.delete('medicines');

      // Insert all medicines from cloud
      for (var medicine in medicines) {
        // Remove Firestore-specific fields that SQLite can't handle
        final safeMedicine = Map<String, dynamic>.from(medicine);
        safeMedicine.remove('lastSyncedAt'); // Remove Timestamp field

        await db.insert('medicines', safeMedicine);
      }

      print("✓ Restored ${medicines.length} medicines from cloud");
      print("═══ RESTORE COMPLETE ═══");
      return true;
    } catch (e) {
      print("✗ Error restoring from cloud: $e");
      return false;
    }
  }

  // CLEAR LOCAL DATABASE
  Future<void> clearLocalDatabase() async {
    final db = await instance.database;
    await db.delete('medicines');
    print("✓ Local database cleared");
  }
}
