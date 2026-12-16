import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/infusion_history.dart';
import '../services/eta_background_service.dart';
import '../services/infusion_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

class GrafikScreen extends StatelessWidget {
  const GrafikScreen({super.key});

  static final InfusionService _service = InfusionService();

  List<FlSpot> _spots(
    List<InfusionHistory> records,
    double Function(InfusionHistory) getValue,
  ) {
    return [
      for (var i = 0; i < records.length; i++)
        FlSpot(i.toDouble(), getValue(records[i])),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: detailBar(context, 'Grafik monitoring'),
      body: ValueListenableBuilder<List<InfusionHistory>>(
        valueListenable: EtaBackgroundService.instance.riwayatLokal,
        builder: (context, localHistory, _) {
          return StreamBuilder<List<InfusionHistory>>(
            stream: _service.historyStream(limit: 30),
            builder: (context, snapshot) {
              final firebaseRecords = snapshot.data ?? [];
              final lokal = localHistory.length > 30
                  ? localHistory.sublist(localHistory.length - 30)
                  : localHistory;
              final pakaiLokal = lokal.isNotEmpty &&
                  (firebaseRecords.isEmpty ||
                      lokal.last.timestampMs >
                          firebaseRecords.last.timestampMs + 5000);

              final records = pakaiLokal ? lokal : firebaseRecords;
              final sumber = pakaiLokal
                  ? 'Sumber: riwayat lokal dari infusion/monitoring '
                      '(${records.length} sampel)'
                  : 'Sumber: Firebase RTDB · infusion/history '
                      '(tetes LDR & load cell)';

              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData &&
                  records.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError && records.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Gagal membaca histori Firebase:\n${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: ts(13, FontWeight.w500, C.alarmText),
                    ),
                  ),
                );
              }

              if (records.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.show_chart,
                          size: 48,
                          color: C.muted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Belum ada data histori',
                          style: ts(16, FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Grafik akan muncul setelah perangkat mengirim data '
                          'monitoring atau historis sensor.',
                          textAlign: TextAlign.center,
                          style: ts(12.5, FontWeight.w500, C.muted),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final latest = records.last;
              final awal = records.first;
              final infusLdr =
                  math.max(latest.irVolumeMl - awal.irVolumeMl, 0.0);
              final infusLoadCell =
                  math.max(awal.weightVolumeMl - latest.weightVolumeMl, 0.0);
              final difference = (infusLoadCell - infusLdr).abs();

              final maxValue = records
                  .expand((e) => [
                        math.max(e.irVolumeMl - awal.irVolumeMl, 0.0),
                        math.max(awal.weightVolumeMl - e.weightVolumeMl, 0.0),
                      ])
                  .fold<double>(0, (a, b) => a > b ? a : b);

              final maxY = maxValue <= 0 ? 10.0 : maxValue * 1.2;

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  Text(
                    'Grafik & verifikasi',
                    style: ts(20, FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Perbandingan sensor tetes dan load cell',
                    style: ts(12.5, FontWeight.w500, C.muted),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sumber,
                    style: ts(11, FontWeight.w500, C.muted),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: difference > 20 ? C.warnTint : C.blueTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          difference > 20
                              ? Icons.warning_amber_rounded
                              : Icons.info_outline,
                          size: 20,
                          color: difference > 20 ? C.warnText : C.blueText,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                difference > 20
                                    ? 'Selisih melewati ambang batas'
                                    : 'Perbandingan pembacaan sensor',
                                style: ts(
                                  13,
                                  FontWeight.w700,
                                  difference > 20 ? C.warnText : C.blueText,
                                ),
                              ),
                              Text(
                                'Selisih terakhir ${difference.toStringAsFixed(1)} mL · Ambang 20 mL',
                                style: ts(12, FontWeight.w500, C.muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Panel(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Volume terinfus (mL)',
                                style: ts(14, FontWeight.w700),
                              ),
                            ),
                            Text(
                              '${records.length} data',
                              style: ts(11.5, FontWeight.w500, C.muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 210,
                          child: LineChart(
                            LineChartData(
                              minX: 0,
                              maxX: records.length > 1
                                  ? (records.length - 1).toDouble()
                                  : 1,
                              minY: 0,
                              maxY: maxY,
                              borderData: FlBorderData(show: false),
                              gridData: FlGridData(
                                drawVerticalLine: false,
                                getDrawingHorizontalLine: (_) => const FlLine(
                                  color: C.line,
                                  strokeWidth: 1,
                                ),
                              ),
                              titlesData: FlTitlesData(
                                topTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                rightTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 38,
                                    getTitlesWidget: (value, _) => Text(
                                      value.toStringAsFixed(0),
                                      style: ts(10, FontWeight.w500, C.muted),
                                    ),
                                  ),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 24,
                                    interval: records.length > 1
                                        ? (records.length / 4).ceilToDouble()
                                        : 1,
                                    getTitlesWidget: (value, _) {
                                      final index = value.round();

                                      if (index < 0 ||
                                          index >= records.length) {
                                        return const SizedBox.shrink();
                                      }

                                      final time =
                                          records[index].timestamp.toLocal();

                                      return Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                                          style:
                                              ts(9, FontWeight.w500, C.muted),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              lineTouchData: const LineTouchData(
                                enabled: true,
                              ),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: _spots(
                                    records,
                                    (e) => math.max(
                                      e.irVolumeMl - awal.irVolumeMl,
                                      0.0,
                                    ),
                                  ),
                                  color: C.blue,
                                  barWidth: 3,
                                  isCurved: false,
                                  dotData: const FlDotData(show: false),
                                ),
                                LineChartBarData(
                                  spots: _spots(
                                    records,
                                    (e) => math.max(
                                      awal.weightVolumeMl - e.weightVolumeMl,
                                      0.0,
                                    ),
                                  ),
                                  color: C.ink,
                                  barWidth: 2.2,
                                  isCurved: false,
                                  dashArray: [6, 5],
                                  dotData: const FlDotData(show: false),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 16,
                          runSpacing: 8,
                          children: [
                            _Legend(C.blue, false, 'Tetes (LDR)'),
                            _Legend(C.ink, true, 'Load cell'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Panel(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pembacaan terakhir',
                          style: ts(14, FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        _ValueRow(
                          'Volume terinfus (LDR)',
                          '${infusLdr.toStringAsFixed(1)} mL',
                        ),
                        const Divider(height: 18, color: C.line),
                        _ValueRow(
                          'Volume terinfus (load cell)',
                          '${infusLoadCell.toStringAsFixed(1)} mL',
                        ),
                        const Divider(height: 18, color: C.line),
                        _ValueRow(
                          'Sisa volume (load cell)',
                          '${latest.weightVolumeMl.toStringAsFixed(1)} mL',
                        ),
                        const Divider(height: 18, color: C.line),
                        _ValueRow(
                          'Selisih',
                          '${difference.toStringAsFixed(1)} mL',
                        ),
                        const Divider(height: 18, color: C.line),
                        _ValueRow(
                          'Waktu',
                          latest.timestamp.toLocal().toString(),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _ValueRow extends StatelessWidget {
  final String label;
  final String value;

  const _ValueRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: ts(12.5, FontWeight.w500, C.muted),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: ts(12.5, FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final bool dashed;
  final String text;

  const _Legend(this.color, this.dashed, this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 22,
          height: 6,
          child: dashed
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Container(
                        width: 5,
                        height: 2.5,
                        color: color,
                      ),
                  ],
                )
              : Center(
                  child: Container(height: 3, color: color),
                ),
        ),
        const SizedBox(width: 6),
        Text(text, style: ts(12, FontWeight.w600)),
      ],
    );
  }
}
