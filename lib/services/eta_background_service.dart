import 'dart:async';
import 'dart:developer' as dev;
import 'dart:math' as math;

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

  /// Sampel lokal diambil tiap 2 detik, sama dengan `interval_detik` model.
  static const Duration _intervalSampel = Duration(seconds: 2);

  /// Data monitoring dianggap segar selama masih ada pembaruan Firebase
  /// dalam rentang ini. Memakai jam lokal agar tidak terpengaruh jam perangkat.
  static const Duration _batasSegar = Duration(seconds: 15);

  /// Jeda maksimal antar sampel lokal sebelum buffer dianggap sesi baru.
  static const Duration _jedaMaksSampel = Duration(seconds: 30);

  /// Batas jumlah sampel lokal yang disimpan (cukup untuk > 600 detik).
  static const int _maksSampelLokal = 300;

  /// History Firebase yang lebih tua dari ini dianggap basi.
  static const Duration _batasBasiHistory = Duration(minutes: 2);

  StreamSubscription<InfusionMonitoring?>? _monitoringSub;
  Timer? _timer;
  Timer? _sampler;
  InfusionMonitoring? _terakhirMonitoring;
  DateTime? _terakhirMonitoringPada;
  DateTime? _terakhirSampelPada;
  final List<InfusionHistory> _riwayatLokal = [];
  int? _terakhirDropCount;
  double? _tareMassG;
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
    unawaited(_muatTare());
    _monitoringSub ??= _infusionService.monitoringStream().listen((data) {
      _terakhirMonitoring = data;
      _terakhirMonitoringPada = DateTime.now();
      unawaited(_prediksiSekali());
    });
    _timer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => _prediksiSekali(),
    );
    _sampler ??= Timer.periodic(
      _intervalSampel,
      (_) => _rekamSampel(),
    );
    unawaited(_prediksiSekali());
  }

  void stop() {
    _monitoringSub?.cancel();
    _monitoringSub = null;
    _timer?.cancel();
    _timer = null;
    _sampler?.cancel();
    _sampler = null;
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

  Future<void> _muatTare() async {
    try {
      _tareMassG = await _etaLokal.massaKosongG;
    } catch (e) {
      dev.log('Gagal membaca tara model: $e', name: 'EtaBackgroundService');
    }
  }

  /// Menyusun riwayat lokal dari data `infusion/monitoring` setiap 2 detik.
  ///
  /// Ini adalah cadangan saat perangkat belum menulis `infusion/history`.
  /// Sampel hanya direkam selama data monitoring masih mengalir, dan tiap
  /// sampel memakai `timestamp_ms` perangkat agar konsisten dengan
  /// perhitungan `tsMulai`.
  void _rekamSampel() {
    final data = _terakhirMonitoring;
    final tare = _tareMassG;
    if (data == null || tare == null) return;

    final terakhir = _terakhirMonitoringPada;
    if (terakhir == null) return;
    if (DateTime.now().difference(terakhir) > _batasSegar) return;

    final dropCount = data.dropCount;
    final faktor = data.dropFactor;
    final berat = data.weight;
    if (dropCount == null || faktor == null || faktor <= 0) return;
    if (!data.hasValidWeight || berat == null) return;

    // Kantong baru biasanya mereset drop_count; mulai riwayat dari awal lagi.
    if (_terakhirDropCount != null && dropCount < _terakhirDropCount!) {
      _riwayatLokal.clear();
    }
    _terakhirDropCount = dropCount;

    final sekarang = DateTime.now();
    final sebelumnya = _terakhirSampelPada;
    if (sebelumnya != null &&
        sekarang.difference(sebelumnya) > _jedaMaksSampel) {
      _riwayatLokal.clear();
    }
    if (sebelumnya != null &&
        sekarang.difference(sebelumnya).inMilliseconds <
            _intervalSampel.inMilliseconds * 3 ~/ 4) {
      return;
    }

    final timestampMs = _timestampSampel(data);
    _terakhirSampelPada = sekarang;

    _riwayatLokal.add(
      InfusionHistory(
        timestampMs: timestampMs,
        irVolumeMl: dropCount / faktor,
        weightVolumeMl: math.max(berat - tare, 0),
      ),
    );

    if (_riwayatLokal.length > _maksSampelLokal) {
      _riwayatLokal.removeRange(
        0,
        _riwayatLokal.length - _maksSampelLokal,
      );
    }
  }

  /// Waktu sampel mengikuti jam perangkat bila bergerak maju; jika monitoring
  /// belum berubah, sampel diberi jarak 2 detik dari sampel sebelumnya.
  int _timestampSampel(InfusionMonitoring data) {
    final deviceMs = data.updatedAtMs;
    if (deviceMs != null && deviceMs >= 1000000000000) {
      if (_riwayatLokal.isEmpty || deviceMs > _riwayatLokal.last.timestampMs) {
        return deviceMs;
      }
    }
    if (_riwayatLokal.isNotEmpty) {
      return _riwayatLokal.last.timestampMs + _intervalSampel.inMilliseconds;
    }
    return DateTime.now().millisecondsSinceEpoch;
  }

  /// `infusion/history` Firebase tetap diutamakan selama masih segar dan
  /// panjang. Riwayat lokal dipakai bila Firebase kosong, basi, atau lebih
  /// pendek (mis. perangkat belum menulis history sama sekali).
  List<InfusionHistory> _pilihRiwayat(
    List<InfusionHistory> dariFirebase,
    InfusionMonitoring data,
  ) {
    if (_riwayatLokal.isEmpty) return dariFirebase;

    final perangkatMs = data.updatedAtMs;
    final firebaseMs =
        dariFirebase.isEmpty ? null : dariFirebase.last.timestampMs;
    final basi = perangkatMs != null &&
        perangkatMs >= 1000000000000 &&
        firebaseMs != null &&
        perangkatMs - firebaseMs > _batasBasiHistory.inMilliseconds;

    if (!basi && dariFirebase.length >= _riwayatLokal.length) {
      return dariFirebase;
    }
    return List<InfusionHistory>.unmodifiable(_riwayatLokal);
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
      final dariFirebase =
          await _infusionService.historyStream(limit: 200).first;
      final history = _pilihRiwayat(dariFirebase, data);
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
