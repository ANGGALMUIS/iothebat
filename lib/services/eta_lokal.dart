import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../models/eta_prediksi.dart';
import '../models/infusion_history.dart';

/// Inferensi ETA di perangkat, tanpa API prediksi.
///
/// Ini adalah port dari `penyesuai.py`, `fitur.py`, dan `api.py` di project
/// `eta_infus`. Model (Ridge atau gradient boosting) diekspor ke
/// `assets/model/model_eta.json` oleh `eta_infus/latih.py`.
///
/// Alur:
/// 1. History Firebase (tetes LDR + load cell) dirapikan dan di-resample ke
///    2 detik.
/// 2. Enam fitur dihitung dari data sampai baris terakhir.
/// 3. Model memprediksi koreksi; ETA = baseline fisik + koreksi.
class EtaLokalService {
  EtaLokalService({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const _assetModel = 'assets/model/model_eta.json';

  final AssetBundle _bundle;
  EtaModel? _model;

  /// Tara kantong kosong dari model (gram).
  ///
  /// Dipakai `EtaBackgroundService` saat menyusun history lokal dari
  /// `infusion/monitoring` ketika perangkat belum menulis `infusion/history`.
  Future<double> get massaKosongG async =>
      (await _muatModel()).konstanta.massaKosongG;

  Future<EtaPrediksi> prediksi({
    required List<InfusionHistory> history,
    required double faktorTetes,
    double? tsMulai,
    int? dropCount,
    double? massaG,
    double? lajuTetesPerMenit,
  }) async {
    if (faktorTetes <= 0) {
      return const EtaPrediksi(status: StatusEta.belumCukupData);
    }

    final model = await _muatModel();
    final pembacaan = _sesuaikanHistory(
      history,
      faktorTetes,
      model: model,
      dropCount: dropCount,
      massaG: massaG,
    );

    if (pembacaan.length >= model.konstanta.minBaris) {
      final mulai = tsMulai ?? pembacaan.first.ts;
      return _prediksi(model, pembacaan, faktorTetes, mulai);
    }

    // History belum mencapai 90 detik (min_baris). Sebelum model siap,
    // tampilkan estimasi fisik dari volume sisa dan laju saat ini supaya
    // pengguna tidak harus menunggu tanpa angka.
    final awal = _prediksiFisikAwal(
      model.konstanta,
      history,
      faktorTetes,
      massaG: massaG,
      lajuTetesPerMenit: lajuTetesPerMenit,
    );
    if (awal != null) return awal;

    return const EtaPrediksi(status: StatusEta.belumCukupData);
  }

  Future<EtaModel> _muatModel() async {
    final tersimpan = _model;
    if (tersimpan != null) return tersimpan;

    // Baca byte lalu decode langsung. `loadString` mendelegasikan file > 50 KB
    // ke isolate (`compute`), yang membuat widget test macet di pumpAndSettle.
    final data = await _bundle.load(_assetModel);
    final mentah = utf8.decode(Uint8List.sublistView(data));
    final decoded = jsonDecode(mentah);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Model ETA bukan objek JSON.');
    }
    final model = EtaModel.fromJson(decoded);
    _model = model;
    return model;
  }
}

/// Model ETA. Mendukung regresi linier (Ridge) dan tree ensemble
/// (gradient boosting), sesuai isi `assets/model/model_eta.json`.
///
/// `prediksi()` mengembalikan **koreksi** terhadap baseline fisik; pemanggil
/// menambahkan baseline untuk memperoleh sisa waktu.
class EtaModel {
  const EtaModel({
    required this.tipeModel,
    required this.fitur,
    required this.konstanta,
    this.linear,
    this.ensemble,
  });

  final String tipeModel;
  final List<String> fitur;
  final EtaKonstanta konstanta;
  final LinearEta? linear;
  final TreeEnsembleEta? ensemble;

  factory EtaModel.fromJson(Map<String, dynamic> json) {
    final fitur = (json['nama_fitur'] as List).cast<String>();
    final konstanta = Map<String, dynamic>.from(json['konstanta'] as Map);
    final tipe = (json['tipe_model'] as String?) ?? 'linear';

    if (tipe == 'tree_ensemble') {
      return EtaModel(
        tipeModel: tipe,
        fitur: fitur,
        konstanta: EtaKonstanta.fromJson(konstanta),
        ensemble: TreeEnsembleEta.fromJson(
          Map<String, dynamic>.from(json['tree_ensemble'] as Map),
        ),
      );
    }

    final linearJson = json['linear'] is Map
        ? Map<String, dynamic>.from(json['linear'] as Map)
        : json;
    final linear = LinearEta.fromJson(linearJson);
    if (fitur.length != linear.coef.length) {
      throw const FormatException('Dimensi model ETA tidak konsisten.');
    }
    return EtaModel(
      tipeModel: 'linear',
      fitur: fitur,
      konstanta: EtaKonstanta.fromJson(konstanta),
      linear: linear,
    );
  }

