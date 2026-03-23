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

