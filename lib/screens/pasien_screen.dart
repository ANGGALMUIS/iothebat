import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data.dart';
import '../models/infusion_monitoring.dart';
import '../services/infusion_service.dart';
import '../theme.dart';
import '../widgets/bag.dart';
import '../widgets/common.dart';
import 'detail_screen.dart';

final InfusionService _infusionService = InfusionService();

class PasienScreen extends StatefulWidget {
  const PasienScreen({super.key});

  @override
  State<PasienScreen> createState() => _PasienScreenState();
}

class _PasienScreenState extends State<PasienScreen> {
  static const int _offlineAfterSeconds = 15;

  Stream<InfusionMonitoring?>? _monitoringStream;
  Timer? _loadingTimer;
  bool _loadingTimedOut = false;

  @override
  void initState() {
    super.initState();
    _startMonitoring();
  }

  void _startMonitoring() {
    _loadingTimedOut = false;
    _monitoringStream = _infusionService.monitoringStream();
    _loadingTimer?.cancel();
    _loadingTimer = Timer(const Duration(seconds: 15), () {
      if (mounted) setState(() => _loadingTimedOut = true);
    });
  }

  void _retryMonitoring() {
    setState(_startMonitoring);
  }

  @override
  void dispose() {
    _loadingTimer?.cancel();
    super.dispose();
  }

  Level _getLevel(InfusionMonitoring data, bool online) {
    if (!online) return Level.info;

    final status = data.status.toLowerCase();

    if (status.contains('alarm') || status.contains('stopped')) {
      return Level.alarm;
    }

    if (status.contains('warning') || status.contains('warn')) {
      return Level.warn;
    }

    // Status normal hanya jika seluruh data sensor utama tersedia.
    final complete = data.hasValidWeight &&
        data.dropCount != null &&
        data.dropsPerMinute != null &&
        data.flowRate != null;

    if (status == 'monitoring' && complete) {
      return Level.ok;
    }

    return Level.info;
  }

  String _statusText(Level level, bool online) {
    if (!online) return 'Perangkat offline';
    return switch (level) {
      Level.alarm => 'Aliran infus bermasalah',
      Level.warn => 'Perlu pemeriksaan',
      Level.ok => 'Monitoring normal',
      Level.info => 'Data belum lengkap',
    };
  }

