import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/network_measurement.dart';

class DatabaseService {
  static Database? _db;
  static const String _dbName = 'drivetest.db';
  static const int _dbVersion = 5;
  static const String _table = 'measurements';

  static Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  static Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);

    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_table (
        id          TEXT PRIMARY KEY,
        timestamp   TEXT NOT NULL,
        latitude    REAL NOT NULL,
        longitude   REAL NOT NULL,
        altitude    REAL,
        speed       REAL,
        accuracy    REAL,
        networkType TEXT,
        operatorName TEXT,
        cellId      TEXT,
        mcc         TEXT,
        mnc         TEXT,
        lac         TEXT,
        pci         INTEGER,
        rsrp        REAL,
        rsrq        REAL,
        sinr        REAL,
        rssi        REAL,
        cqi         REAL,
        band        INTEGER,
        earfcn      INTEGER,
        battery     INTEGER,
        isSynced    INTEGER DEFAULT 0,
        deviceManufacturer TEXT,
        deviceModel TEXT,
        deviceId TEXT,
        cumulativeKm REAL
        deviceManufacturer TEXT,
        deviceModel TEXT,
        deviceId TEXT,
        cumulativeKm REAL
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_synced ON $_table(isSynced)',
    );
    await db.execute(
      'CREATE INDEX idx_timestamp ON $_table(timestamp)',
    );
    // events table for telemetry/logging
    await db.execute('''
      CREATE TABLE events (
        id TEXT PRIMARY KEY,
        timestamp TEXT NOT NULL,
        type TEXT NOT NULL,
        details TEXT
      )
    ''');
    await db.execute('CREATE INDEX idx_events_type ON events(type)');
  }

  static Future<void> _onUpgrade(Database db, int oldV, int newV) async {
    if (oldV < 2) {
      // Add new columns for v2
      await db.execute('ALTER TABLE $_table ADD COLUMN pci INTEGER');
      await db.execute('ALTER TABLE $_table ADD COLUMN band INTEGER');
    if (oldV < 4) {
      await db.execute('ALTER TABLE $_table ADD COLUMN deviceManufacturer TEXT');
      await db.execute('ALTER TABLE $_table ADD COLUMN deviceModel TEXT');
      await db.execute('ALTER TABLE $_table ADD COLUMN deviceId TEXT');
      await db.execute('ALTER TABLE $_table ADD COLUMN cumulativeKm REAL');
    }
    if (oldV < 5) {
      await db.execute('''
        CREATE TABLE events (
          id TEXT PRIMARY KEY,
          timestamp TEXT NOT NULL,
          type TEXT NOT NULL,
          details TEXT
        )
      ''');
      await db.execute('CREATE INDEX idx_events_type ON events(type)');
    }
      await db.execute('ALTER TABLE $_table ADD COLUMN earfcn INTEGER');

  // Telemetry / events
  static Future<void> logEvent(String type, String? details) async {
    final db = await database;
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    await db.insert(
      'events',
      {
        'id': id,
        'timestamp': DateTime.now().toIso8601String(),
        'type': type,
        'details': details ?? ''
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<List<Map<String, dynamic>>> getEvents({int? limit}) async {
    final db = await database;
    final rows = await db.query('events', limit: limit, orderBy: 'timestamp DESC');
    return rows;
  }
    }
    if (oldV < 3) {
      // Add battery column in v3
      await db.execute('ALTER TABLE $_table ADD COLUMN battery INTEGER');
    }
    if (oldV < 4) {
      await db
          .execute('ALTER TABLE $_table ADD COLUMN deviceManufacturer TEXT');
      await db.execute('ALTER TABLE $_table ADD COLUMN deviceModel TEXT');
      await db.execute('ALTER TABLE $_table ADD COLUMN deviceId TEXT');
      await db.execute('ALTER TABLE $_table ADD COLUMN cumulativeKm REAL');
    }
  }

  // ── CRUD ──────────────────────────────────────────────────────────────────

  static Future<int> insert(NetworkMeasurement m) async {
    final db = await database;
    return db.insert(
      _table,
      m.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<void> insertBatch(List<NetworkMeasurement> items) async {
    final db = await database;
    final batch = db.batch();
    for (final m in items) {
      batch.insert(_table, m.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  static Future<List<NetworkMeasurement>> getAll({
    int? limit,
    String? orderBy,
  }) async {
    final db = await database;
    final rows = await db.query(
      _table,
      limit: limit,
      orderBy: orderBy ?? 'timestamp DESC',
    );
    return rows.map(NetworkMeasurement.fromMap).toList();
  }

  static Future<List<NetworkMeasurement>> getUnsynced() async {
    final db = await database;
    final rows = await db.query(
      _table,
      where: 'isSynced = 0',
      orderBy: 'timestamp ASC',
    );
    return rows.map(NetworkMeasurement.fromMap).toList();
  }

  static Future<void> markAsSynced(List<String> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    final placeholders = ids.map((_) => '?').join(',');
    await db.rawUpdate(
      'UPDATE $_table SET isSynced = 1 WHERE id IN ($placeholders)',
      ids,
    );
  }

  static Future<int> count() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as cnt FROM $_table');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  static Future<int> unsyncedCount() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as cnt FROM $_table WHERE isSynced = 0',
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  static Future<Map<String, dynamic>> getStats() async {
    final db = await database;
    final total = await count();
    final unsynced = await unsyncedCount();
    final rsrpStats = await db.rawQuery(
      'SELECT AVG(rsrp) as avg_rsrp, MIN(rsrp) as min_rsrp, MAX(rsrp) as max_rsrp '
      'FROM $_table WHERE rsrp IS NOT NULL',
    );
    return {
      'total': total,
      'unsynced': unsynced,
      'synced': total - unsynced,
      ...?rsrpStats.firstOrNull,
    };
  }

  static Future<void> deleteAll() async {
    final db = await database;
    await db.delete(_table);
  }

  static Future<void> deleteSynced() async {
    final db = await database;
    await db.delete(_table, where: 'isSynced = 1');
  }
}
