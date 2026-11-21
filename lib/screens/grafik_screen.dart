import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/common.dart';

class GrafikScreen extends StatelessWidget {
  final Bed bed;

  const GrafikScreen({super.key, required this.bed});

  List<FlSpot> _spots(List<double> v) => [for (var i = 0; i < v.length; i++) FlSpot(i.toDouble(), v[i])];

  @override
  Widget build(BuildContext context) {
    final s = styleOf(bed.level == Level.ok ? Level.ok : Level.warn);
    final delta = (weightSeries.last - dripSeries.last).round();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: detailBar(context, bed.name, action: LevelChip(bed.level)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text('Grafik & verifikasi', style: ts(20, FontWeight.w700)),
          const SizedBox(height: 2),
          Text('Bandingkan sensor tetes dan load cell', style: ts(12.5, FontWeight.w500, C.muted)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: s.tint, borderRadius: BorderRadius.circular(12)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(s.icon, size: 18, color: s.text),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(bed.title, style: ts(13.5, FontWeight.w700, s.text)),
                  const SizedBox(height: 2),
                  Text(bed.detail, style: ts(12.5, FontWeight.w500, s.text, 1.35)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          Panel(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('Volume terinfus (mL)', style: ts(14, FontWeight.w700))),
                Text('30 menit terakhir', style: ts(11.5, FontWeight.w500, C.muted)),
              ]),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: C.warnTint,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: C.warn),
                  ),
                  child: Text('Δ $delta mL', style: ts(11.5, FontWeight.w700, C.warnText)),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(height: 180, child: _chart()),
              const SizedBox(height: 10),
              Wrap(spacing: 16, runSpacing: 6, children: [
                _Legend(C.blue, false, 'Sensor tetes ${dripSeries.last.round()}'),
                _Legend(C.ink, true, 'Load cell ${weightSeries.last.round()}'),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          Panel(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Kemungkinan penyebab', style: ts(14, FontWeight.w700)),
              const SizedBox(height: 10),
              const Wrap(spacing: 6, runSpacing: 6, children: [
                _Tag('Tetes terlewat'),
                _Tag('Sensor bergeser'),
                _Tag('Aliran bebas'),
              ]),
              const SizedBox(height: 12),
              const Divider(height: 1, color: C.line),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: Text('Faktor tetes terukur', style: ts(12.5, FontWeight.w500, C.muted))),
                const SizedBox(width: 8),
                Text('18,3 tetes/mL (diatur 20)', style: ts(12.5, FontWeight.w700)),
              ]),
            ]),
          ),
          const SizedBox(height: 20),
          PillButton('Tandai sudah diperiksa', onTap: () => Navigator.pop(context)),
        ],
      ),
    );
  }

  Widget _chart() => LineChart(
        LineChartData(
          minX: 0,
          maxX: 4,
          minY: 0,
          maxY: 250,
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: 60,
            getDrawingHorizontalLine: (_) => const FlLine(color: C.line, strokeWidth: 1),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                interval: 60,
                getTitlesWidget: (v, _) => Text('${v.toInt()}', style: ts(10.5, FontWeight.w500, C.muted)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 1,
                reservedSize: 24,
                getTitlesWidget: (v, _) {
                  const labels = {0: '-30', 2: '-15', 4: 'sekarang'};
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(labels[v.toInt()] ?? '', style: ts(10.5, FontWeight.w500, C.muted)),
                  );
                },
              ),
            ),
          ),
          lineTouchData: const LineTouchData(enabled: false),
          lineBarsData: [
            LineChartBarData(
              spots: _spots(dripSeries),
              color: C.blue,
              barWidth: 3,
              isCurved: false,
              dotData: const FlDotData(show: false),
            ),
            LineChartBarData(
              spots: _spots(weightSeries),
              color: C.ink,
              barWidth: 2.2,
              isCurved: false,
              dashArray: [6, 5],
              dotData: const FlDotData(show: false),
            ),
          ],
        ),
      );
}

class _Legend extends StatelessWidget {
  final Color color;
  final bool dashed;
  final String text;

  const _Legend(this.color, this.dashed, this.text);

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 22,
          height: 6,
          child: dashed
              ? Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  for (var i = 0; i < 3; i++) Container(width: 5, height: 2.5, color: color),
                ])
              : Center(child: Container(height: 3, color: color)),
        ),
        const SizedBox(width: 6),
        Text(text, style: ts(12, FontWeight.w600)),
      ]);
}

class _Tag extends StatelessWidget {
  final String text;

  const _Tag(this.text);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: C.blueTint, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: ts(12, FontWeight.w600, C.blueText)),
      );
}