  /// Prediksi koreksi (menit) dari enam fitur.
  double prediksi(List<double> x) {
    if (x.length != fitur.length) {
      throw ArgumentError('Jumlah fitur tidak sama dengan model.');
    }
    if (tipeModel == 'tree_ensemble') return ensemble!.prediksi(x);
    return linear!.prediksi(x);
  }
}

/// Regresi linier: `y = intercept + Σ(coef × (x - mean) / scale)`.
class LinearEta {
  const LinearEta({
    required this.mean,
    required this.scale,
    required this.coef,
    required this.intercept,
  });

  final List<double> mean;
  final List<double> scale;
  final List<double> coef;
  final double intercept;

  factory LinearEta.fromJson(Map<String, dynamic> json) => LinearEta(
        mean: _angkaList(json['mean']),
        scale: _angkaList(json['scale']),
        coef: _angkaList(json['coef']),
        intercept: (json['intercept'] as num).toDouble(),
      );

  /// Batas z-score agar model linear tidak mengekstrapolasi liar ketika
  /// fitur di luar rentang data latih (mis. lonjakan laju saat mulai aliran),
  /// yang sebelumnya membuat koreksi puluhan menit dan memicu fallback.
  static const _batasZ = 4.0;

  double prediksi(List<double> x) {
    var hasil = intercept;
    for (var i = 0; i < coef.length; i++) {
      final skala = scale[i] == 0 ? 1.0 : scale[i];
      final z = ((x[i] - mean[i]) / skala).clamp(-_batasZ, _batasZ);
      hasil += coef[i] * z;
    }
    return hasil;
  }
}

/// Gradient boosting: `init + learning_rate × Σ pohon(x)`.
class TreeEnsembleEta {
  const TreeEnsembleEta({
    required this.init,
    required this.learningRate,
    required this.trees,
  });

  final double init;
  final double learningRate;
  final List<TreeEta> trees;

  factory TreeEnsembleEta.fromJson(Map<String, dynamic> json) =>
      TreeEnsembleEta(
        init: (json['init'] as num).toDouble(),
        learningRate: (json['learning_rate'] as num).toDouble(),
        trees: (json['trees'] as List)
            .map((e) => TreeEta.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(growable: false),
      );

  double prediksi(List<double> x) {
    var hasil = init;
    for (final pohon in trees) {
      hasil += learningRate * pohon.prediksi(x);
    }
    return hasil;
  }
}

/// Satu pohon regresi. `feature[i] == -1` menandai daun.
class TreeEta {
  const TreeEta({
    required this.feature,
    required this.threshold,
    required this.left,
    required this.right,
    required this.value,
  });

  final List<int> feature;
  final List<double> threshold;
  final List<int> left;
  final List<int> right;
  final List<double> value;

  factory TreeEta.fromJson(Map<String, dynamic> json) => TreeEta(
        feature: (json['feature'] as List)
            .map((e) => (e as num).toInt())
            .toList(growable: false),
        threshold: _angkaList(json['threshold']),
        left: (json['left'] as List)
            .map((e) => (e as num).toInt())
            .toList(growable: false),
        right: (json['right'] as List)
            .map((e) => (e as num).toInt())
            .toList(growable: false),
        value: _angkaList(json['value']),
      );

  double prediksi(List<double> x) {
    var i = 0;
    while (feature[i] != -1) {
      final f = feature[i];
      i = x[f] <= threshold[i] ? left[i] : right[i];
    }
    return value[i];
  }
}

/// Konstanta rekayasa fitur; nilainya sama dengan `fitur.py` dan `penyesuai.py`.
class EtaKonstanta {
  const EtaKonstanta({
    required this.intervalDetik,
    required this.massaKosongG,
    required this.kerapatanGml,
    required this.jendelaRata,
    required this.jendelaKemiringan,
    required this.jendelaMassa,
    required this.baselineMaksMenit,
    required this.minBaris,
    required this.maksBaris,
    required this.jendelaLajuDetik,
    required this.ambangArah,
    required this.lajuMinTetesPerMenit,
    required this.lajuMlMinPerMenit,
    required this.fraksiMin,
    required this.fallbackFaktor,
    required this.fallbackOffsetMenit,
  });

