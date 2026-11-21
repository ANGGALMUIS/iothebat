import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/sensor_record.dart';

/// SQLite lokal untuk riwayat suhu dan kelembapan.
class DbService {
  DbService._();
  static final DbService instance = DbService._();

  static const _table = 'sensor_history';
  Database? _db;

  Future<Database> get _database async => _db ??= await _open();

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), 'iot_monitor.db');
    return openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
CREATE TABLE $_table (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  timestamp TEXT NOT NULL,
  temperature REAL NOT NULL,
  humidity REAL NOT NULL
)''');
        await db.execute(
            'CREATE INDEX idx_${_table}_ts ON $_table(timestamp)');
      },
    );
  }

  Future<void> insert(SensorRecord r) async {
    final db = await _database;
    await db.insert(_table, r.toMap());
  }

  /// [limit] data terbaru, urut dari lama ke baru (siap untuk grafik).
  Future<List<SensorRecord>> latest(int limit) async {
    final db = await _database;
    final rows = await db.query(_table, orderBy: 'timestamp DESC', limit: limit);
    return rows.map(SensorRecord.fromMap).toList().reversed.toList();
  }

  /// Semua data sejak [from], urut dari lama ke baru.
  Future<List<SensorRecord>> since(DateTime from) async {
    final db = await _database;
    final rows = await db.query(
      _table,
      where: 'timestamp >= ?',
      whereArgs: [from.toIso8601String()],
      orderBy: 'timestamp ASC',
    );
    return rows.map(SensorRecord.fromMap).toList();
  }

  Future<void> clear() async {
    final db = await _database;
    await db.delete(_table);
  }
}
