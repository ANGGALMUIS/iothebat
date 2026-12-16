import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../config/app_config.dart';
import 'demo_eta.dart';

enum FirebaseDemoStatus {
  normal('monitoring', 'Normal'),
  warning('warning', 'Peringatan'),
  alarm('alarm', 'Alarm');

  const FirebaseDemoStatus(this.databaseValue, this.label);

  final String databaseValue;
  final String label;
}

class FirebaseDemoSeedService {
  Future<void> kirimDataDummy({
    required FirebaseDemoStatus status,
  }) async {
    if (!AppConfig.useFirebaseDatabaseEmulator) {
      throw StateError(
        'Data dummy hanya boleh dikirim saat Firebase Database Emulator aktif.',
      );
    }

    final hasil = await DemoEta.jalankan(hampirHabis: true);
    final database = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: AppConfig.firebaseDatabaseUrl,
    );
    final history = hasil.riwayat;
    final historyData = <String, Object?>{};
    final waktuDummyMs = DateTime.now().millisecondsSinceEpoch;
    final pergeseranWaktuMs = waktuDummyMs - history.last.timestampMs;

    for (var i = 0; i < history.length; i++) {
      final pembacaan = history[i];
      historyData['dummy_${i.toString().padLeft(3, '0')}'] = {
        'timestamp_ms': pembacaan.timestampMs + pergeseranWaktuMs,
        'ir_volume_ml': pembacaan.irVolumeMl,
        'weight_volume_ml': pembacaan.weightVolumeMl,
        'weight': pembacaan.massaG,
        'drop_count': pembacaan.dropCount,
        'drop_factor': DemoEta.faktorTetes,
      };
    }

    final terakhir = history.last;
    final sebelumnya = history[history.length - 2];
    final selangMenit =
        (terakhir.timestampMs - sebelumnya.timestampMs) / 60000.0;
    final dpm = (terakhir.irVolumeMl - sebelumnya.irVolumeMl) *
        DemoEta.faktorTetes /
        selangMenit;

    final updates = <String, Object?>{
      'infusion/history': historyData,
      'infusion/monitoring': {
        'weight': hasil.massaG,
        'drop_count': hasil.dropCount,
        'drops_per_minute': dpm,
        'flow_rate': dpm / DemoEta.faktorTetes,
        'drop_factor': DemoEta.faktorTetes,
        'status': status.databaseValue,
        'device': 'dripometer_emulator_test',
        'updated_at_ms': waktuDummyMs,
      },
    };

    if (status != FirebaseDemoStatus.normal) {
      final eventRef = database.ref('infusion/events').push();
      final eventId = eventRef.key;
      if (eventId == null) {
        throw StateError('Tidak dapat membuat ID event simulasi.');
      }

      updates['infusion/events/$eventId'] = {
        'type': status.databaseValue,
        'title': '${status.label} (uji aplikasi)',
        'detail': 'Kejadian simulasi dari aplikasi DripOMeter.',
        'timestamp_ms': waktuDummyMs,
        'fcm_sent': false,
        'handled': false,
        'source': 'app_emulator_test',
      };
    }

    try {
      await database.ref().update(updates).timeout(
            const Duration(seconds: 10),
          );
    } on TimeoutException {
      throw TimeoutException(
        'Firebase Emulator tidak merespons. Pastikan emulator berjalan, '
        'alamat host/port benar, dan HP fisik memakai adb reverse '
        'tcp:9200 tcp:9200.',
      );
    }
  }
}
