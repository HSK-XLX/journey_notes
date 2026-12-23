import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as mobile_db;
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi_db;

class TravelMemory {
  const TravelMemory({required this.id, required this.cityName, required this.province, required this.latitude, required this.longitude, required this.startedAt, required this.mediaCount});

  final String id;
  final String cityName;
  final String province;
  final double latitude;
  final double longitude;
  final DateTime startedAt;
  final int mediaCount;
}

class TravelMedia {
  const TravelMedia({required this.id, required this.tripId, required this.path, required this.name, required this.kind, required this.createdAt, this.exportedAt});

  final String id;
  final String tripId;
  final String path;
  final String name;
  final String kind;
  final DateTime createdAt;
  final DateTime? exportedAt;
}

class TravelStore {
  TravelStore._();
  static final instance = TravelStore._();
  mobile_db.Database? _database;

  Future<mobile_db.Database> get database async {
    if (_database != null) return _database!;
    if (Platform.isWindows) ffi_db.sqfliteFfiInit();
    final documents = await getApplicationDocumentsDirectory();
    final file = p.join(documents.path, 'journey_notes.sqlite');
    final factory = Platform.isWindows ? ffi_db.databaseFactoryFfi : mobile_db.databaseFactory;
    _database = await factory.openDatabase(file, options: mobile_db.OpenDatabaseOptions(version: 1, onCreate: (db, _) async {
      await db.execute('CREATE TABLE trips (id TEXT PRIMARY KEY, city_name TEXT NOT NULL, province TEXT NOT NULL, latitude REAL NOT NULL, longitude REAL NOT NULL, started_at TEXT NOT NULL)');
      await db.execute('CREATE TABLE media (id TEXT PRIMARY KEY, trip_id TEXT NOT NULL, path TEXT NOT NULL, name TEXT NOT NULL, kind TEXT NOT NULL, created_at TEXT NOT NULL, exported_at TEXT, FOREIGN KEY(trip_id) REFERENCES trips(id) ON DELETE CASCADE)');
      await db.execute('CREATE INDEX media_trip_idx ON media(trip_id)');
    }));
    await _database!.execute('PRAGMA foreign_keys = ON');
    return _database!;
  }

  Future<String> createTrip({required String id, required String city, required String province, required double latitude, required double longitude}) async {
    final db = await database;
    final existing = await db.query('trips', where: 'city_name = ? AND province = ?', whereArgs: [city, province], limit: 1);
    if (existing.isNotEmpty) return existing.first['id']! as String;
    await db.insert('trips', {'id': id, 'city_name': city, 'province': province, 'latitude': latitude, 'longitude': longitude, 'started_at': DateTime.now().toIso8601String()});
    return id;
  }

  Future<List<TravelMemory>> memories() async {
    final db = await database;
    final rows = await db.rawQuery('SELECT trips.*, COUNT(media.id) AS media_count FROM trips LEFT JOIN media ON media.trip_id = trips.id GROUP BY trips.id ORDER BY trips.started_at DESC');
    return rows.map((row) => TravelMemory(id: row['id']! as String, cityName: row['city_name']! as String, province: row['province']! as String, latitude: row['latitude']! as double, longitude: row['longitude']! as double, startedAt: DateTime.parse(row['started_at']! as String), mediaCount: row['media_count']! as int)).toList();
  }

  Future<List<TravelMedia>> mediaFor(String tripId) async {
    final db = await database;
    final rows = await db.query('media', where: 'trip_id = ?', whereArgs: [tripId], orderBy: 'created_at DESC');
    return rows.map((row) => TravelMedia(id: row['id']! as String, tripId: row['trip_id']! as String, path: row['path']! as String, name: row['name']! as String, kind: row['kind']! as String, createdAt: DateTime.parse(row['created_at']! as String), exportedAt: row['exported_at'] == null ? null : DateTime.parse(row['exported_at']! as String))).toList();
  }

  Future<void> addMedia(TravelMedia media) async {
    final db = await database;
    await db.insert('media', {'id': media.id, 'trip_id': media.tripId, 'path': media.path, 'name': media.name, 'kind': media.kind, 'created_at': media.createdAt.toIso8601String()});
  }

  Future<void> markMediaExported(String mediaId) async {
    final db = await database;
    await db.update('media', {'exported_at': DateTime.now().toIso8601String()}, where: 'id = ?', whereArgs: [mediaId]);
  }

  Future<void> deleteTrip(String tripId) async {
    final db = await database;
    final records = await db.query('media', columns: ['id', 'path'], where: 'trip_id = ?', whereArgs: [tripId]);
    for (final record in records) {
      final file = File(record['path']! as String);
      if (await file.exists()) await file.delete();
      await db.delete('media', where: 'id = ?', whereArgs: [record['id']]);
    }
    await db.delete('trips', where: 'id = ?', whereArgs: [tripId]);
  }
}
