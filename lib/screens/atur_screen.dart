import 'package:flutter/material.dart';
import '../models/infusion_monitoring.dart';
import '../services/infusion_service.dart';
import '../services/eta_background_service.dart';
import '../services/notifikasi_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'demo_ml_screen.dart';

class AturScreen extends StatefulWidget {
  const AturScreen({super.key});

  @override
  State<AturScreen> createState() => _AturScreenState();
}

class _AturScreenState extends State<AturScreen> {
  final InfusionService _service = InfusionService();
  late final Stream<InfusionMonitoring?> _monitoringStream;
  bool _resettingDropCount = false;
  bool _calibrating = false;
  bool _taring = false;
  bool _clearingCalibration = false;

  @override
  void initState() {
    super.initState();
    _monitoringStream = _service.monitoringStream();
  }

  Future<void> _pilihLeadTime(BuildContext context) async {
    final sekarang = EtaBackgroundService.instance.leadTimeMenit.value;
    const pilihan = [5.0, 10.0, 15.0, 20.0, 30.0];
    final hasil = await showDialog<double>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Beri tahu sebelum habis'),
        children: [
          for (final menit in pilihan)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, menit),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${menit.toStringAsFixed(0)} menit',
                      style: ts(14, FontWeight.w600),
                    ),
                  ),
                  if (menit == sekarang)
                    const Icon(Icons.check, size: 18, color: C.blue),
                ],
              ),
            ),
        ],
      ),
    );
    if (hasil != null) {
      try {
        await EtaBackgroundService.instance.setLeadTimeMenit(hasil);
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Gagal menyimpan atau menyinkronkan ambang. Pengirim FCM '
                'mungkin masih memakai nilai lama: $e',
              ),
            ),
          );
      }
    }
  }

  Future<void> _konfirmasiResetDropCount() async {
    if (_resettingDropCount) return;

    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset Drop Count?'),
        content: const Text(
          'Apakah kamu yakin ingin mengatur ulang jumlah tetesan '
          'infus menjadi 0?\n\n'
          'Data berat, kalibrasi, dan pengaturan perangkat '
          'tidak akan dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: C.alarm,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (konfirmasi != true || !mounted) return;

    setState(() => _resettingDropCount = true);

    try {
      await _service.requestResetDropCount();

      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Perintah reset berhasil dikirim ke perangkat.',
            ),
          ),
        );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Gagal mengirim perintah reset: $e'),
            backgroundColor: C.alarm,
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _resettingDropCount = false);
      }
    }
  }

  Future<void> _bukaKalibrasi() async {
    final berat = await showDialog<double>(
      context: context,
      builder: (dialogContext) {
        return const _KalibrasiDialog();
      },
    );

    if (berat == null || !mounted) return;

    await _jalankanKalibrasi(berat);
  }

  Future<void> _jalankanKalibrasi(double berat) async {
    if (_calibrating) return;

    setState(() => _calibrating = true);

    try {
      final requestId = await _service.requestCalibration(berat);

      final result = await _service.waitCalibrationResult(
        requestId,
        timeout: const Duration(seconds: 45),
      );

      if (!mounted) return;

      final success = result['status'] == 'success';

      final factor = result['calibration_factor'];
      final measuredWeight = result['measured_weight'];

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            success ? 'Kalibrasi Berhasil' : 'Kalibrasi Gagal',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                result['message']?.toString() ??
                    (success
                        ? 'Kalibrasi berhasil disimpan.'
                        : 'Kalibrasi tidak berhasil.'),
              ),
              if (success) ...[
                const SizedBox(height: 16),
                Text('Berat referensi: $berat gram'),
                if (measuredWeight != null)
                  Text('Berat terbaca: $measuredWeight gram'),
                if (factor != null)
                  Text('Calibration Factor: $factor'),
              ],
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Kalibrasi gagal atau timeout: $e'),
          backgroundColor: C.alarm,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _calibrating = false);
      }
    }
  }

  Future<void> _jalankanTare() async {
    if (_taring) return;

    setState(() => _taring = true);

    try {
      final requestId = await _service.requestTare();

      final result = await _service.waitCalibrationResult(
        requestId,
      );

      if (!mounted) return;

      final success = result['status'] == 'success';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Tare berhasil. Load cell sudah di-nol-kan.'
                : 'Tare gagal: ${result['message'] ?? 'Tidak diketahui'}',
          ),
          backgroundColor: success ? C.ok : C.alarm,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tare gagal atau timeout: $e'),
          backgroundColor: C.alarm,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _taring = false);
      }
    }
  }

  Future<void> _hapusKalibrasi() async {
    if (_clearingCalibration) return;

    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Kalibrasi?'),
        content: const Text(
          'Faktor kalibrasi yang tersimpan di ESP32 akan dihapus. '
          'Load cell perlu dikalibrasi kembali sebelum digunakan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: C.alarm,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (konfirmasi != true || !mounted) return;

    setState(() => _clearingCalibration = true);

    try {
      final requestId = await _service.requestClearCalibration();

      final result = await _service.waitCalibrationResult(
        requestId,
      );

      if (!mounted) return;

      final success = result['status'] == 'success';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Kalibrasi berhasil dihapus.'
                : 'Gagal menghapus kalibrasi: ${result['message'] ?? ''}',
          ),
          backgroundColor: success ? C.ok : C.alarm,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menghapus kalibrasi: $e'),
          backgroundColor: C.alarm,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _clearingCalibration = false);
      }
    }
  }

  

  @override
  Widget build(BuildContext context) => Column(children: [
        const PageTitle('Pengaturan', subtitle: 'Bed 01 · Bangsal Melati'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              StreamBuilder<InfusionMonitoring?>(
                stream: _monitoringStream,
                builder: (context, snapshot) {
                  final monitoring = snapshot.data;
                  final updatedAt = monitoring?.updatedAt;
                  final now = DateTime.now();
                  final online = updatedAt != null &&
                      now.difference(updatedAt).inSeconds <= 15 &&
                      !updatedAt.isAfter(now);
                  final unavailable = snapshot.hasError
                      ? 'Gagal membaca Firebase'
                      : 'Belum dikirim perangkat';
                  return Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: C.blueTint,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: C.blue),
                        ),
                        child: Row(children: [
                          const IconChip(
                            Icons.memory,
                            Colors.white,
                            C.blue,
                            size: 40,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Perangkat',
                                  style: ts(11.5, FontWeight.w500, C.muted),
                                ),
                                Text(
                                  monitoring?.device ?? 'Belum tersedia',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: ts(15, FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: online ? C.ok : C.alarm,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            online ? 'Terhubung' : 'Offline',
                            style: ts(
                              12,
                              FontWeight.w700,
                              online ? C.okText : C.alarmText,
                            ),
                          ),
                        ]),
                      ),
                      _Section('Sesi infus', [
                        _Row(
                          Icons.water_drop_outlined,
                          C.blueTint,
                          C.blue,
                          'Faktor tetes',
                          monitoring?.dropFactor == null
                              ? unavailable
                              : '${monitoring!.dropFactor!.toStringAsFixed(0)} tetes/mL',
                        ),
                        _Row(
                          Icons.monitor_heart_outlined,
                          C.blueTint,
                          C.blue,
                          'Laju tetes terbaca',
                          monitoring?.dropsPerMinute == null
                              ? unavailable
                              : '${monitoring!.dropsPerMinute!.toStringAsFixed(1)} tetes/mnt',
                        ),
                      ]),
                      _Section('Ambang notifikasi', [
                        ValueListenableBuilder<double>(
                          valueListenable:
                              EtaBackgroundService.instance.leadTimeMenit,
                          builder: (context, lead, _) => _Row(
                            Icons.notifications_none,
                            C.warnTint,
                            C.warnText,
                            'Beri tahu sebelum habis',
                            '${lead.toStringAsFixed(0)} menit',
                            onTap: () => _pilihLeadTime(context),
                          ),
                        ),
                      ]),
                      _Section('Notifikasi', [
                        FutureBuilder<bool>(
                          future: NotifikasiService.instance.aktif(),
                          builder: (context, snapshot) {
                            final status = snapshot.hasError
                                ? 'Belum aktif'
                                : snapshot.data == null
                                    ? 'Memeriksa...'
                                    : snapshot.data!
                                        ? 'Aktif (FCM)'
                                        : 'Belum aktif';
                            return _Row(
                              Icons.notifications_active_outlined,
                              C.blueTint,
                              C.blue,
                              'Notifikasi Firebase',
                              status,
                            );
                          },
                        ),
                        _Row(
                          Icons.volume_up_outlined,
                          C.aquaTint,
                          C.aqua,
                          'Buzzer perangkat',
                          switch (monitoring?.buzzerActive) {
                            true => 'Aktif',
                            false => 'Mati',
                            null => 'Belum diketahui',
                          },
                        ),
                      ]),
                    ],
                  );
                },
              ),

              _Section('Kalibrasi perangkat', [
                _Row(
                  Icons.scale_outlined,
                  C.blueTint,
                  C.blue,
                  'Kalibrasi Load Cell',
                  _calibrating ? 'Memproses...' : 'Atur faktor kalibrasi',
                  onTap: _calibrating ? null : _bukaKalibrasi,
                ),
                _Row(
                  Icons.restart_alt,
                  C.warnTint,
                  C.warnText,
                  'Tare Load Cell',
                  _taring ? 'Memproses...' : 'Atur berat menjadi 0 gram',
                  onTap: _taring ? null : _jalankanTare,
                ),
                _Row(
                  Icons.delete_outline,
                  C.alarmTint,
                  C.alarm,
                  'Hapus Kalibrasi',
                  _clearingCalibration ? 'Memproses...' : 'Hapus faktor tersimpan',
                  onTap: _clearingCalibration ? null : _hapusKalibrasi,
                ),
              ]),

              _Section('Manajemen data', [
                _Row(
                  Icons.restart_alt,
                  C.warnTint,
                  C.warnText,
                  'Reset Drop Count',
                  _resettingDropCount
                      ? 'Mengirim perintah...'
                      : 'Atur ulang ke 0',
                  onTap: _konfirmasiResetDropCount,
                ),
              ]),
              _Section('Pengujian', [
                _Row(
                  Icons.science_outlined,
                  C.aquaTint,
                  C.aqua,
                  'Uji model & notifikasi',
                  'Tanpa alat',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const DemoMlScreen(),
                    ),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ]);
}

