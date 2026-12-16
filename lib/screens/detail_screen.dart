import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data.dart';
import '../models/eta_prediksi.dart';
import '../models/infusion_history.dart';
import '../models/infusion_monitoring.dart';
import '../services/eta_background_service.dart';
import '../services/infusion_service.dart';
import '../theme.dart';
import '../widgets/bag.dart';
import '../widgets/common.dart';
import 'grafik_screen.dart';

class DetailScreen extends StatefulWidget {
  final InfusionMonitoring data;
  final bool isOnline;

  const DetailScreen({
    super.key,
    required this.data,
    required this.isOnline,
  });

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  final InfusionService _infusionService = InfusionService();
  late final Stream<InfusionMonitoring?> _monitoringStream =
      _infusionService.monitoringStream();

  static const int _offlineAfterSeconds = 15;

  Level _getLevel(InfusionMonitoring data, bool isOnline) {
    final complete = data.hasValidWeight &&
        data.dropCount != null &&
        data.dropsPerMinute != null &&
        data.flowRate != null;

    return levelMonitoring(
      status: data.status,
      online: isOnline,
      lengkap: complete,
    );
  }

  bool _isOnline(InfusionMonitoring data) {
    final updatedAt = data.updatedAt;
    if (updatedAt == null) return false;

    final age = DateTime.now().difference(updatedAt).inSeconds;
    return age <= _offlineAfterSeconds && age >= 0;
  }

  String _format(double? value, String unit) {
    if (value == null) return 'Belum tersedia';
    return '${value.toStringAsFixed(1)} $unit';
  }

  String _statusTitle(Level level, bool isOnline) {
    if (!isOnline) {
      return switch (level) {
        Level.alarm => 'Perangkat offline, status terakhir bahaya',
        Level.warn => 'Perangkat offline, status terakhir peringatan',
        _ => 'Perangkat offline',
      };
    }

    return switch (level) {
      Level.alarm => 'Aliran infus bermasalah',
      Level.warn => 'Perlu pemeriksaan',
      Level.ok => 'Monitoring normal',
      Level.info => 'Data belum lengkap',
    };
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<InfusionMonitoring?>(
      stream: _monitoringStream,
      builder: (context, snapshot) {
        final data = snapshot.data ?? widget.data;
        final isOnline = snapshot.hasData ? _isOnline(data) : widget.isOnline;
        final level = _getLevel(data, isOnline);
        return ValueListenableBuilder<InfusionHistory?>(
          valueListenable: EtaBackgroundService.instance.riwayatTerakhir,
          builder: (context, terakhir, _) =>
              _buildScreen(context, data, isOnline, level, terakhir),
        );
      },
    );
  }

