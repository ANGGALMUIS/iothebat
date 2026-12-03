import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, rootBundle;

import '../config/app_config.dart';
import '../services/demo_eta.dart';
import '../services/eta_background_service.dart';
import '../services/firebase_demo_seed_service.dart';
import '../services/firebase_realtime_demo_service.dart';
import '../services/notifikasi_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Menguji model ETA, notifikasi, dan alur data sintetis tanpa alat IoT.
///
/// Penulisan data perangkat hanya diaktifkan untuk Firebase Database Emulator.
class DemoMlScreen extends StatefulWidget {
  const DemoMlScreen({super.key});

  @override
  State<DemoMlScreen> createState() => _DemoMlScreenState();
}

class _DemoMlScreenState extends State<DemoMlScreen> {
  DemoHasil? _normal;
  DemoHasil? _hampirHabis;
  Map<String, dynamic>? _meta;
  String? _error;
  String? _firebaseError;
  FirebaseDemoStatus? _statusFirebaseTerkirim;
  bool _memuat = false;
  bool _mengirimDataFirebase = false;
  bool _dataFirebaseTerkirim = false;
  String? _errorNotifikasiSimulasi;

  final FirebaseRealtimeDemoService _realtimeSimulator =
      FirebaseRealtimeDemoService.instance;

  @override
  void initState() {
    super.initState();
    _muatMeta();
    _jalankan();
  }

  Future<void> _muatMeta() async {
    try {
      final mentah = await rootBundle.loadString('assets/model/model_eta.json');
      final json = jsonDecode(mentah);
      if (json is Map<String, dynamic> && mounted) {
        setState(() => _meta = json);
      }
    } catch (_) {
      // Metadata hanya pelengkap; kegagalan di sini tidak menghalangi demo.
    }
  }

