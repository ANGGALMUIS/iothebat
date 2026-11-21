import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/bag.dart';
import '../widgets/common.dart';
import 'detail_screen.dart';

class PasienScreen extends StatelessWidget {
  const PasienScreen({super.key});

  void _open(BuildContext context, Bed bed) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => DetailScreen(bed: bed)));

  int _count(Level l) => beds.where((b) => b.level == l).length;

  @override
  Widget build(BuildContext context) {
    final alarms = beds.where((b) => b.level == Level.alarm).toList();
    final rest = beds.where((b) => b.level != Level.alarm).toList()
      ..sort((a, b) => a.level.index.compareTo(b.level.index));
    final nAlarm = _count(Level.alarm);
    final nWarn = _count(Level.warn);
    final nOk = _count(Level.ok);
    final attention = nAlarm + nWarn;
    final ring = (MediaQuery.sizeOf(context).width * 0.56).clamp(160.0, 230.0).toDouble();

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
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(color: C.mintDeep, shape: BoxShape.circle),
                  child: const Icon(Icons.water_drop, size: 20, color: Colors.white),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.local_hospital_outlined, size: 15, color: C.mintDeep),
                    const SizedBox(width: 6),
                    Text('Bangsal Melati', style: ts(12.5, FontWeight.w700, C.mintDeep)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 22),
            Center(
              child: Text('Pantauan Pasien', style: ts(15, FontWeight.w600, C.mintDeep)),
            ),
            const SizedBox(height: 14),
            Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1300),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => SizedBox(
                  width: ring,
                  height: ring,
                  child: Stack(alignment: Alignment.center, children: [
                    CustomPaint(
                      size: Size(ring, ring),
                      painter: _RingPainter([nAlarm, nWarn, nOk], v),
                    ),
                    Container(
                      width: ring - 56,
                      height: ring - 56,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: C.mintDeep.withOpacity(0.16), blurRadius: 20, offset: const Offset(0, 8))],
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text('${(beds.length * v).round()}', style: ts(40, FontWeight.w800, C.ink, 1.05, -1)),
                        Text('infus aktif', style: ts(12.5, FontWeight.w600, C.muted)),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _Legend(C.alarm, 'Alarm', nAlarm),
                const SizedBox(width: 18),
                _Legend(C.warn, 'Peringatan', nWarn),
                const SizedBox(width: 18),
                _Legend(C.ok, 'Normal', nOk),
              ]),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                attention == 0 ? 'Semua infus terpantau aman' : '$attention infus perlu perhatian',
                style: ts(13, FontWeight.w600, attention == 0 ? C.okText : C.alarmText),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 18, offset: Offset(0, -4))],
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final a in alarms.take(1)) ...[
                  _AlarmCard(bed: a, onTap: () => _open(context, a)),
                  const SizedBox(height: 18),
                ],
                Text('Pasien lainnya', style: ts(15, FontWeight.w700)),
                const SizedBox(height: 2),
                Text('Paling mendesak di atas', style: ts(12, FontWeight.w500, C.muted)),
                const SizedBox(height: 10),
                for (final b in rest)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _BedRow(bed: b, onTap: () => _open(context, b)),
                  ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final List<int> counts;
  final double progress;

  const _RingPainter(this.counts, this.progress);

  static const _colors = [C.alarm, C.warn, C.ok];

  @override
  void paint(Canvas canvas, Size s) {
    const w = 14.0;
    final rect = Rect.fromLTWH(w / 2, w / 2, s.width - w, s.height - w);
    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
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
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..color = _colors[i],
      );
      start += sweep + gap;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.counts != counts;
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  final int count;

  const _Legend(this.color, this.label, this.count);

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text('$label $count', style: ts(12, FontWeight.w600)),
      ]);
}

class _AlarmCard extends StatelessWidget {
  final Bed bed;
  final VoidCallback onTap;

  const _AlarmCard({required this.bed, required this.onTap});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: C.alarmTint,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF2C4C4)),
        ),
        child: Column(children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            BagIcon(
              fill: bed.fill,
              width: 30,
              height: 48,
              stroke: C.alarm,
              body: Colors.white,
              fluid: const Color(0xFFE57373),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${bed.name.toUpperCase()} · ALARM', style: ts(11, FontWeight.w700, C.alarmText, null, 0.5)),
                const SizedBox(height: 2),
                Text(bed.title, style: ts(16, FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  '${bed.detail} · sisa ${bed.remaining} mL',
                  style: ts(12.5, FontWeight.w500, const Color(0xFF5B3A3A), 1.35),
                ),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          PillButton('Tangani sekarang', onTap: onTap, color: C.alarm, height: 44),
        ]),
      );
}

class _BedRow extends StatelessWidget {
  final Bed bed;
  final VoidCallback onTap;

  const _BedRow({required this.bed, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final warn = bed.level == Level.warn;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      radius: 16,
      color: warn ? const Color(0xFFFFFBF0) : C.card,
      border: warn ? const Color(0xFFF5D58A) : C.line,
      child: Row(children: [
        BagIcon(fill: bed.fill),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(bed.name, style: ts(15, FontWeight.w700)),
            const SizedBox(height: 2),
            Text(
              bed.level == Level.ok ? bed.detail : bed.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(12.5, FontWeight.w500, C.muted),
            ),
          ]),
        ),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(bed.eta, style: ts(14, FontWeight.w700)),
          const SizedBox(height: 4),
          LevelChip(bed.level),
        ]),
      ]),
    );
  }
}