  final double intervalDetik;
  final double massaKosongG;
  final double kerapatanGml;
  final int jendelaRata;
  final int jendelaKemiringan;
  final int jendelaMassa;
  final double baselineMaksMenit;
  final int minBaris;
  final int maksBaris;
  final double jendelaLajuDetik;
  final double ambangArah;
  final double lajuMinTetesPerMenit;
  final double lajuMlMinPerMenit;
  final double fraksiMin;
  final double fallbackFaktor;
  final double fallbackOffsetMenit;

  factory EtaKonstanta.fromJson(Map<String, dynamic> json) {
    double d(String kunci) => (json[kunci] as num).toDouble();
    int i(String kunci) => (json[kunci] as num).toInt();

    return EtaKonstanta(
      intervalDetik: d('interval_detik'),
      massaKosongG: d('massa_kosong_g'),
      kerapatanGml: d('kerapatan_g_ml'),
      jendelaRata: i('jendela_rata'),
      jendelaKemiringan: i('jendela_kemiringan'),
      jendelaMassa: i('jendela_massa'),
      baselineMaksMenit: d('baseline_maks_menit'),
      minBaris: i('min_baris'),
      maksBaris: i('maks_baris'),
      jendelaLajuDetik: d('jendela_laju_detik'),
      ambangArah: d('ambang_arah'),
      lajuMinTetesPerMenit: d('laju_min_tetes_per_menit'),
      lajuMlMinPerMenit: d('laju_ml_min_per_menit'),
      fraksiMin: d('fraksi_min'),
      fallbackFaktor: d('fallback_faktor'),
      fallbackOffsetMenit: d('fallback_offset_menit'),
    );
  }
}

class _Input {
  const _Input(this.ts, this.ir, this.wv);

  final double ts;
  final double ir;
  final double wv;
}

class _Pembacaan {
  const _Pembacaan({
    required this.ts,
    required this.jumlahTetes,
    required this.lajuTetes,
    required this.massaG,
  });

  final double ts;
  final double jumlahTetes;
  final double lajuTetes;
  final double massaG;
}

/// Enam fitur model ditambah baseline fisik untuk fallback.
class _Fitur {
  const _Fitur({
    required this.nilai,
    required this.lajuRata,
    required this.baseline,
  });