  Future<void> _jalankan() async {
    setState(() {
      _memuat = true;
      _error = null;
    });
    try {
      final normal = await DemoEta.jalankan(hampirHabis: false);
      final hampir = await DemoEta.jalankan(hampirHabis: true);
      if (!mounted) return;
      setState(() {
        _normal = normal;
        _hampirHabis = hampir;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _jalankanSkenario({required bool hampirHabis}) async {
    if (_memuat) return;
    setState(() {
      _memuat = true;
      _error = null;
    });
    try {
      final hasil = await DemoEta.jalankan(hampirHabis: hampirHabis);
      if (!mounted) return;
      setState(() {
        if (hampirHabis) {
          _hampirHabis = hasil;
        } else {
          _normal = hasil;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _kirimNotifikasi(DemoHasil hasil) async {
    final izin = await NotifikasiService.instance.mintaIzin();
    if (!mounted) return;
    if (!izin) {
      _pesan('Izin notifikasi ditolak. Aktifkan lewat pengaturan sistem.');
      return;
    }
    await NotifikasiService.instance.tampilkanEtaRendah(
      hasil.prediksi.etaMenit ?? 0,
    );
    if (!mounted) return;
    _pesan('Notifikasi contoh ditampilkan (lokal).');
  }

  Future<void> _tesNotifikasi() async {
    final izin = await NotifikasiService.instance.mintaIzin();
    if (!mounted) return;
    if (!izin) {
      _pesan('Izin notifikasi ditolak. Aktifkan lewat pengaturan sistem.');
      return;
    }
    await NotifikasiService.instance.tampilkanTes();
    if (!mounted) return;
    _pesan('Notifikasi contoh ditampilkan (lokal).');
  }

  Future<void> _kirimDataDummyKeFirebase(FirebaseDemoStatus status) async {
    await _realtimeSimulator.stop();
    setState(() {
      _mengirimDataFirebase = true;
      _dataFirebaseTerkirim = false;
      _firebaseError = null;
      _statusFirebaseTerkirim = status;
    });
    EtaBackgroundService.instance.prediksi.value = null;

    try {
      await FirebaseDemoSeedService().kirimDataDummy(status: status);
      if (!mounted) return;
      setState(() => _dataFirebaseTerkirim = true);
      if (status == FirebaseDemoStatus.normal) {
        _pesan('Status Normal tersimpan ke Firebase Emulator.');
        return;
      }

      try {
        final izin = await NotifikasiService.instance.mintaIzin();
        if (!mounted) return;
        if (!izin) {
          _pesan(
            'Status dan event ${status.label} tersimpan; izin notifikasi lokal belum aktif.',
          );
          return;
        }
        await NotifikasiService.instance.tampilkanPeringatanUji(
          alarm: status == FirebaseDemoStatus.alarm,
        );
        if (!mounted) return;
        _pesan(
          'Event ${status.label} tersimpan. Notifikasi lokal uji ditampilkan.',
        );
      } catch (e) {
        if (!mounted) return;
        _pesan(
          'Event ${status.label} tersimpan, tetapi notifikasi lokal gagal: $e',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _firebaseError = e.toString();
        _statusFirebaseTerkirim = null;
      });
      _pesan('Gagal mengirim data dummy.');
    } finally {
      if (mounted) setState(() => _mengirimDataFirebase = false);
    }
  }

  Future<void> _mulaiSimulatorRealtime() async {
    var izinNotifikasi = false;
    try {
      izinNotifikasi = await NotifikasiService.instance.mintaIzin();
    } catch (e) {
      if (mounted) setState(() => _errorNotifikasiSimulasi = e.toString());
    }

    try {
      await _realtimeSimulator.start(
        onStatusTransition: izinNotifikasi
            ? (status) async {
                try {
                  await NotifikasiService.instance.tampilkanPeringatanUji(
                    alarm: status == FirebaseDemoStatus.alarm,
                  );
                } catch (e) {
                  if (mounted) {
                    setState(() => _errorNotifikasiSimulasi = e.toString());
                  }
                }
              }
            : null,
      );
      if (!mounted) return;
      setState(() {
        _errorNotifikasiSimulasi =
            izinNotifikasi ? null : 'Izin notifikasi tidak aktif.';
      });
      _pesan(
        izinNotifikasi
            ? 'Simulator berjalan; data dikirim setiap 2 detik.'
            : 'Simulator berjalan, tetapi notifikasi lokal tidak diizinkan.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _firebaseError = e.toString());
      _pesan('Gagal memulai simulator real-time.');
    }
  }

  Future<void> _salinToken(String token) async {
    await Clipboard.setData(ClipboardData(text: token));
    if (!mounted) return;
    _pesan('Token FCM disalin.');
  }

  void _pesan(String teks) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(teks)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: detailBar(context, 'Uji Model ETA'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Panel(
            color: C.blueTint,
            border: C.blue,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const IconChip(Icons.science_outlined, Colors.white, C.blue),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Halaman ini menjalankan model ETA yang sama dengan '
                    'aplikasi memakai riwayat sensor sintetis. Simulasi lokal '
                    'tidak memerlukan alat IoT; emulator dapat dipakai untuk '
                    'menguji status yang tampil di Home.',
                    style: ts(12.5, FontWeight.w500, C.blueText, 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_meta != null) _infoModel(_meta!),
          _judulBagian(
            'Simulasi ETA di perangkat',
            'Data sintetis diproses model lokal yang sama dengan jalur aplikasi.',
          ),
          PillButton(
            'Jalankan semua simulasi ETA',
            onTap: _memuat ? () {} : _jalankan,
            color: C.blue,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _memuat
                      ? null
                      : () => _jalankanSkenario(hampirHabis: false),
                  icon: const Icon(Icons.water_drop_outlined),
                  label: const Text('Sesi normal'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _memuat
                      ? null
                      : () => _jalankanSkenario(hampirHabis: true),
                  icon: const Icon(Icons.warning_amber_outlined),
                  label: const Text('Hampir habis'),
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text('Gagal menjalankan model: $_error',
                style: ts(12.5, FontWeight.w500, C.alarmText)),
          ],
          if (_memuat)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            if (_normal != null)
              _kartu(
                judul: 'Sesi normal',
                keterangan: 'Sisa volume masih banyak.',
                hasil: _normal!,
              ),
            if (_hampirHabis != null)
              _kartu(
                judul: 'Sesi hampir habis',
                keterangan:
                    'ETA di bawah ambang; pemantau FCM akan mengirim peringatan.',
                hasil: _hampirHabis!,
              ),
          ],
          _judulBagian(
            'Simulator sensor real-time',
            'Mengirim pembacaan bervariasi setiap 2 detik ke Emulator. '
                'Sesi contoh 100 mL, 80 tetes/menit; peringatan mengikuti ETA '
                'model (atau estimasi fisik jika data belum cukup) dan ambang. '
                'Alarm muncul saat kantong hampir kosong.',
          ),
          if (AppConfig.useFirebaseDatabaseEmulator)
            ValueListenableBuilder<FirebaseRealtimeDemoState>(
              valueListenable: _realtimeSimulator.state,
              builder: (context, simulation, _) {
                final status = simulation.status;
                final statusColor = status == FirebaseDemoStatus.alarm
                    ? C.alarmText
                    : status == FirebaseDemoStatus.warning
                        ? C.warnText
                        : C.okText;
                final elapsedMinutes =
                    simulation.elapsedSeconds ~/ Duration.secondsPerMinute;
                final elapsedSeconds =
                    simulation.elapsedSeconds % Duration.secondsPerMinute;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PillButton(
                      simulation.running
                          ? 'Hentikan simulator real-time'
                          : 'Mulai simulator real-time',
                      onTap: simulation.running
                          ? _realtimeSimulator.stop
                          : _mulaiSimulatorRealtime,
                      color: simulation.running ? C.orange : C.blue,
                    ),
                    const SizedBox(height: 8),
                    Panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            simulation.running
                                ? 'SIMULATOR BERJALAN'
                                : 'SIMULATOR BERHENTI',
                            style:
                                ts(10.5, FontWeight.w700, C.muted, null, 0.4),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Status: ${status?.label ?? 'Belum dimulai'}'
                            ' · Sisa: ${simulation.remainingMl.toStringAsFixed(1)} mL'
                            ' · Laju: ${simulation.dropsPerMinute.toStringAsFixed(1)} tetes/mnt',
                            style: ts(12.5, FontWeight.w700, statusColor),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'ETA model: ${simulation.etaMinutes == null ? 'Menunggu data (±90 detik)' : '${simulation.etaMinutes!.toStringAsFixed(1)} menit'}'
                            ' · Berjalan: $elapsedMinutes:${elapsedSeconds.toString().padLeft(2, '0')}',
                            style: ts(11.5, FontWeight.w500, C.muted),
                          ),
                          if (simulation.error != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Simulator gagal: ${simulation.error}',
                              style: ts(11.5, FontWeight.w600, C.alarmText),
                            ),
                          ],
                          if (_errorNotifikasiSimulasi != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Notifikasi: $_errorNotifikasiSimulasi',
                              style: ts(11.5, FontWeight.w500, C.muted),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            )
          else
            const Panel(
              child: Text(
                'Simulator real-time hanya aktif di build debug yang '
                'terhubung ke Firebase Emulator.',
              ),
            ),
          _judulBagian(
            'Uji status perangkat di Firebase Emulator',
            'Menulis data sensor ke Home/grafik. Status peringatan dan alarm '
                'juga membuat event riwayat dan menampilkan notifikasi lokal.',
          ),
          if (AppConfig.useFirebaseDatabaseEmulator) ...[
            PillButton(
              'Uji status Normal di Home',
              onTap: _mengirimDataFirebase
                  ? () {}
                  : () => _kirimDataDummyKeFirebase(
                        FirebaseDemoStatus.normal,
                      ),
              outlined: true,
              color: C.blue,
            ),
            const SizedBox(height: 8),
            PillButton(
              'Uji status Peringatan di Home',
              onTap: _mengirimDataFirebase
                  ? () {}
                  : () => _kirimDataDummyKeFirebase(
                        FirebaseDemoStatus.warning,
                      ),
              color: C.orange,
            ),
            const SizedBox(height: 8),
            PillButton(
              'Uji Alarm + riwayat + notifikasi lokal',
              onTap: _mengirimDataFirebase
                  ? () {}
                  : () => _kirimDataDummyKeFirebase(
                        FirebaseDemoStatus.alarm,
                      ),
              color: C.alarm,
            ),
            if (_mengirimDataFirebase)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_firebaseError != null) ...[
              const SizedBox(height: 8),
              Text(
                'Gagal mengirim data: $_firebaseError',
                style: ts(11.5, FontWeight.w600, C.alarmText, 1.4),
              ),
            ],
            const SizedBox(height: 8),
            ValueListenableBuilder(
              valueListenable: EtaBackgroundService.instance.prediksi,
              builder: (context, prediksi, _) {
                if (!_dataFirebaseTerkirim) return const SizedBox.shrink();
                if (prediksi == null) {
                  return Text(
                    'Data terkirim; menunggu hasil dari alur Firebase → model...',
                    style: ts(11.5, FontWeight.w500, C.muted, 1.4),
                  );
                }
                return Text(
                  prediksi.berhasil
                      ? 'Status ${_statusFirebaseTerkirim?.label}: data Firebase '
                          'diolah model. ETA ${prediksi.teksEta}.'
                      : 'Status ${_statusFirebaseTerkirim?.label}: data diterima; '
                          '${prediksi.keteranganStatus}.',
                  style: ts(11.5, FontWeight.w600, C.blueText, 1.4),
                );
              },
            ),
          ] else
            Panel(
              child: Text(
                'Aktifkan Firebase Database Emulator saat menjalankan build '
                'debug untuk mengirim status Normal, Peringatan, dan Alarm. '
                'Simulasi ETA lokal tetap bisa digunakan tanpa emulator.',
                style: ts(11.5, FontWeight.w500, C.muted, 1.4),
              ),
            ),
          _judulBagian(
            'Uji notifikasi',
            'Notifikasi lokal muncul di perangkat; push FCM perlu pengirim cloud/server.',
          ),
          PillButton(
            'Tampilkan notifikasi lokal contoh',
            onTap: _tesNotifikasi,
            color: C.orange,
          ),
          const SizedBox(height: 10),
          _infoFcm(),
          if (AppConfig.useFirebaseDatabaseEmulator)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Uji status emulator tidak mengirim push FCM. Status perangkat '
                'di Home kembali offline setelah 15 detik tanpa pembaruan.',
                style: ts(11, FontWeight.w500, C.muted, 1.4),
              ),
            ),
          const SizedBox(height: 14),
          ValueListenableBuilder<double>(
            valueListenable: EtaBackgroundService.instance.leadTimeMenit,
            builder: (context, lead, _) => Text(
              'Ambang notifikasi saat ini: ${lead.toStringAsFixed(0)} menit. '
              'Untuk push Firebase sungguhan, jalankan pengirim FCM '
              '`python notifikasi_fcm.py --tes`.',
              style: ts(11.5, FontWeight.w500, C.muted, 1.4),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Catatan: data demo adalah simulasi. Akurasi pada alat sungguhan '
            'belum tervalidasi.',
            style: ts(11.5, FontWeight.w500, C.muted, 1.4),
          ),
        ],
      ),
    );
  }

  Widget _judulBagian(String judul, String keterangan) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(judul, style: ts(15, FontWeight.w700)),
          const SizedBox(height: 3),
          Text(keterangan, style: ts(11.5, FontWeight.w500, C.muted, 1.35)),
        ],
      ),
    );
  }

  Widget _infoModel(Map<String, dynamic> meta) {
    final nama = meta['nama_model']?.toString() ?? '-';
    final mae = meta['mae_loso'];
    final maeSemua = mae is Map ? mae['MAE semua (menit)'] : null;
    final target = meta['target']?.toString() ?? '-';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        child: Row(
          children: [
            const IconChip(Icons.memory, C.blueTint, C.blue),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Model: $nama', style: ts(13, FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    maeSemua == null
                        ? 'Target: $target'
                        : 'Target: $target · MAE LOSO $maeSemua menit',
                    style: ts(11.5, FontWeight.w500, C.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoFcm() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const IconChip(
                  Icons.notifications_active_outlined,
                  C.blueTint,
                  C.blue,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Notifikasi Firebase (FCM)',
                    style: ts(13, FontWeight.w700),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: C.blueTint,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    'Topik',
                    style: ts(10.5, FontWeight.w700, C.blueText),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Topik: ${NotifikasiService.topikFcm}',
              style: ts(11.5, FontWeight.w600),
            ),
            const SizedBox(height: 6),
            ValueListenableBuilder<String?>(
              valueListenable: NotifikasiService.instance.fcmToken,
              builder: (context, token, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Token perangkat (untuk tes dari Firebase Console):',
                    style: ts(11, FontWeight.w500, C.muted),
                  ),
                  const SizedBox(height: 2),
                  SelectableText(
                    token ?? 'Menyiapkan token...',
                    style: ts(10.5, FontWeight.w500, C.ink),
                  ),
                  if (token != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _salinToken(token),
                        icon: const Icon(Icons.copy, size: 15, color: C.blue),
                        label: Text(
                          'Salin token',
                          style: ts(11.5, FontWeight.w700, C.blue),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kartu({
    required String judul,
    required String keterangan,
    required DemoHasil hasil,
  }) {
    final prediksi = hasil.prediksi;
    final siap = prediksi.berhasil;
    final eta = prediksi.etaMenit;
    final baseline = prediksi.etaBaselineMenit;

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        color: siap ? C.card : C.alarmTint,
        border: siap ? C.line : C.alarm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(judul, style: ts(15, FontWeight.w700)),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: siap ? C.blueTint : C.alarmTint,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    siap ? prediksi.labelSumber : prediksi.keteranganStatus,
                    style: ts(
                      10.5,
                      FontWeight.w700,
                      siap ? C.blueText : C.alarmText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(keterangan, style: ts(11.5, FontWeight.w500, C.muted)),
            const SizedBox(height: 12),
            Text(
              eta == null ? '—' : _formatMenit(eta),
              style: ts(26, FontWeight.w800, siap ? C.ink : C.alarmText),
            ),
            const SizedBox(height: 2),
            Text('ETA model', style: ts(11.5, FontWeight.w500, C.muted)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _nilai(
                    'Baseline fisik',
                    baseline == null
                        ? '—'
                        : '${baseline.toStringAsFixed(1)} mnt',
                  ),
                ),
                Expanded(
                  child: _nilai(
                    'Sisa volume',
                    '${hasil.volumeSisa.toStringAsFixed(1)} mL',
                  ),
                ),
                Expanded(
                  child: _nilai(
                    'Terinfus',
                    '${hasil.volumeTerinfus.toStringAsFixed(1)} mL',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Acuan simulasi: ${hasil.acuanMenit.toStringAsFixed(1)} mnt'
              '${eta == null ? '' : ' · selisih model: ${(eta - hasil.acuanMenit).abs().toStringAsFixed(1)} mnt'}',
              style: ts(11, FontWeight.w600, siap ? C.ink : C.alarmText),
            ),
            const SizedBox(height: 4),
            Text(
              '${hasil.riwayat.length} sampel · ${DemoEta.intervalDetik.toStringAsFixed(0)} detik · '
              'faktor ${DemoEta.faktorTetes.toStringAsFixed(0)} tetes/mL',
              style: ts(10.5, FontWeight.w500, C.muted),
            ),
            if (siap) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _kirimNotifikasi(hasil),
                  icon: const Icon(Icons.notifications_active_outlined,
                      size: 18, color: C.blue),
                  label: Text(
                    'Tampilkan notifikasi ETA ini (lokal)',
                    style: ts(12.5, FontWeight.w600, C.blue),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: C.blue),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _nilai(String label, String nilai) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: ts(10.5, FontWeight.w500, C.muted)),
          const SizedBox(height: 2),
          Text(nilai, style: ts(12.5, FontWeight.w700)),
        ],
      );

  String _formatMenit(double menit) {
    final bulat = menit.round();
    if (bulat < 60) return '$bulat menit';
    final jam = bulat ~/ 60;
    final sisa = bulat % 60;
    return sisa == 0 ? '$jam jam' : '$jam j $sisa mnt';
  }
}
