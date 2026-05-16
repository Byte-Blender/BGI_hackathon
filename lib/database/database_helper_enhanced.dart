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

