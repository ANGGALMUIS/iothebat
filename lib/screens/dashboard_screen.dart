import 'package:flutter/material.dart';

import '../services/mqtt_service.dart';
import '../services/suggestion_engine.dart';
import '../utils/format.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final svc = MqttService.instance;
    return ListenableBuilder(
      listenable: svc,
      builder: (context, child) {
        final suggestion = SuggestionEngine.evaluate(svc.temperature, svc.humidity);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            _ConnectionCard(svc: svc),
            const SizedBox(height: 18),
            Row(
              children: [
                const Text('Kondisi ruangan',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const Spacer(),
                Text(
                  svc.lastUpdate == null
                      ? 'Menunggu data...'
                      : 'Diperbarui ${fmtTime(svc.lastUpdate!)}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _SensorCard(
                    icon: Icons.thermostat,
                    color: Colors.deepOrange.shade600,
                    label: 'Suhu',
                    value: svc.temperature?.toStringAsFixed(1),
                    unit: '°C',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SensorCard(
                    icon: Icons.water_drop,
                    color: Colors.blue.shade600,
                    label: 'Kelembapan',
                    value: svc.humidity?.toStringAsFixed(1),
                    unit: '%',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _SuggestionCard(suggestion: suggestion),
            const SizedBox(height: 12),
            _LedCard(svc: svc),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.storage, size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    svc.lastSaved == null
                        ? 'Riwayat tersimpan otomatis ke SQLite'
                        : 'Riwayat tersimpan ${fmtTime(svc.lastSaved!)} (${svc.savedCount} data sesi ini)',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _ConnectionCard extends StatelessWidget {
  final MqttService svc;
  const _ConnectionCard({required this.svc});

  @override
  Widget build(BuildContext context) {
    final (color, title) = switch (svc.status) {
      ConnStatus.connected => (Colors.green.shade700, 'Broker terhubung'),
      ConnStatus.connecting => (Colors.orange.shade800, 'Menghubungkan ulang...'),
      ConnStatus.disconnected => (Colors.red.shade700, 'Broker terputus'),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withAlpha(35),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.wifi, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: color, fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 2),
                Text('${svc.host}:${svc.port} • ${svc.username}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade800)),
              ],
            ),
          ),
          if (svc.status == ConnStatus.disconnected)
            TextButton(
              onPressed: () async {
                final ok = await svc.reconnect();
                if (!ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(svc.error ?? 'Gagal terhubung')),
                  );
                }
              },
              child: const Text('Hubungkan'),
            ),
        ],
      ),
    );
  }
}

class _SensorCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String? value;
  final String unit;

  const _SensorCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(60)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(height: 10),
          Text(label,
              style: TextStyle(color: color, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value ?? '--',
                  style: const TextStyle(
                      fontSize: 34, fontWeight: FontWeight.w800)),
              const SizedBox(width: 4),
              Text(unit,
                  style: TextStyle(
                      color: color, fontSize: 16, fontWeight: FontWeight.w700)),
            ],
          ),
        ],
      ),
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  final Suggestion suggestion;
  const _SuggestionCard({required this.suggestion});

  @override
  Widget build(BuildContext context) {
    final color = switch (suggestion.level) {
      SuggestionLevel.ok => Colors.green.shade700,
      SuggestionLevel.info => Colors.blue.shade700,
      SuggestionLevel.warning => Colors.orange.shade800,
      SuggestionLevel.danger => Colors.red.shade700,
    };
    final icon = switch (suggestion.level) {
      SuggestionLevel.ok => Icons.check_circle_outline,
      SuggestionLevel.info => Icons.info_outline,
      SuggestionLevel.warning => Icons.warning_amber_rounded,
      SuggestionLevel.danger => Icons.error_outline,
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withAlpha(60)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(suggestion.title,
                    style: TextStyle(
                        color: color, fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 4),
                for (final m in suggestion.messages)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(m, style: const TextStyle(fontSize: 13)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LedCard extends StatelessWidget {
  final MqttService svc;
  const _LedCard({required this.svc});

  @override
  Widget build(BuildContext context) {
    final on = svc.ledOn;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: on ? Colors.amber.shade600 : Colors.grey.shade300,
          width: on ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: (on ? Colors.amber : Colors.grey).withAlpha(40),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.lightbulb,
                color: on ? Colors.amber.shade700 : Colors.grey, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Kontrol LED',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                Text(on ? 'LED menyala' : 'LED mati',
                    style: TextStyle(
                        color: on ? Colors.amber.shade800 : Colors.grey.shade700,
                        fontWeight: FontWeight.w600)),
                Text(on ? 'payload {"led":1}' : 'payload {"led":0}',
                    style: TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                        color: Colors.grey.shade600)),
              ],
            ),
          ),
          Switch(
            value: on,
            onChanged: svc.isConnected ? (v) => svc.publishLed(v) : null,
          ),
        ],
      ),
    );
  }
}