  Widget _buildScreen(
    BuildContext context,
    InfusionMonitoring data,
    bool isOnline,
    Level level,
    InfusionHistory? terakhir,
  ) {
    final style = styleOf(level);

    final weightValid = data.hasValidWeight;
    final weight = weightValid ? data.weight : null;
    final riwayat = EtaBackgroundService.instance.riwayatLokal.value;
    final terbaru = riwayat.isNotEmpty ? riwayat.last : terakhir;
    final adaTren = riwayat.length >= 2;
    final awal = adaTren ? riwayat.first : null;
    final volumeLdr = terbaru?.irVolumeMl;
    final volumeSisa = terbaru?.weightVolumeMl;
    final infusLdr =
        adaTren ? math.max(terbaru!.irVolumeMl - awal!.irVolumeMl, 0.0) : null;
    final infusLoadCell = adaTren
        ? math.max(awal!.weightVolumeMl - terbaru!.weightVolumeMl, 0.0)
        : null;
    final selisih = (infusLdr != null && infusLoadCell != null)
        ? (infusLoadCell - infusLdr).abs()
        : null;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: detailBar(
        context,
        'Bed 01',
        action: LevelChip(level),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text('Monitoring infus', style: ts(20, FontWeight.w700)),
          const SizedBox(height: 2),
          Text(
            'Bangsal Melati · Bed 01',
            style: ts(12.5, FontWeight.w500, C.muted),
          ),
          const SizedBox(height: 14),

          // Ringkasan cairan infus
          Panel(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                DripIllustration(
                  fill: 0,
                  width: 72,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ValueListenableBuilder<EtaPrediksi?>(
                    valueListenable: EtaBackgroundService.instance.prediksi,
                    builder: (context, eta, _) {
                      final siap = eta?.berhasil ?? false;
                      final teks =
                          eta == null ? 'Menunggu data sensor' : eta.teksEta;
                      final label = eta?.labelSumber ?? 'Prediksi ML';
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Perkiraan habis dalam',
                            style: ts(12, FontWeight.w500, C.muted),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            teks,
                            style: ts(
                              21,
                              FontWeight.w800,
                              siap ? C.ink : C.muted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: siap ? C.blueTint : C.track,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              label,
                              style: ts(
                                11,
                                FontWeight.w700,
                                siap ? C.blueText : C.muted,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Berat terbaca',
                                style: ts(12.5, FontWeight.w500, C.muted),
                              ),
                              Text(
                                weight == null
                                    ? 'Belum valid'
                                    : '${weight.toStringAsFixed(1)} g',
                                style: ts(12.5, FontWeight.w700),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: 0,
                              minHeight: 8,
                              backgroundColor: C.track,
                              color: C.blue,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            volumeSisa == null
                                ? 'Menunggu data volume dari sensor.'
                                : 'Perkiraan volume tersisa: '
                                    '${volumeSisa.toStringAsFixed(1)} mL',
                            style: ts(12, FontWeight.w500, C.muted),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Status monitoring
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: style.tint,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: style.solid.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(style.icon, size: 18, color: style.text),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _statusTitle(level, isOnline),
                        style: ts(13.5, FontWeight.w700, style.text),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isOnline
                            ? 'Status Firebase: ${data.status}'
                            : 'Data perangkat tidak memiliki timestamp valid atau sudah kedaluwarsa.',
                        style: ts(12.5, FontWeight.w500, style.text, 1.35),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          Text('Ringkasan sensor', style: ts(15, FontWeight.w700)),
          const SizedBox(height: 10),

          Panel(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 2,
            ),
            child: Column(
              children: [
                _InfoRow(
                  Icons.water_drop_outlined,
                  C.blueTint,
                  C.blue,
                  'Jumlah tetesan',
                  data.dropCount == null
                      ? 'Belum tersedia'
                      : '${data.dropCount} tetes',
                ),
                const Divider(height: 1, color: C.line),
                _InfoRow(
                  Icons.speed,
                  C.aquaTint,
                  C.aqua,
                  'Laju tetes',
                  _format(data.dropsPerMinute, 'tetes/mnt'),
                ),
                const Divider(height: 1, color: C.line),
                _InfoRow(
                  Icons.waves,
                  C.blueTint,
                  C.blue,
                  'Flow rate',
                  _format(data.flowRate, 'mL/mnt'),
                ),
                const Divider(height: 1, color: C.line),
                _InfoRow(
                  Icons.scale_outlined,
                  C.aquaTint,
                  C.aqua,
                  'Berat load cell',
                  _format(weight, 'g'),
                ),
                const Divider(height: 1, color: C.line),
                _InfoRow(
                  Icons.science_outlined,
                  C.blueTint,
                  C.blue,
                  'Faktor tetes',
                  data.dropFactor == null
                      ? 'Belum tersedia'
                      : '${data.dropFactor} tetes/mL',
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Verifikasi sensor tetes LDR dan load cell
          Panel(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Verifikasi tetes LDR & load cell',
                        style: ts(14, FontWeight.w700),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: C.blueTint,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        'Ambang 20 mL',
                        style: ts(11, FontWeight.w700, C.blueText),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _VerificationRow(
                  label: 'Tetes (LDR)',
                  value: volumeLdr == null
                      ? 'Belum tersedia'
                      : '${volumeLdr.toStringAsFixed(1)} mL terinfus'
                          '${adaTren ? ' · ${infusLdr!.toStringAsFixed(1)} mL tren' : ''}',
                ),
                const SizedBox(height: 10),
                _VerificationRow(
                  label: 'Load cell (berat)',
                  value: volumeSisa != null
                      ? '${volumeSisa.toStringAsFixed(1)} mL sisa'
                      : weight == null
                          ? 'Belum valid'
                          : '${weight.toStringAsFixed(1)} g',
                ),
                const SizedBox(height: 12),
                Text(
                  selisih == null
                      ? 'Turunkan volume dari berat load cell; verifikasi tren '
                          'LDR vs load cell membutuhkan minimal dua sampel.'
                      : selisih > 20
                          ? 'Selisih tren volume terinfus ${selisih.toStringAsFixed(1)} mL melewati ambang 20 mL.'
                          : 'Selisih tren volume terinfus ${selisih.toStringAsFixed(1)} mL masih dalam ambang 20 mL.',
                  style: ts(12, FontWeight.w500, C.muted, 1.4),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          if (data.updatedAt != null)
            Text(
              'Pembaruan terakhir: ${data.updatedAt!.toLocal()}',
              style: ts(11, FontWeight.w500, C.muted),
            )
          else
            Text(
              'Timestamp belum valid',
              style: ts(11, FontWeight.w500, C.muted),
            ),

          const SizedBox(height: 20),

          PillButton(
            'Lihat grafik & verifikasi',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const GrafikScreen(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final Color color;
  final String label;
  final String value;

  const _InfoRow(
    this.icon,
    this.tint,
    this.color,
    this.label,
    this.value,
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          IconChip(icon, tint, color, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: ts(13.5, FontWeight.w500)),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: ts(13.5, FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _VerificationRow extends StatelessWidget {
  final String label;
  final String value;

  const _VerificationRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: ts(12.5, FontWeight.w500, C.muted)),
        const SizedBox(width: 8),
        Text(value, style: ts(12.5, FontWeight.w700)),
      ],
    );
  }
}
