import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/sensor_record.dart';
import '../utils/format.dart';

/// Kartu grafik garis untuk satu besaran (suhu atau kelembapan).
class TrendChart extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color color;
  final IconData icon;
  final String unit;
  final List<SensorRecord> data;
  final double Function(SensorRecord) value;
  final bool showDate;

  const TrendChart({
    super.key,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.icon,
    required this.unit,
    required this.data,
    required this.value,
    this.showDate = false,
  });

  @override
  Widget build(BuildContext context) {
    final values = data.map(value).toList();
    final n = values.length;
    const small = TextStyle(fontSize: 10, color: Colors.grey);

    Widget body;
    String rangeText = '-';
    if (n == 0) {
      body = const SizedBox(
        height: 180,
        child: Center(child: Text('Belum ada data tersimpan')),
      );
    } else {
      final minV = values.reduce(math.min);
      final maxV = values.reduce(math.max);
      rangeText =
          '${minV.toStringAsFixed(1)}–${maxV.toStringAsFixed(1)} $unit';
      var pad = (maxV - minV) * 0.15;
      if (pad < 1) pad = 1;
      final step = math.max(1, (n / 4).ceil());
      final decimals = (maxV - minV) < 5 ? 1 : 0;

      body = SizedBox(
        height: 200,
        child: LineChart(
          LineChartData(
            minX: 0,
            maxX: math.max(1, n - 1).toDouble(),
            minY: minV - pad,
            maxY: maxV + pad,
            gridData: const FlGridData(show: true, drawVerticalLine: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  getTitlesWidget: (v, meta) {
                    if (v == meta.min || v == meta.max) {
                      return const SizedBox.shrink();
                    }
                    return Text(v.toStringAsFixed(decimals), style: small);
                  },
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  interval: step.toDouble(),
                  getTitlesWidget: (v, meta) {
                    final i = v.round();
                    if (i < 0 || i >= n) return const SizedBox.shrink();
                    final t = data[i].timestamp;
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(showDate ? fmtDm(t) : fmtHm(t), style: small),
                    );
                  },
                ),
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: [for (var i = 0; i < n; i++) FlSpot(i.toDouble(), values[i])],
                isCurved: true,
                curveSmoothness: 0.2,
                color: color,
                barWidth: 3,
                dotData: FlDotData(show: n <= 30),
                belowBarData: BarAreaData(show: true, color: color.withAlpha(40)),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withAlpha(30),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15)),
                    Text(subtitle,
                        style:
                            TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withAlpha(25),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(rangeText,
                    style: TextStyle(
                        color: color, fontSize: 11, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          body,
        ],
      ),
    );
  }
}
