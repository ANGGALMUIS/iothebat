import 'package:flutter/material.dart';

import '../data.dart';
import '../models/infusion_event.dart';
import '../services/infusion_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

class RiwayatScreen extends StatefulWidget {
  const RiwayatScreen({super.key, this.service});

  final InfusionService? service;

  @override
  State<RiwayatScreen> createState() => _RiwayatScreenState();
}

class _RiwayatScreenState extends State<RiwayatScreen> {
  int _filter = 0;
  final Set<String> _updatingEvents = {};

  static const _labels = ['Semua', 'Bahaya', 'Peringatan'];

  late final InfusionService _service = widget.service ?? InfusionService();

  Future<void> _tandaiDitangani(InfusionEvent event) async {
    setState(() => _updatingEvents.add(event.id));
    try {
      await _service.tandaiEventDitangani(event.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Gagal memperbarui alarm di Firebase: $e')),
        );
    } finally {
      if (mounted) setState(() => _updatingEvents.remove(event.id));
    }
  }

  Level _getLevel(InfusionEvent event) {
    if (event.isAlarm) return Level.alarm;
    if (event.isWarning) return Level.warn;
    return Level.info;
  }

  String _formatTime(DateTime dateTime) {
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  List<InfusionEvent> _filterItems(List<InfusionEvent> events) {
    final filtered = switch (_filter) {
      1 => events.where((e) => e.isAlarm).toList(),
      2 => events.where((e) => e.isWarning).toList(),
      _ => events,
    };

    filtered.sort(
      (a, b) => b.timestampMs.compareTo(a.timestampMs),
    );

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const PageTitle(
          'Riwayat Peringatan',
          subtitle: 'Bangsal Melati · Bed 01',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _labels.length; i++)
                GestureDetector(
                  onTap: () => setState(() => _filter = i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: i == _filter ? C.blue : C.card,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: i == _filter ? C.blue : C.line,
                      ),
                    ),
                    child: Text(
                      _labels[i],
                      style: ts(
                        12.5,
                        FontWeight.w600,
                        i == _filter ? Colors.white : C.ink,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<InfusionEvent>>(
            stream: _service.eventsStream(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    'Gagal mengambil riwayat dari Firebase',
                    style: ts(13, FontWeight.w500, C.muted),
                  ),
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              final allItems = snapshot.data ?? [];
              final items = _filterItems(allItems);

              if (items.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Belum ada kejadian',
                      style: ts(13, FontWeight.w500, C.muted),
                    ),
                  ),
                );
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  Text(
                    'Riwayat terbaru',
                    style: ts(
                      12,
                      FontWeight.w700,
                      C.muted,
                      null,
                      0.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final event in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _Item(
                        event: event,
                        level: _getLevel(event),
                        time: _formatTime(event.timestamp),
                        handledTime: event.handledAtMs == null
                            ? null
                            : _formatTime(
                                DateTime.fromMillisecondsSinceEpoch(
                                  event.handledAtMs!,
                                ).toLocal(),
                              ),
                        isUpdating: _updatingEvents.contains(event.id),
                        onMarkHandled: event.isAlarm && !event.handled
                            ? () => _tandaiDitangani(event)
                            : null,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Item extends StatelessWidget {
  final InfusionEvent event;
  final Level level;
  final String time;
  final String? handledTime;
  final bool isUpdating;
  final VoidCallback? onMarkHandled;

  const _Item({
    required this.event,
    required this.level,
    required this.time,
    required this.handledTime,
    required this.isUpdating,
    required this.onMarkHandled,
  });

  @override
  Widget build(BuildContext context) {
    final s = styleOf(level);
    final alarm = level == Level.alarm;
    final warning = level == Level.warn;
    final berwarna = alarm || warning;

    return Panel(
      color: berwarna ? s.tint : C.card,
      border: berwarna ? s.solid.withValues(alpha: 0.45) : C.line,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: berwarna ? s.solid : s.tint,
              shape: BoxShape.circle,
            ),
            child: Icon(
              s.icon,
              size: 17,
              color: berwarna ? s.onSolid : s.text,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.label.toUpperCase(),
                        style: ts(
                          10.5,
                          FontWeight.w700,
                          s.text,
                          null,
                          0.4,
                        ),
                      ),
                    ),
                    Text(
                      time,
                      style: ts(11.5, FontWeight.w500, C.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  event.title,
                  style: ts(14, FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  event.detail,
                  style: ts(12.5, FontWeight.w500, C.muted, 1.35),
                ),
                if (onMarkHandled != null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: isUpdating ? null : onMarkHandled,
                      icon: isUpdating
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline, size: 16),
                      label: const Text('Sudah ditangani'),
                    ),
                  ),
                ] else if (event.handled) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.check_circle,
                        size: 14,
                        color: C.okText,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        handledTime == null
                            ? 'Sudah ditangani'
                            : 'Sudah ditangani · $handledTime',
                        style: ts(11.5, FontWeight.w600, C.okText),
                      ),
                    ],
                  ),
                ],
                if (event.notifikasiTerkirim) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.notifications_active_outlined,
                        size: 12,
                        color: C.okText,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Notifikasi Firebase terkirim',
                        style: ts(11.5, FontWeight.w600, C.okText),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
