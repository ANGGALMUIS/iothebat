import 'package:flutter/material.dart';

import '../models/sensor_record.dart';
import '../services/db_service.dart';
import '../services/mqtt_service.dart';
import '../widgets/trend_chart.dart';

enum RangeMode { latest100, h24, d7 }

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  final svc = MqttService.instance;

  RangeMode _mode = RangeMode.latest100;
  List<SensorRecord> _data = [];
  bool _loading = true;
  int _lastCount = -1;

  @override
  void initState() {
    super.initState();
    svc.addListener(_onSvc);
    _load();
  }

  @override
  void dispose() {
    svc.removeListener(_onSvc);
    super.dispose();
  }

  // muat ulang tiap ada baris riwayat baru
  void _onSvc() {
    if (svc.savedCount != _lastCount) _load();
  }

  Future<void> _load() async {
    _lastCount = svc.savedCount;
    final db = DbService.instance;
    final List<SensorRecord> r;
    switch (_mode) {
      case RangeMode.latest100:
        r = await db.latest(100);
      case RangeMode.h24:
        r = await db.since(DateTime.now().subtract(const Duration(hours: 24)));
      case RangeMode.d7:
        r = await db.since(DateTime.now().subtract(const Duration(days: 7)));
    }
    if (!mounted) return;
    setState(() {
      _data = r;
      _loading = false;
    });
  }

  List<SensorRecord> _downsample(List<SensorRecord> src, {int max = 300}) {
    if (src.length <= max) return src;
    final step = (src.length / max).ceil();
    return [for (var i = 0; i < src.length; i += step) src[i]];
  }

  Future<void> _clear() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus riwayat?'),
        content: const Text('Semua data suhu dan kelembapan yang tersimpan akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    await DbService.instance.clear();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final n = _data.length;
    final avgT =
        n == 0 ? null : _data.map((e) => e.temperature).reduce((a, b) => a + b) / n;
    final avgH =
        n == 0 ? null : _data.map((e) => e.humidity).reduce((a, b) => a + b) / n;
    final chartData = _downsample(_data);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        SegmentedButton<RangeMode>(
          segments: const [
            ButtonSegment(value: RangeMode.latest100, label: Text('100 terbaru')),
            ButtonSegment(value: RangeMode.h24, label: Text('24 jam')),
            ButtonSegment(value: RangeMode.d7, label: Text('7 hari')),
          ],
          selected: {_mode},
          onSelectionChanged: (s) {
            setState(() {
              _mode = s.first;
              _loading = true;
            });
            _load();
          },
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _StatBox(
                label: 'Suhu rata-rata',
                value: avgT == null ? '--' : '${avgT.toStringAsFixed(1)}°C',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatBox(
                label: 'Kelembapan',
                value: avgH == null ? '--' : '${avgH.toStringAsFixed(1)}%',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: _StatBox(label: 'Titik data', value: '$n')),
          ],
        ),
        const SizedBox(height: 14),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          TrendChart(
            title: 'Suhu',
            subtitle: 'Riwayat suhu udara',
            color: Colors.deepOrange.shade600,
            icon: Icons.thermostat,
            unit: '°C',
            data: chartData,
            value: (r) => r.temperature,
            showDate: _mode == RangeMode.d7,
          ),
          const SizedBox(height: 14),
          TrendChart(
            title: 'Kelembapan',
            subtitle: 'Riwayat kelembapan relatif',
            color: Colors.blue.shade600,
            icon: Icons.water_drop,
            unit: '%',
            data: chartData,
            value: (r) => r.humidity,
            showDate: _mode == RangeMode.d7,
          ),
        ],
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: n == 0 ? null : _clear,
          icon: const Icon(Icons.delete_outline),
          label: const Text('Hapus riwayat'),
        ),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  const _StatBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
          const SizedBox(height: 4),
          Text(value,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
