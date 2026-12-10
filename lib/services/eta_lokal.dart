import 'dart:convert';
import 'dart:math' as math;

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
/// 1. History Firebase (IR + load cell) dirapikan dan di-resample ke 2 detik.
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
    if (pembacaan.isEmpty) {
      return const EtaPrediksi(status: StatusEta.belumCukupData);
    }

    final mulai = tsMulai ?? pembacaan.first.ts;
    return _prediksi(model, pembacaan, faktorTetes, mulai);
  }

  Future<EtaModel> _muatModel() async {
    final tersimpan = _model;
    if (tersimpan != null) return tersimpan;

    final mentah = await _bundle.loadString(_assetModel);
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

  double prediksi(List<double> x) {
    var hasil = intercept;
    for (var i = 0; i < coef.length; i++) {
      final skala = scale[i] == 0 ? 1.0 : scale[i];
      hasil += coef[i] * ((x[i] - mean[i]) / skala);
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
      math.max(h.irVolumeMl, 0.0),
      math.max(h.weightVolumeMl, 0.0),
    );
  }
  if (unik.length < 2) return const [];

  final data = unik.values.toList()..sort((a, b) => a.ts.compareTo(b.ts));
  final ts = data.map((e) => e.ts).toList(growable: false);
  final ir = data.map((e) => e.ir).toList(growable: false);
  final wv = data.map((e) => e.wv).toList(growable: false);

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
  final selisih = nilai.last - nilai.first;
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
  if (!eta.isFinite ||
      eta >
          model.konstanta.fallbackFaktor * baseline +
              model.konstanta.fallbackOffsetMenit) {
    eta = baseline;
    sumber = 'baseline';
  }

  return EtaPrediksi(
    status: StatusEta.ok,
    etaMenit: _bulatkan(math.max(eta, 0.0), 1),
    etaBaselineMenit: _bulatkan(baseline, 1),
    sumber: sumber,
  );
}
