import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/app_event.dart';
import '../models/alert_event.dart';
import '../models/caregiver.dart';
import '../models/health_insight.dart';
import '../models/sensor_reading.dart';

/// Local storage for events, sensor history, caregivers and AI reports.
///
/// On Android/iOS this is backed by SQLite. The browser has no SQLite, so the
/// same API is served from an in-memory store instead of failing at startup.
/// A broadcast [changes] stream lets providers refresh without tight coupling.
class StorageService {
  Database? _db;

  final List<Map<String, Object?>> _webEvents = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _webReadings = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _webCaregivers = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _webReports = <Map<String, Object?>>[];
  int _webId = 0;

  bool _webReady = false;

  final StreamController<void> _changes = StreamController<void>.broadcast();

  Stream<void> get changes => _changes.stream;

  bool get isWeb => kIsWeb;

  Database get _database {
    final Database? db = _db;
    if (db == null) {
      throw StateError('StorageService has not been initialised.');
    }
    return db;
  }

  Future<void> init() async {
    if (_db != null || _webReady) return;
    if (kIsWeb) {
      _webReady = true;
      return;
    }
    final String dir = await getDatabasesPath();
    final String path = p.join(dir, 'eldercare_one.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (Database db, int version) async {
        await db.execute('''
          CREATE TABLE app_events(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            type TEXT NOT NULL,
            source TEXT,
            description TEXT,
            timestamp INTEGER NOT NULL,
            notification_status TEXT,
            acknowledged INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE sensor_readings(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            timestamp INTEGER NOT NULL,
            heart_rate INTEGER,
            spo2 REAL,
            accel_x REAL,
            accel_y REAL,
            accel_z REAL,
            gyro_x REAL,
            gyro_y REAL,
            gyro_z REAL,
            motion TEXT,
            signal_quality TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE caregivers(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            phone TEXT NOT NULL,
            relationship TEXT,
            is_primary INTEGER NOT NULL DEFAULT 0,
            priority INTEGER NOT NULL DEFAULT 1
          )
        ''');
        await db.execute('''
          CREATE TABLE ai_reports(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            classification TEXT,
            summary TEXT,
            payload TEXT NOT NULL,
            timestamp INTEGER NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_events_timestamp ON app_events(timestamp)',
        );
        await db.execute(
          'CREATE INDEX idx_readings_timestamp ON sensor_readings(timestamp)',
        );
      },
    );
  }

  void _emit() {
    if (!_changes.isClosed) {
      _changes.add(null);
    }
  }

  // ---------------------------------------------------------------------------
  // Events / history
  // ---------------------------------------------------------------------------

  Future<void> insertEvent(AppEvent event) async {
    final Map<String, Object?> map = event.toMap()..remove('id');
    if (kIsWeb) {
      _webId++;
      _webEvents.add(<String, Object?>{...map, 'id': _webId});
      _emit();
      return;
    }
    await _database.insert('app_events', map);
    _emit();
  }

  Future<void> insertAlertEvent(AlertEvent alert) async {
    final AppEventType type = alert.isSos
        ? AppEventType.sosHardware
        : (alert.isFall ? AppEventType.possibleFall : AppEventType.otherAlert);
    await insertEvent(
      AppEvent(
        type: type,
        source: alert.source,
        description: alert.isSos
            ? 'SOS event received from the physical device.'
            : 'Alert "${alert.type}" received from the device.',
        timestamp: alert.receivedAt,
        notificationStatus: 'none',
      ),
    );
  }

  Future<List<AppEvent>> queryEvents({
    AppEventType? type,
    DateTime? from,
    DateTime? to,
    int limit = 300,
  }) async {
    if (kIsWeb) {
      final List<Map<String, Object?>> rows = _webEvents.where((
        Map<String, Object?> row,
      ) {
        if (type != null && row['type']?.toString() != type.name) return false;
        final int ts = (row['timestamp'] as num?)?.toInt() ?? 0;
        if (from != null && ts < from.millisecondsSinceEpoch) return false;
        if (to != null && ts > to.millisecondsSinceEpoch) return false;
        return true;
      }).toList()
        ..sort(
          (Map<String, Object?> a, Map<String, Object?> b) =>
              ((b['timestamp'] as num?)?.toInt() ?? 0)
                  .compareTo((a['timestamp'] as num?)?.toInt() ?? 0),
        );
      return rows.take(limit).map(AppEvent.fromMap).toList();
    }

    final List<String> where = <String>[];
    final List<Object?> args = <Object?>[];
    if (type != null) {
      where.add('type = ?');
      args.add(type.name);
    }
    if (from != null) {
      where.add('timestamp >= ?');
      args.add(from.millisecondsSinceEpoch);
    }
    if (to != null) {
      where.add('timestamp <= ?');
      args.add(to.millisecondsSinceEpoch);
    }
    final List<Map<String, Object?>> rows = await _database.query(
      'app_events',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'timestamp DESC',
      limit: limit,
    );
    return rows.map(AppEvent.fromMap).toList();
  }

  // ---------------------------------------------------------------------------
  // Sensor readings
  // ---------------------------------------------------------------------------

  Future<void> insertReading(SensorReading reading) async {
    final Map<String, Object?> map = reading.toMap()..remove('id');
    if (kIsWeb) {
      _webId++;
      _webReadings.add(<String, Object?>{...map, 'id': _webId});
      _emit();
      return;
    }
    await _database.insert('sensor_readings', map);
    _emit();
  }

  Future<List<SensorReading>> recentReadings({int limit = 120}) async {
    if (kIsWeb) {
      final List<Map<String, Object?>> rows =
          List<Map<String, Object?>>.from(_webReadings)
            ..sort(
              (Map<String, Object?> a, Map<String, Object?> b) =>
                  ((b['timestamp'] as num?)?.toInt() ?? 0)
                      .compareTo((a['timestamp'] as num?)?.toInt() ?? 0),
            );
      return rows
          .take(limit)
          .map(SensorReading.fromMap)
          .toList()
          .reversed
          .toList();
    }

    final List<Map<String, Object?>> rows = await _database.query(
      'sensor_readings',
      orderBy: 'timestamp DESC',
      limit: limit,
    );
    final List<SensorReading> readings =
        rows.map(SensorReading.fromMap).toList();
    return readings.reversed.toList();
  }

  Future<List<SensorReading>> readingsBetween({
    required DateTime from,
    required DateTime to,
    int limit = 2000,
  }) async {
    if (kIsWeb) {
      final List<Map<String, Object?>> rows = _webReadings.where((
        Map<String, Object?> row,
      ) {
        final int ts = (row['timestamp'] as num?)?.toInt() ?? 0;
        return ts >= from.millisecondsSinceEpoch &&
            ts <= to.millisecondsSinceEpoch;
      }).toList()
        ..sort(
          (Map<String, Object?> a, Map<String, Object?> b) =>
              ((a['timestamp'] as num?)?.toInt() ?? 0)
                  .compareTo((b['timestamp'] as num?)?.toInt() ?? 0),
        );
      return rows.take(limit).map(SensorReading.fromMap).toList();
    }

    final List<Map<String, Object?>> rows = await _database.query(
      'sensor_readings',
      where: 'timestamp >= ? AND timestamp <= ?',
      whereArgs: <Object?>[from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
      orderBy: 'timestamp ASC',
      limit: limit,
    );
    return rows.map(SensorReading.fromMap).toList();
  }

  // ---------------------------------------------------------------------------
  // Caregivers
  // ---------------------------------------------------------------------------

  Future<List<Caregiver>> getCaregivers() async {
    if (kIsWeb) {
      final List<Map<String, Object?>> rows =
          List<Map<String, Object?>>.from(_webCaregivers)
            ..sort((Map<String, Object?> a, Map<String, Object?> b) {
              final int pa = (a['is_primary'] as num?)?.toInt() ?? 0;
              final int pb = (b['is_primary'] as num?)?.toInt() ?? 0;
              if (pa != pb) return pb.compareTo(pa);
              final int qa = (a['priority'] as num?)?.toInt() ?? 1;
              final int qb = (b['priority'] as num?)?.toInt() ?? 1;
              if (qa != qb) return qa.compareTo(qb);
              return ((a['id'] as num?)?.toInt() ?? 0)
                  .compareTo((b['id'] as num?)?.toInt() ?? 0);
            });
      return rows.map(Caregiver.fromMap).toList();
    }

    final List<Map<String, Object?>> rows = await _database.query(
      'caregivers',
      orderBy: 'is_primary DESC, priority ASC, id ASC',
    );
    return rows.map(Caregiver.fromMap).toList();
  }

  Future<void> addCaregiver(Caregiver caregiver) async {
    if (kIsWeb) {
      if (caregiver.isPrimary) {
        for (final Map<String, Object?> row in _webCaregivers) {
          row['is_primary'] = 0;
        }
      }
      _webId++;
      _webCaregivers.add(<String, Object?>{
        ...caregiver.toMap(),
        'id': _webId,
      });
      _emit();
      return;
    }
    if (caregiver.isPrimary) {
      await _database.update('caregivers', <String, Object?>{'is_primary': 0});
    }
    final Map<String, Object?> map = caregiver.toMap()..remove('id');
    await _database.insert('caregivers', map);
    _emit();
  }

  Future<void> updateCaregiver(Caregiver caregiver) async {
    final int? id = caregiver.id;
    if (id == null) {
      await addCaregiver(caregiver);
      return;
    }
    if (kIsWeb) {
      if (caregiver.isPrimary) {
        for (final Map<String, Object?> row in _webCaregivers) {
          if ((row['id'] as num?)?.toInt() != id) row['is_primary'] = 0;
        }
      }
      for (int i = 0; i < _webCaregivers.length; i++) {
        if ((_webCaregivers[i]['id'] as num?)?.toInt() == id) {
          _webCaregivers[i] = <String, Object?>{
            ...caregiver.toMap(),
            'id': id,
          };
          break;
        }
      }
      _emit();
      return;
    }
    if (caregiver.isPrimary) {
      await _database.update(
        'caregivers',
        <String, Object?>{'is_primary': 0},
        where: 'id != ?',
        whereArgs: <Object?>[id],
      );
    }
    final Map<String, Object?> map = caregiver.toMap()..remove('id');
    await _database.update(
      'caregivers',
      map,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    _emit();
  }

  Future<void> deleteCaregiver(int id) async {
    if (kIsWeb) {
      _webCaregivers.removeWhere(
        (Map<String, Object?> row) => (row['id'] as num?)?.toInt() == id,
      );
      _emit();
      return;
    }
    await _database.delete('caregivers', where: 'id = ?', whereArgs: <Object?>[id]);
    _emit();
  }

  Future<void> setPrimaryCaregiver(int id) async {
    if (kIsWeb) {
      for (final Map<String, Object?> row in _webCaregivers) {
        row['is_primary'] = (row['id'] as num?)?.toInt() == id ? 1 : 0;
      }
      _emit();
      return;
    }
    await _database.update('caregivers', <String, Object?>{'is_primary': 0});
    await _database.update(
      'caregivers',
      <String, Object?>{'is_primary': 1},
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    _emit();
  }

  // ---------------------------------------------------------------------------
  // AI reports
  // ---------------------------------------------------------------------------

  Future<void> insertAiReport(HealthInsight insight) async {
    final Map<String, Object?> map = <String, Object?>{
      'classification': insight.classification.name,
      'summary': insight.summary,
      'payload': jsonEncode(insight.toJson()),
      'timestamp': insight.timestamp.millisecondsSinceEpoch,
    };
    if (kIsWeb) {
      _webId++;
      _webReports.add(<String, Object?>{...map, 'id': _webId});
      _emit();
      return;
    }
    await _database.insert('ai_reports', map);
    _emit();
  }

  Future<List<HealthInsight>> recentAiReports({int limit = 30}) async {
    final List<Map<String, Object?>> rows;
    if (kIsWeb) {
      rows = List<Map<String, Object?>>.from(_webReports)
        ..sort(
          (Map<String, Object?> a, Map<String, Object?> b) =>
              ((b['timestamp'] as num?)?.toInt() ?? 0)
                  .compareTo((a['timestamp'] as num?)?.toInt() ?? 0),
        );
      rows.length = rows.length < limit ? rows.length : limit;
    } else {
      rows = await _database.query(
        'ai_reports',
        orderBy: 'timestamp DESC',
        limit: limit,
      );
    }

    final List<HealthInsight> reports = <HealthInsight>[];
    for (final Map<String, Object?> row in rows) {
      final Object? payload = row['payload'];
      if (payload is String) {
        try {
          final dynamic decoded = jsonDecode(payload);
          if (decoded is Map<String, dynamic>) {
            reports.add(HealthInsight.fromJson(decoded));
          }
        } catch (_) {
          // Ignore a malformed historical report rather than crashing.
        }
      }
    }
    return reports;
  }

  // ---------------------------------------------------------------------------
  // Privacy / maintenance
  // ---------------------------------------------------------------------------

  Future<void> clearAllData() async {
    if (kIsWeb) {
      _webEvents.clear();
      _webReadings.clear();
      _webReports.clear();
      _webCaregivers.clear();
      _emit();
      return;
    }
    await _database.delete('app_events');
    await _database.delete('sensor_readings');
    await _database.delete('ai_reports');
    await _database.delete('caregivers');
    _emit();
  }

  Future<void> clearSensorReadings() async {
    if (kIsWeb) {
      _webReadings.clear();
      _emit();
      return;
    }
    await _database.delete('sensor_readings');
    _emit();
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
    _webReady = false;
    await _changes.close();
  }
}