  final List<double> nilai;
  final double lajuRata;
  final double baseline;
}

List<double> _angkaList(dynamic nilai) =>
    (nilai as List).map((e) => (e as num).toDouble()).toList(growable: false);

double _bulatkan(double nilai, int digit) {
  final skala = math.pow(10, digit).toDouble();
  return (nilai * skala).round() / skala;
}

/// Volume terinfus dari hitungan tetes sensor LDR.
double _volumeInfus(InfusionHistory h, double faktorTetes) {
  if (h.irVolumeMl > 0) return h.irVolumeMl;
  final tetes = h.dropCount;
  if (tetes != null && tetes > 0) return tetes / faktorTetes;
  return 0.0;
}

/// Volume tersisa dari massa load cell; memakai kolom volume bila sudah ada.
double _volumeSisa(InfusionHistory h, EtaKonstanta k) {
  if (h.weightVolumeMl > 0) return h.weightVolumeMl;
  final massa = h.massaG;
  if (massa != null && massa.isFinite) {
    return math.max((massa - k.massaKosongG) / k.kerapatanGml, 0.0);
  }
  return 0.0;
}

double _medianDari(List<double> nilai) {
  if (nilai.isEmpty) return 0.0;
  final urut = List<double>.of(nilai)..sort();
  final tengah = urut.length ~/ 2;
  if (urut.length.isOdd) return urut[tengah];
  return (urut[tengah - 1] + urut[tengah]) / 2;
}

/// Saring lonjakan singkat pembacaan load cell tanpa mengubah tren.
List<double> _medianFilter(List<double> nilai, int jendela) {
  if (nilai.length < 3 || jendela < 3) return nilai;
  final setengah = jendela ~/ 2;
  final hasil = List<double>.filled(nilai.length, 0.0);
  for (var i = 0; i < nilai.length; i++) {
    final awal = math.max(0, i - setengah);
    final akhir = math.min(nilai.length, i + setengah + 1);
    hasil[i] = _medianDari(nilai.sublist(awal, akhir));
  }
  return hasil;
}

/// Port `penyesuai.py::sesuaikan_history`.
List<_Pembacaan> _sesuaikanHistory(
  List<InfusionHistory> history,
  double faktorTetes, {
  required EtaModel model,
  int? dropCount,
  double? massaG,
}) {
  if (history.isEmpty) return const [];

  final k = model.konstanta;
  final unik = <double, _Input>{};
  for (final h in history) {
    final ts = h.timestampMs / 1000.0;
    if (!ts.isFinite) continue;
    unik[ts] = _Input(
      ts,
      math.max(_volumeInfus(h, faktorTetes), 0.0),
      math.max(_volumeSisa(h, k), 0.0),
    );
  }
  if (unik.length < 2) return const [];

  final data = unik.values.toList()..sort((a, b) => a.ts.compareTo(b.ts));
  final ts = data.map((e) => e.ts).toList(growable: false);
  final ir = data.map((e) => e.ir).toList(growable: false);
  // Lonjakan load cell (mis. berat turun drastis sesaat) dapat membuat sisa
  // volume terbaca nol. Median filter meredam spike sebelum arah/tren dibaca.
  final wv = _medianFilter(
    data.map((e) => e.wv).toList(growable: false),
    k.jendelaMassa,
  );

  // Jumlah tetes kumulatif, dijangkarkan ke drop_count terkini bila ada.
  final arahIr = _arah(ir, k.ambangArah);
  final tetes = List<double>.filled(ts.length, 0.0);
  if (dropCount != null) {
    final jangkar = dropCount.toDouble();
    for (var i = 0; i < ts.length; i++) {
      if (arahIr > 0) {
        tetes[i] = jangkar + (ir[i] - ir.last) * faktorTetes;
      } else if (arahIr < 0) {
        tetes[i] = jangkar + (ir.last - ir[i]) * faktorTetes;
      } else {
        tetes[i] = jangkar;
      }
    }
  } else {
    for (var i = 0; i < ts.length; i++) {
      if (arahIr > 0) {
        tetes[i] = (ir[i] - ir.first) * faktorTetes;
      } else if (arahIr < 0) {
        tetes[i] = (ir.first - ir[i]) * faktorTetes;
      } else {
        tetes[i] = 0.0;
      }
    }
  }
  var tetesMaks = 0.0;
  for (var i = 0; i < tetes.length; i++) {
    tetesMaks = math.max(tetesMaks, math.max(tetes[i], 0.0));
    tetes[i] = tetesMaks;
  }

  // Massa kantong + cairan. WV yang turun dianggap volume tersisa; WV yang
  // naik dianggap volume terinfus dan dijangkarkan ke massa monitoring.
  final arahWv = _arah(wv, k.ambangArah);
  final massa = List<double>.filled(ts.length, k.massaKosongG);
  if (arahWv < 0) {
    for (var i = 0; i < ts.length; i++) {
      massa[i] = wv[i] + k.massaKosongG;
    }
  } else if (arahWv > 0) {
    final jangkarMassa = massaG ?? (wv.first + k.massaKosongG);
    for (var i = 0; i < ts.length; i++) {
      massa[i] = jangkarMassa + (wv.last - wv[i]);
    }
  } else {
    final nilai = massaG ?? (wv.first + k.massaKosongG);
    for (var i = 0; i < ts.length; i++) {
      massa[i] = nilai;
    }
  }
  for (var i = 0; i < massa.length; i++) {
    massa[i] = math.max(massa[i], k.massaKosongG);
  }

  final akhir = ts.last;
  final mulaiGrid = math.max(
    ts.first,
    akhir - (k.maksBaris - 1) * k.intervalDetik,
  );
  final stop = akhir + k.intervalDetik / 2;
  final jumlahGrid = ((stop - mulaiGrid) / k.intervalDetik).ceil();
  if (jumlahGrid < k.minBaris) return const [];

  final grid = List<double>.generate(
    jumlahGrid,
    (i) => mulaiGrid + i * k.intervalDetik,
    growable: false,
  );

  final hasil = <_Pembacaan>[];
  for (final t in grid) {
    final tetesGrid = _interp(t, ts, tetes);
    final tetesLambat = _interp(t - k.jendelaLajuDetik, ts, tetes);
    final laju = math.max(
      (tetesGrid - tetesLambat) * (60.0 / k.jendelaLajuDetik),
      0.0,
    );
    final massaGrid = _interp(t, ts, massa);
    hasil.add(
      _Pembacaan(
        ts: t,
        jumlahTetes: tetesGrid.roundToDouble(),
        lajuTetes: _bulatkan(laju, 2),
        massaG: _bulatkan(massaGrid, 1),
      ),
    );
  }
  return hasil;
}

int _arah(List<double> nilai, double ambang) {
  if (nilai.length < 2) return 0;
  // Bandingkan median awal dan akhir agar spike di ujung tidak membalik arah.
  final segmen = math.max(1, nilai.length ~/ 5);
  final awal = _medianDari(nilai.sublist(0, segmen));
  final akhir = _medianDari(nilai.sublist(nilai.length - segmen));
  final selisih = akhir - awal;
  if (selisih > ambang) return 1;
  if (selisih < -ambang) return -1;
  return 0;
}

double _interp(double x, List<double> xp, List<double> fp) {
  if (x <= xp.first) return fp.first;
  if (x >= xp.last) return fp.last;

  var lo = 0;
  var hi = xp.length - 1;
  while (hi - lo > 1) {
    final mid = (lo + hi) ~/ 2;
    if (xp[mid] <= x) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  final denom = xp[hi] - xp[lo];
  if (denom <= 0) return fp[lo];
  final rasio = (x - xp[lo]) / denom;
  return fp[lo] + rasio * (fp[hi] - fp[lo]);
}

/// Port `fitur.py::hitung_fitur` untuk baris terakhir.
_Fitur? _hitungFitur(
  List<_Pembacaan> data,
  double faktorTetes,
  double tsMulai,
  EtaKonstanta k,
) {
  final n = data.length;
  if (n < k.minBaris) return null;

  final lajuRata = List<double>.filled(n, double.nan);
  for (var i = k.jendelaRata - 1; i < n; i++) {
    var jumlah = 0.0;
    for (var j = i - k.jendelaRata + 1; j <= i; j++) {
      jumlah += data[j].lajuTetes;
    }
    lajuRata[i] = jumlah / k.jendelaRata;
  }

  final kemiringan = List<double>.filled(n, double.nan);
  final pembagi = k.jendelaKemiringan * k.intervalDetik / 60.0;
  for (var i = k.jendelaKemiringan; i < n; i++) {
    final sekarang = lajuRata[i];
    final sebelumnya = lajuRata[i - k.jendelaKemiringan];
    if (sekarang.isFinite && sebelumnya.isFinite) {
      kemiringan[i] = (sekarang - sebelumnya) / pembagi;
    }
  }

  final massaHalus = List<double>.filled(n, double.nan);
  for (var i = k.jendelaMassa - 1; i < n; i++) {
    var jumlah = 0.0;
    for (var j = i - k.jendelaMassa + 1; j <= i; j++) {
      jumlah += data[j].massaG;
    }
    massaHalus[i] = jumlah / k.jendelaMassa;
  }

  final i = n - 1;
  final rata = lajuRata[i];
  final slope = kemiringan[i];
  final massa = massaHalus[i];
  if (!rata.isFinite || !slope.isFinite || !massa.isFinite) {
    return null;
  }

  final laju = data[i].lajuTetes;
  final volInfus = data[i].jumlahTetes / faktorTetes;
  final volSisa = math.max(
    (massa - k.massaKosongG) / k.kerapatanGml,
    0.0,
  );
  final waktuBerjalan = (data[i].ts - tsMulai) / 60.0;
  final lajuMl = math.max(rata / faktorTetes, k.lajuMlMinPerMenit);
  final baseline = math.min(volSisa / lajuMl, k.baselineMaksMenit);

  // Urutan sama dengan NAMA_FITUR di fitur.py.
  return _Fitur(
    nilai: [laju, rata, slope, volInfus, volSisa, waktuBerjalan],
    lajuRata: rata,
    baseline: baseline,
  );
}

/// Estimasi fisik awal saat riwayat belum cukup untuk model ML.
///
/// Membutuhkan perkiraan volume tersisa (dari massa monitoring atau sampel
/// weight terakhir) dan laju aliran (dari monitoring atau selisih sampel).
EtaPrediksi? _prediksiFisikAwal(
  EtaKonstanta k,
  List<InfusionHistory> history,
  double faktorTetes, {
  double? massaG,
  double? lajuTetesPerMenit,
}) {
  double? volumeSisa;
  if (massaG != null && massaG.isFinite && massaG >= 0) {
    volumeSisa = math.max(
      (massaG - k.massaKosongG) / k.kerapatanGml,
      0.0,
    );
  } else if (history.isNotEmpty) {
    final terakhir = history.last;
    if (terakhir.massaG != null || terakhir.weightVolumeMl > 0) {
      volumeSisa = _volumeSisa(terakhir, k);
    }
  }
  if (volumeSisa == null) return null;

  double? lajuMl;
  if (lajuTetesPerMenit != null && lajuTetesPerMenit.isFinite) {
    if (lajuTetesPerMenit < k.lajuMinTetesPerMenit) {
      return const EtaPrediksi(status: StatusEta.aliranBerhenti);
    }
    lajuMl = lajuTetesPerMenit / faktorTetes;
  } else if (history.length >= 2) {
    final urut = List<InfusionHistory>.of(history)
      ..sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
    final waktuAkhir = urut.last.timestampMs;
    final jendelaMs = (k.jendelaLajuDetik * 1000).round();
    final awal = urut.firstWhere(
      (h) => waktuAkhir - h.timestampMs <= jendelaMs,
      orElse: () => urut.first,
    );
    final dtMenit = (waktuAkhir - awal.timestampMs) / 60000.0;
    if (dtMenit > 0) {
      final naikIr = (_volumeInfus(urut.last, faktorTetes) -
              _volumeInfus(awal, faktorTetes)) /
          dtMenit;
      final turunWv =
          (_volumeSisa(awal, k) - _volumeSisa(urut.last, k)) / dtMenit;
      if (naikIr > 0 && naikIr.isFinite) {
        lajuMl = naikIr;
      } else if (turunWv > 0 && turunWv.isFinite) {
        lajuMl = turunWv;
      }
    }
  }
  if (lajuMl == null || !lajuMl.isFinite || lajuMl <= 0) return null;

  final lajuEfektif = math.max(lajuMl, k.lajuMlMinPerMenit);
  final baseline = math.min(
    volumeSisa / lajuEfektif,
    k.baselineMaksMenit,
  );
  if (!baseline.isFinite) return null;

  final dibulatkan = _bulatkan(math.max(baseline, 0.0), 1);
  final etaTampil = baseline > 0 && dibulatkan <= 0 ? 0.1 : dibulatkan;

  return EtaPrediksi(
    status: StatusEta.ok,
    etaMenit: etaTampil,
    etaBaselineMenit: _bulatkan(baseline, 1),
    sumber: 'awal',
  );
}

EtaPrediksi _prediksi(
  EtaModel model,
  List<_Pembacaan> data,
  double faktorTetes,
  double tsMulai,
) {
  if (data.length < model.konstanta.minBaris) {
    return const EtaPrediksi(status: StatusEta.belumCukupData);
  }

  final fitur = _hitungFitur(data, faktorTetes, tsMulai, model.konstanta);
  if (fitur == null) {
    return const EtaPrediksi(status: StatusEta.belumCukupData);
  }

  if (fitur.lajuRata < model.konstanta.lajuMinTetesPerMenit) {
    return const EtaPrediksi(status: StatusEta.aliranBerhenti);
  }

  final baseline = fitur.baseline;
  var eta = baseline + model.prediksi(fitur.nilai);
  var sumber = 'model';

  // Koreksi model tidak boleh membuat ETA negatif/nol saat masih ada sisa
  // cairan, atau melompat terlalu jauh dari baseline fisik. Model dari
  // dataset asli dapat menghasilkan koreksi negatif besar; dalam kondisi itu
  // estimasi fisik lebih aman daripada menampilkan "0 menit".
  final batasAtas = model.konstanta.fallbackFaktor * baseline +
      model.konstanta.fallbackOffsetMenit;
  final batasBawah = baseline / model.konstanta.fallbackFaktor -
      model.konstanta.fallbackOffsetMenit;
  final tidakMasukAkal = !eta.isFinite ||
      eta > batasAtas ||
      (baseline > 0 && eta <= 0) ||
      (batasBawah > 0 && eta < batasBawah);
  if (tidakMasukAkal) {
    eta = baseline;
    sumber = 'baseline';
  }

  final dibulatkan = _bulatkan(math.max(eta, 0.0), 1);
  // Jangan tampilkan "0 menit" untuk sisa waktu positif yang terbulatkan.
  final etaTampil = eta > 0 && dibulatkan <= 0 ? 0.1 : dibulatkan;

  return EtaPrediksi(
    status: StatusEta.ok,
    etaMenit: etaTampil,
    etaBaselineMenit: _bulatkan(baseline, 1),
    sumber: sumber,
  );
}
