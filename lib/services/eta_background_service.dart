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
/// dicatat ke log. Notifikasi push tidak dikirim dari sini: pengirim FCM
/// tepercaya (Cloud Function/server) membaca Firebase dan mengirim FCM.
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
  int _offsetTetes = 0;
  int _outlierBerat = 0;
  double? _terakhirBeratG;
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

  /// Riwayat lokal yang direkam dari `infusion/monitoring`.
  ///
  /// Dipakai UI (grafik & verifikasi sensor) sebagai cadangan saat
  /// `infusion/history` Firebase kosong atau belum ditulis perangkat.
  final ValueNotifier<List<InfusionHistory>> riwayatLokal =
      ValueNotifier<List<InfusionHistory>>(const []);

  /// Pembacaan sensor terbaru (dari riwayat Firebase atau riwayat lokal).
  final ValueNotifier<InfusionHistory?> riwayatTerakhir =
      ValueNotifier<InfusionHistory?>(null);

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
    final faktorMentah = data.dropFactor ?? 20.0;
    final faktor = faktorMentah > 0 ? faktorMentah : 20.0;
    final beratMentah = data.weight;
    if (dropCount == null) return;
    if (!data.hasValidWeight || beratMentah == null) return;
    if (!beratMentah.isFinite || beratMentah <= 0 || beratMentah > 2000) {
      return;
    }

    final sekarang = DateTime.now();
    final sebelumnya = _terakhirSampelPada;
    if (sebelumnya != null &&
        sekarang.difference(sebelumnya) > _jedaMaksSampel) {
      _kosongkanRiwayatLokal();
      _offsetTetes = 0;
    }

    // Drop count bisa direset perangkat (mis. reboot) tanpa mengganti kantong.
    // Pertahankan riwayat dengan offset; kosongkan hanya bila berat melonjak
    // naik yang menandakan kantong baru.
    if (_terakhirDropCount != null && dropCount < _terakhirDropCount!) {
      final medianBerat = _medianMassa(tare);
      final naik = medianBerat == null ? 0.0 : beratMentah - medianBerat;
      if (naik > 20.0) {
        _kosongkanRiwayatLokal();
        _offsetTetes = 0;
      } else {
        _offsetTetes += _terakhirDropCount!;
      }
    }
    _terakhirDropCount = dropCount;

    final sekarangSampel = _terakhirSampelPada;
    if (sekarangSampel != null &&
        sekarang.difference(sekarangSampel).inMilliseconds <
            _intervalSampel.inMilliseconds * 3 ~/ 4) {
      return;
    }

    // Redam lonjakan load cell sesaat (mis. berat turun drastis 1-2 tick).
    final berat = _saringBerat(beratMentah, tare);
    if (berat == null) return;
    _terakhirBeratG = berat;

    final totalDrop = _offsetTetes + dropCount;
    final timestampMs = _timestampSampel(data);
    _terakhirSampelPada = sekarang;

    final sampel = InfusionHistory(
      timestampMs: timestampMs,
      irVolumeMl: totalDrop / faktor,
      weightVolumeMl: math.max(berat - tare, 0),
      massaG: berat,
      dropCount: totalDrop,
    );
    _riwayatLokal.add(sampel);

    if (_riwayatLokal.length > _maksSampelLokal) {
      _riwayatLokal.removeRange(
        0,
        _riwayatLokal.length - _maksSampelLokal,
      );
    }
    riwayatLokal.value = List<InfusionHistory>.unmodifiable(_riwayatLokal);
    riwayatTerakhir.value = sampel;
  }

  void _kosongkanRiwayatLokal() {
    _terakhirSampelPada = null;
    _terakhirDropCount = null;
    _outlierBerat = 0;
    _terakhirBeratG = null;
    if (_riwayatLokal.isEmpty) {
      riwayatLokal.value = const [];
      riwayatTerakhir.value = null;
      return;
    }
    _riwayatLokal.clear();
    riwayatLokal.value = const [];
    riwayatTerakhir.value = null;
  }

  double? _medianMassa(double tare) {
    final awal = math.max(0, _riwayatLokal.length - 5);
    final nilai = <double>[];
    for (var i = awal; i < _riwayatLokal.length; i++) {
      final sampel = _riwayatLokal[i];
      final massa = sampel.massaG ?? (sampel.weightVolumeMl + tare);
      if (massa.isFinite && massa > 0) nilai.add(massa);
    }
    if (nilai.isEmpty) return null;
    nilai.sort();
    return nilai[nilai.length ~/ 2];
  }

  /// Mengembalikan `null` bila pembacaan adalah lonjakan. Lonjakan turun
  /// (dropout load cell) ditolak; lonjakan naik yang bertahan 5 sampel
  /// dianggap kantong baru dan riwayat dimulai ulang.
  double? _saringBerat(double berat, double tare) {
    final nilai = <double>[];
    final awal = math.max(0, _riwayatLokal.length - 5);
    for (var i = awal; i < _riwayatLokal.length; i++) {
      final sampel = _riwayatLokal[i];
      final massa = sampel.massaG ?? (sampel.weightVolumeMl + tare);
      if (massa.isFinite && massa > 0) nilai.add(massa);
    }
    if (nilai.length < 3) {
      _outlierBerat = 0;
      return berat;
    }
    nilai.sort();
    final median = nilai[nilai.length ~/ 2];
    final ambang = math.max(25.0, median * 0.25);
    final selisih = berat - median;
    if (selisih.abs() <= ambang) {
      _outlierBerat = 0;
      return berat;
    }
    if (selisih > ambang) {
      _outlierBerat++;
      if (_outlierBerat >= 5) {
        _kosongkanRiwayatLokal();
        _offsetTetes = 0;
        return berat;
      }
    }
    return null;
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
      var dariFirebase = const <InfusionHistory>[];
      try {
        dariFirebase = await _infusionService.historyStream(limit: 200).first;
      } catch (e) {
        // Tetap pakai riwayat lokal bila node history Firebase gagal dibaca.
        dev.log('Gagal membaca history Firebase: $e',
            name: 'EtaBackgroundService');
      }
      final history = _pilihRiwayat(dariFirebase, data);
      if (history.isNotEmpty) {
        riwayatTerakhir.value = history.last;
      }
      final faktor =
          (data.dropFactor ?? 20.0) > 0 ? (data.dropFactor ?? 20.0) : 20.0;
      final totalDrop =
          data.dropCount == null ? null : _offsetTetes + data.dropCount!;
      final tsMulai = _estimasiTsMulai(data, history, totalDrop);
      var lajuTetes = data.dropsPerMinute;
      if (lajuTetes == null && data.flowRate != null) {
        lajuTetes = data.flowRate! * faktor;
      }

      final hasil = await _etaLokal.prediksi(
        history: history,
        faktorTetes: faktor,
        tsMulai: tsMulai,
        dropCount: totalDrop,
        massaG: _terakhirBeratG ?? (data.hasValidWeight ? data.weight : null),
        lajuTetesPerMenit: lajuTetes,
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
    int? totalDrop,
  ) {
    final dpm = data.dropsPerMinute;
    final jumlah = totalDrop ?? data.dropCount;
    if (dpm == null || dpm < 1 || jumlah == null || jumlah <= 0) return null;

    final tsTerakhirMs = data.hasValidTimestamp
        ? data.updatedAtMs
        : (history.isEmpty ? null : history.last.timestampMs);
    if (tsTerakhirMs == null || tsTerakhirMs < 1000000000000) return null;

    final menitBerjalan = jumlah / dpm;
    return (tsTerakhirMs - menitBerjalan * 60000) / 1000.0;
  }
}
