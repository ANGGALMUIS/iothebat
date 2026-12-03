import 'dart:async';
import 'dart:developer' as dev;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/infusion_history.dart';
import '../models/infusion_monitoring.dart';
import '../models/eta_prediksi.dart';
import 'eta_lokal.dart';
import 'infusion_service.dart';

/// Menjalankan prediksi ML di perangkat secara berkala.
///
/// Hasil terbaru disimpan di [prediksi] untuk didengarkan UI, dan juga
/// dicatat ke log. Notifikasi push tidak dikirim dari sini: pemantau
/// `eta_infus/notifikasi_fcm.py` membaca Firebase dan mengirim FCM.
class EtaBackgroundService {
  EtaBackgroundService._();

  static final EtaBackgroundService instance = EtaBackgroundService._();

  final InfusionService _infusionService = InfusionService();
  final EtaLokalService _etaLokal = EtaLokalService();

  StreamSubscription<InfusionMonitoring?>? _monitoringSub;
  Timer? _timer;
  InfusionMonitoring? _terakhirMonitoring;
  bool _sedangJalan = false;
  DateTime? _terakhirPrediksi;

  EtaPrediksi? prediksiTerakhir;
  String? errorTerakhir;

  /// Ambang notifikasi "infus hampir habis", dalam menit.
  final ValueNotifier<double> leadTimeMenit = ValueNotifier<double>(10);

  /// Hasil terbaru untuk didengarkan UI.
  final ValueNotifier<EtaPrediksi?> prediksi =
      ValueNotifier<EtaPrediksi?>(null);

  void start() {
    unawaited(_muatLeadTime());
    _monitoringSub ??= _infusionService.monitoringStream().listen((data) {
      _terakhirMonitoring = data;
      unawaited(_prediksiSekali());
    });
    _timer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => _prediksiSekali(),
    );
    unawaited(_prediksiSekali());
  }

  void stop() {
    _monitoringSub?.cancel();
    _monitoringSub = null;
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _muatLeadTime() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final nilai = prefs.getDouble('lead_time_menit');
      if (nilai != null && nilai > 0) leadTimeMenit.value = nilai;
    } catch (e) {
      dev.log('Gagal membaca ambang lokal: $e', name: 'EtaBackgroundService');
    }

    try {
      await _publikasikanLeadTime();
    } catch (e) {
      errorTerakhir = e.toString();
      dev.log('Gagal menyinkronkan ambang Firebase: $e',
          name: 'EtaBackgroundService');
    }
  }

  Future<void> setLeadTimeMenit(double menit) async {
    if (!menit.isFinite || menit <= 0) {
      throw ArgumentError.value(menit, 'menit', 'Harus lebih dari 0.');
    }

    leadTimeMenit.value = menit;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('lead_time_menit', menit);
    await _publikasikanLeadTime();
  }

  /// Bagikan ambang ke Firebase agar pemantau FCM memakai nilai yang sama.
  Future<void> _publikasikanLeadTime() async {
    await _infusionService.simpanLeadTimeMenit(leadTimeMenit.value);
  }

  Future<void> _prediksiSekali() async {
    if (_sedangJalan) return;
    final data = _terakhirMonitoring;
    if (data == null) return;

    final sekarang = DateTime.now();
    if (_terakhirPrediksi != null &&
        sekarang.difference(_terakhirPrediksi!).inSeconds < 10) {
      return;
    }

    _sedangJalan = true;
    _terakhirPrediksi = sekarang;
    try {
      final history = await _infusionService.historyStream(limit: 200).first;
      final faktor =
          (data.dropFactor ?? 20.0) > 0 ? (data.dropFactor ?? 20.0) : 20.0;
      final tsMulai = _estimasiTsMulai(data, history);

      final hasil = await _etaLokal.prediksi(
        history: history,
        faktorTetes: faktor,
        tsMulai: tsMulai,
        dropCount: data.dropCount,
        massaG: data.hasValidWeight ? data.weight : null,
      );

      prediksiTerakhir = hasil;
      prediksi.value = hasil;
      errorTerakhir = null;
      dev.log(
        'ETA: ${hasil.status.name} ${hasil.etaMenit ?? '-'} menit (${hasil.sumber ?? '-'})',
        name: 'EtaBackgroundService',
      );
    } catch (e) {
      errorTerakhir = e.toString();
      dev.log('ETA gagal: $e', name: 'EtaBackgroundService');
    } finally {
      _sedangJalan = false;
    }
  }

  double? _estimasiTsMulai(
    InfusionMonitoring data,
    List<InfusionHistory> history,
  ) {
    final dpm = data.dropsPerMinute;
    final jumlah = data.dropCount;
    if (dpm == null || dpm < 1 || jumlah == null || jumlah <= 0) return null;

    final tsTerakhirMs = data.hasValidTimestamp
        ? data.updatedAtMs
        : (history.isEmpty ? null : history.last.timestampMs);
    if (tsTerakhirMs == null || tsTerakhirMs < 1000000000000) return null;

    final menitBerjalan = jumlah / dpm;
    return (tsTerakhirMs - menitBerjalan * 60000) / 1000.0;
  }
}
