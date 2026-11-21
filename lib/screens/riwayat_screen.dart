import 'package:flutter/material.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/common.dart';

class RiwayatScreen extends StatefulWidget {
  const RiwayatScreen({super.key});

  @override
  State<RiwayatScreen> createState() => _RiwayatScreenState();
}

class _RiwayatScreenState extends State<RiwayatScreen> {
  int _filter = 0;

  static const _labels = ['Semua', 'Alarm', 'Peringatan'];

  List<Event> get _items {
    final Iterable<Event> source = switch (_filter) {
      1 => events.where((e) => e.level == Level.alarm),
      2 => events.where((e) => e.level == Level.warn),
      _ => events,
    };
    final list = source.toList();
    list.sort((a, b) => b.time.compareTo(a.time));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Column(children: [
      const PageTitle('Riwayat Peringatan', subtitle: 'Bangsal Melati · semua bed'),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < _labels.length; i++)
            GestureDetector(
              onTap: () => setState(() => _filter = i),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: i == _filter ? C.blue : C.card,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: i == _filter ? C.blue : C.line),
                ),
                child: Text(
                  _labels[i],
                  style: ts(12.5, FontWeight.w600, i == _filter ? Colors.white : C.ink),
                ),
              ),
            ),
        ]),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text('Hari ini', style: ts(12, FontWeight.w700, C.muted, null, 0.4)),
            const SizedBox(height: 8),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Center(child: Text('Belum ada kejadian', style: ts(13, FontWeight.w500, C.muted))),
              ),
            for (final e in items)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: _Item(e)),
          ],
        ),
      ),
    ]);
  }
}

class _Item extends StatelessWidget {
  final Event event;

  const _Item(this.event);

  @override
  Widget build(BuildContext context) {
    final s = styleOf(event.level);
    final alarm = event.level == Level.alarm;
    return Panel(
      color: alarm ? const Color(0xFFFFF7F6) : C.card,
      border: alarm ? const Color(0xFFF2C4C4) : C.line,
      padding: const EdgeInsets.all(12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: alarm ? s.solid : s.tint, shape: BoxShape.circle),
          child: Icon(s.icon, size: 17, color: alarm ? Colors.white : s.text),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(s.label.toUpperCase(), style: ts(10.5, FontWeight.w700, s.text, null, 0.4))),
              Text(event.time, style: ts(11.5, FontWeight.w500, C.muted)),
            ]),
            const SizedBox(height: 2),
            Text(event.title, style: ts(14, FontWeight.w700)),
            const SizedBox(height: 2),
            Text(event.detail, style: ts(12.5, FontWeight.w500, C.muted, 1.35)),
            if (event.telegram) ...[
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.send_outlined, size: 12, color: C.okText),
                const SizedBox(width: 5),
                Text('Telegram terkirim', style: ts(11.5, FontWeight.w600, C.okText)),
              ]),
            ],
          ]),
        ),
      ]),
    );
  }
}
