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

  DatabaseReference get _monitoringRef => _database.ref('infusion/monitoring');

  DatabaseReference get _buzzerCommandRef =>
      _database.ref('infusion/commands/buzzer_enabled');

  /// Mengirim perintah untuk mengaktifkan atau mematikan buzzer perangkat.
  Future<void> setBuzzerEnabled(bool enabled) {
    return _buzzerCommandRef.set(enabled);
  }

  /// Mendengarkan perubahan data monitoring secara real-time.
  Stream<InfusionMonitoring?> monitoringStream() {
    return _monitoringRef.onValue.map((event) {
      final value = event.snapshot.value;

      if (value == null || value is! Map) {
        return null;
      }

      final data = Map<String, dynamic>.from(value);

      return InfusionMonitoring.fromMap(data);
    });
  }

  /// Mengambil data monitoring satu kali.
  Future<InfusionMonitoring?> getMonitoring() async {
    final snapshot = await _monitoringRef.get();
    final value = snapshot.value;

    if (value == null || value is! Map) {
      return null;
    }

    final data = Map<String, dynamic>.from(value);

    return InfusionMonitoring.fromMap(data);
  }

  /// Membaca histori sensor dari Firebase secara realtime.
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

      records.sort((a, b) => a.timestampMs.compareTo(b.timestampMs));

      return records;
    });
  }

  /// Mendengarkan riwayat alarm dan peringatan secara realtime.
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

          final record = InfusionEvent.fromMap(child.key ?? '', data);

          if (record.timestampMs > 0) {
            records.add(record);
          }
        }
      }

      records.sort((a, b) => b.timestampMs.compareTo(a.timestampMs));

      return records;
    });
  }
}
