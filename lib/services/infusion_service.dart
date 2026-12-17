import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../config/app_config.dart';
import '../models/infusion_monitoring.dart';
import '../models/infusion_history.dart';
import '../models/infusion_event.dart';

class InfusionService {
  late final FirebaseDatabase _database = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL: AppConfig.firebaseDatabaseUrl,
  );

  DatabaseReference get _monitoringRef =>
      _database.ref('infusion/monitoring');

  DatabaseReference get _calibrationCommandRef =>
      _database.ref('infusion/commands/calibration');

  DatabaseReference get _calibrationResultRef =>
      _database.ref('infusion/calibration');

  // ============================================================
  // MONITORING
  // ============================================================

  Stream<InfusionMonitoring?> monitoringStream() {
    return _monitoringRef.onValue.map((event) {
      final value = event.snapshot.value;

      if (value == null || value is! Map) return null;

      return InfusionMonitoring.fromMap(
        Map<String, dynamic>.from(value),
      );
    });
  }

  Future<InfusionMonitoring?> getMonitoring() async {
    final snapshot = await _monitoringRef.get();
    final value = snapshot.value;

    if (value == null || value is! Map) return null;

    return InfusionMonitoring.fromMap(
      Map<String, dynamic>.from(value),
    );
  }

  // ============================================================
  // RESET DROP COUNT
  // ============================================================

  Future<void> requestResetDropCount() async {
    await _database
        .ref('infusion/commands/reset_drop_count')
        .set(true);
  }

  // ============================================================
  // PENGATURAN LEAD TIME
  // ============================================================

  Future<void> simpanLeadTimeMenit(double menit) async {
    await _database
        .ref('infusion/pengaturan/lead_time_menit')
        .set(menit);
  }

  // ============================================================
  // HISTORI SENSOR
  // ============================================================

  Stream<List<InfusionHistory>> historyStream({int limit = 30}) {
    final historyRef = _database
        .ref('infusion/history')
        .orderByChild('timestamp_ms')
        .limitToLast(limit);

    return historyRef.onValue.map((event) {
      final records = <InfusionHistory>[];

      for (final child in event.snapshot.children) {
        final value = child.value;

        if (value is Map) {
          final data = Map<String, dynamic>.from(value);
          final record = InfusionHistory.fromMap(data);

          if (record.timestampMs > 0) {
            records.add(record);
          }
        }
      }

      records.sort(
        (a, b) => a.timestampMs.compareTo(b.timestampMs),
      );

      return records;
    });
  }

  // ============================================================
  // EVENT
  // ============================================================

  Stream<List<InfusionEvent>> eventsStream({int limit = 100}) {
    final eventsRef = _database
        .ref('infusion/events')
        .orderByChild('timestamp_ms')
        .limitToLast(limit);

    return eventsRef.onValue.map((event) {
      final records = <InfusionEvent>[];

      for (final child in event.snapshot.children) {
        final value = child.value;

        if (value is Map) {
          final data = Map<String, dynamic>.from(value);

          final record = InfusionEvent.fromMap(
            child.key ?? '',
            data,
          );

          if (record.timestampMs > 0) {
            records.add(record);
          }
        }
      }

      records.sort(
        (a, b) => b.timestampMs.compareTo(a.timestampMs),
      );

      return records;
    });
  }

  Future<void> tandaiEventDitangani(String id) async {
    if (id.isEmpty) {
      throw ArgumentError.value(
        id,
        'id',
        'ID event tidak boleh kosong.',
      );
    }

    final update = <String, Object?>{
      'handled': true,
      'handled_at_ms': DateTime.now().toUtc().millisecondsSinceEpoch,
    };

    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId != null) {
      update['handled_by'] = userId;
    }

    await _database.ref('infusion/events/$id').update(update);
  }

  // ============================================================
  // KALIBRASI LOAD CELL
  // ============================================================

  /// Mengirim perintah TARE.
  Future<int> requestTare() {
    return _sendCalibrationCommand('tare');
  }

  /// Mengirim perintah kalibrasi dengan berat referensi.
  Future<int> requestCalibration(double referenceWeight) {
    if (!referenceWeight.isFinite ||
        referenceWeight < 1 ||
        referenceWeight > 1000) {
      throw ArgumentError(
        'Berat referensi harus antara 1–1000 gram.',
      );
    }

    return _sendCalibrationCommand(
      'calibrate',
      referenceWeight: referenceWeight,
    );
  }

  /// Menghapus kalibrasi yang tersimpan di ESP32.
  Future<int> requestClearCalibration() {
    return _sendCalibrationCommand('clear');
  }

  /// Mengirim perintah ke Firebase.
  Future<int> _sendCalibrationCommand(
    String action, {
    double? referenceWeight,
  }) async {
    final requestId =
        DateTime.now().millisecondsSinceEpoch & 0x7fffffff;

    final data = <String, Object?>{
      'action': action,
      'request_id': requestId,
    };

    if (referenceWeight != null) {
      data['reference_weight'] = referenceWeight;
    }

    await _calibrationCommandRef.update(data);

    return requestId;
  }

  // ============================================================
  // HASIL KALIBRASI
  // ============================================================

  Stream<Map<String, dynamic>?> calibrationResultStream() {
    return _calibrationResultRef.onValue.map((event) {
      final value = event.snapshot.value;

      if (value is! Map) return null;

      return Map<String, dynamic>.from(value);
    });
  }

  /// Menunggu hasil dari ESP32 berdasarkan request_id.
  ///
  /// Future selesai jika ESP32 mengirim status success atau failed.
  Future<Map<String, dynamic>> waitCalibrationResult(
    int requestId, {
    Duration timeout = const Duration(seconds: 30),
  }) {
    return calibrationResultStream()
        .where((result) {
          if (result == null) return false;

          final receivedId = int.tryParse(
            result['request_id']?.toString() ?? '',
          );

          final status = result['status']?.toString();

          return receivedId == requestId &&
              (status == 'success' || status == 'failed');
        })
        .first
        .timeout(timeout)
        .then((result) => result!);
  }
}