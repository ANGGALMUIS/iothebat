import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/mqtt_service.dart';
import '../utils/format.dart';

/// Lihat log payload masuk/keluar dan publish payload JSON manual.
class PayloadScreen extends StatefulWidget {
  const PayloadScreen({super.key});

  @override
  State<PayloadScreen> createState() => _PayloadScreenState();
}

class _PayloadScreenState extends State<PayloadScreen> {
  final svc = MqttService.instance;
  late final TextEditingController _topic =
      TextEditingController(text: svc.ledTopic);
  final _payload = TextEditingController(text: '{"led":1}');

  @override
  void dispose() {
    _topic.dispose();
    _payload.dispose();
    super.dispose();
  }

  void _preset(String topic, String payload) {
    setState(() {
      _topic.text = topic;
      _payload.text = payload;
    });
  }

  void _send() {
    final messenger = ScaffoldMessenger.of(context);
    final topic = _topic.text.trim();
    final payload = _payload.text.trim();
    if (topic.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Topic wajib diisi')));
      return;
    }
    try {
      json.decode(payload);
    } catch (_) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Payload harus JSON valid, contoh {"led":1}')));
      return;
    }
    final ok = svc.publishRaw(topic, payload);
    messenger.showSnackBar(SnackBar(
        content: Text(ok ? 'Terkirim ke $topic' : 'Belum terhubung ke broker')));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: svc,
      builder: (context, child) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Publish payload',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      ActionChip(
                        label: const Text('LED ON'),
                        onPressed: () => _preset(svc.ledTopic, '{"led":1}'),
                      ),
                      ActionChip(
                        label: const Text('LED OFF'),
                        onPressed: () => _preset(svc.ledTopic, '{"led":0}'),
                      ),
                      ActionChip(
                        label: const Text('Contoh suhu'),
                        onPressed: () => _preset(svc.tempTopic, '{"suhu":28.5}'),
                      ),
                      ActionChip(
                        label: const Text('Contoh humidity'),
                        onPressed: () =>
                            _preset(svc.humTopic, '{"humidity":65}'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _topic,
                    decoration: const InputDecoration(
                      labelText: 'Topic',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _payload,
                    minLines: 1,
                    maxLines: 4,
                    style: const TextStyle(fontFamily: 'monospace'),
                    decoration: const InputDecoration(
                      labelText: 'Payload (JSON)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: svc.isConnected ? _send : null,
                      icon: const Icon(Icons.send, size: 18),
                      label: const Text('Kirim'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Text('Log payload (${svc.log.length})',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 16)),
                const Spacer(),
                TextButton(
                  onPressed: svc.log.isEmpty ? null : svc.clearLog,
                  child: const Text('Bersihkan'),
                ),
              ],
            ),
            if (svc.log.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text('Belum ada pesan',
                      style: TextStyle(color: Colors.grey.shade600)),
                ),
              ),
            for (final e in svc.log)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: e.outgoing
                      ? Colors.teal.withAlpha(20)
                      : Colors.grey.withAlpha(20),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      e.outgoing ? Icons.north_east : Icons.south_west,
                      size: 16,
                      color: e.outgoing ? Colors.teal : Colors.grey.shade700,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.topic,
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(e.payload,
                              style: const TextStyle(
                                  fontSize: 12, fontFamily: 'monospace')),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(fmtTime(e.time),
                        style:
                            TextStyle(fontSize: 10, color: Colors.grey.shade600)),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