class _KalibrasiDialog extends StatefulWidget {
  const _KalibrasiDialog();

  @override
  State<_KalibrasiDialog> createState() => _KalibrasiDialogState();
}

class _KalibrasiDialogState extends State<_KalibrasiDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '13');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _lanjutkan() {
    final berat = double.tryParse(
      _controller.text.trim().replaceAll(',', '.'),
    );

    if (berat == null ||
        !berat.isFinite ||
        berat < 1 ||
        berat > 1000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masukkan berat antara 1–1000 gram.'),
        ),
      );
      return;
    }

    Navigator.of(context).pop(berat);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Kalibrasi Load Cell'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Masukkan berat benda referensi yang akan digunakan.',
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
            ),
            decoration: const InputDecoration(
              labelText: 'Berat referensi',
              suffixText: 'gram',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Rentang berat: 1–1000 gram.',
            style: ts(12, FontWeight.w500, C.muted),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _lanjutkan,
          child: const Text('Lanjutkan'),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> rows;

  const _Section(this.title, this.rows);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Text(title, style: ts(15, FontWeight.w700)),
          ),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C.line),
            ),
            child: Column(children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: C.line),
                rows[i],
              ],
            ]),
          ),
        ]),
      );
}

class _Row extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final Color color;
  final String label;
  final String value;
  final VoidCallback? onTap;

  const _Row(
    this.icon,
    this.tint,
    this.color,
    this.label,
    this.value, {
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            IconChip(icon, tint, color, size: 30),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: ts(14, FontWeight.w600))),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: ts(13, FontWeight.w500, C.muted),
              ),
            ),
            const SizedBox(width: 4),
            if (onTap != null)
              const Icon(Icons.chevron_right, size: 18, color: C.muted),
          ]),
        ),
      );
}