  @override
  Widget build(BuildContext context) {
    final ring = (MediaQuery.sizeOf(context).width * 0.56)
        .clamp(160.0, 230.0)
        .toDouble();

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [C.mint, Colors.white],
          stops: [0, 0.5],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: StreamBuilder<InfusionMonitoring?>(
          stream: _monitoringStream,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              if (!_loadingTimedOut) {
                return const Center(child: CircularProgressIndicator());
              }
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Firebase belum merespons. Periksa koneksi, alamat '
                        'emulator, dan aturan database.',
                        textAlign: TextAlign.center,
                        style: ts(13, FontWeight.w500, C.alarmText),
                      ),
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: _retryMonitoring,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Gagal membaca Firebase:\n${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: ts(13, FontWeight.w500, C.alarmText),
                  ),
                ),
              );
            }

            final data = snapshot.data;
            final online = data != null &&
                data.hasValidTimestamp &&
                DateTime.now().difference(data.updatedAt!).inSeconds <=
                    _offlineAfterSeconds &&
                DateTime.now().difference(data.updatedAt!).inSeconds >= 0;

            final level = data == null ? Level.info : _getLevel(data, online);

            final alarmCount = level == Level.alarm ? 1 : 0;
            final warnCount = level == Level.warn ? 1 : 0;
            final normalCount = level == Level.ok ? 1 : 0;
            final attention = alarmCount + warnCount;

            final weightValid = data?.hasValidWeight ?? false;

            return ListView(
              padding: EdgeInsets.zero,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: C.mintDeep,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.water_drop,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.local_hospital_outlined,
                              size: 15,
                              color: C.mintDeep,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Bangsal Melati',
                              style: ts(12.5, FontWeight.w700, C.mintDeep),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Center(
                  child: Text(
                    'Pantauan Pasien',
                    style: ts(15, FontWeight.w600, C.mintDeep),
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 1000),
                    curve: Curves.easeOutCubic,
                    builder: (_, progress, __) {
                      return SizedBox(
                        width: ring,
                        height: ring,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CustomPaint(
                              size: Size(ring, ring),
                              painter: _RingPainter(
                                [alarmCount, warnCount, normalCount],
                                progress,
                              ),
                            ),
                            Container(
                              width: ring - 56,
                              height: ring - 56,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: C.mintDeep.withOpacity(0.16),
                                    blurRadius: 20,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '1',
                                    style: ts(
                                      40,
                                      FontWeight.w800,
                                      C.ink,
                                      1.05,
                                      -1,
                                    ),
                                  ),
                                  Text(
                                    'perangkat',
                                    style: ts(12.5, FontWeight.w600, C.muted),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 18,
                    runSpacing: 8,
                    children: [
                      _Legend(C.alarm, 'Alarm', alarmCount),
                      _Legend(C.warn, 'Peringatan', warnCount),
                      _Legend(C.ok, 'Normal', normalCount),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      data == null
                          ? 'Belum ada data monitoring'
                          : attention > 0
                              ? '$attention kondisi perlu perhatian'
                              : online && level == Level.ok
                                  ? 'Monitoring berjalan'
                                  : 'Data perangkat belum dapat diverifikasi',
                      textAlign: TextAlign.center,
                      style: ts(
                        13,
                        FontWeight.w600,
                        attention > 0 ? C.alarmText : C.mintDeep,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(26),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 18,
                        offset: Offset(0, -4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Perangkat monitoring',
                          style: ts(15, FontWeight.w700)),
                      const SizedBox(height: 10),
                      Panel(
                        onTap: data == null
                            ? null
                            : () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => DetailScreen(
                                      data: data,
                                      isOnline: online,
                                    ),
                                  ),
                                );
                              },
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            BagIcon(
                              fill: 0,
                              width: 34,
                              height: 50,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Bed 01',
                                    style: ts(15, FontWeight.w700),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    data == null
                                        ? 'Belum ada data Firebase'
                                        : _statusText(level, online),
                                    style: ts(12.5, FontWeight.w500, C.muted),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    data == null
                                        ? 'ESP32'
                                        : 'Perangkat: ${data.device}',
                                    style: ts(11.5, FontWeight.w500, C.muted),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            LevelChip(level),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text('Ringkasan pembacaan',
                          style: ts(15, FontWeight.w700)),
                      const SizedBox(height: 10),
                      Panel(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: [
                            _DataRow(
                              'Berat terbaca',
                              weightValid
                                  ? '${data!.weight!.toStringAsFixed(1)} g'
                                  : 'Belum tersedia',
                            ),
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Level volume belum dikalibrasi dari berat kantong.',
                                style: ts(11.5, FontWeight.w500, C.muted),
                              ),
                            ),
                            const Divider(height: 18, color: C.line),
                            _DataRow(
                              'Jumlah tetesan',
                              data?.dropCount == null
                                  ? 'Belum tersedia'
                                  : '${data!.dropCount} tetes',
                            ),
                            const Divider(height: 18, color: C.line),
                            _DataRow(
                              'Laju tetesan',
                              data?.dropsPerMinute == null
                                  ? 'Belum tersedia'
                                  : '${data!.dropsPerMinute!.toStringAsFixed(1)} tetes/mnt',
                            ),
                            const Divider(height: 18, color: C.line),
                            _DataRow(
                              'Flow rate',
                              data?.flowRate == null
                                  ? 'Belum tersedia'
                                  : '${data!.flowRate!.toStringAsFixed(2)} mL/mnt',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (data?.updatedAt != null)
                        Text(
                          'Pembaruan terakhir: ${data!.updatedAt!.toLocal()}',
                          style: ts(11, FontWeight.w500, C.muted),
                        )
                      else
                        Text(
                          'Waktu pembaruan belum valid',
                          style: ts(11, FontWeight.w500, C.muted),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DataRow extends StatelessWidget {
  final String label;
  final String value;

  const _DataRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, style: ts(13, FontWeight.w500, C.muted))),
        const SizedBox(width: 8),
        Text(value, style: ts(13, FontWeight.w700)),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  final List<int> counts;
  final double progress;

  const _RingPainter(this.counts, this.progress);

  static const _colors = [C.alarm, C.warn, C.ok];

  @override
  void paint(Canvas canvas, Size size) {
    const width = 14.0;
    final rect = Rect.fromLTWH(
      width / 2,
      width / 2,
      size.width - width,
      size.height - width,
    );

    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = Colors.white.withOpacity(0.7),
    );

    final total = counts.fold<int>(0, (a, b) => a + b);
    if (total == 0) return;

    const gap = 0.16;
    var start = -math.pi / 2 + gap / 2;

    for (var i = 0; i < counts.length; i++) {
      if (counts[i] == 0) continue;

      final sweep = (counts[i] / total) * 2 * math.pi - gap;

      canvas.drawArc(
        rect,
        start,
        sweep * progress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..color = _colors[i],
      );

      start += sweep + gap;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.counts != counts;
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  final int count;

  const _Legend(this.color, this.label, this.count);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text('$label $count', style: ts(12, FontWeight.w600)),
      ],
    );
  }
}
