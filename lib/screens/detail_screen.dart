import 'package:flutter/material.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/bag.dart';
import '../widgets/common.dart';
import 'grafik_screen.dart';

class DetailScreen extends StatelessWidget {
  final Bed bed;

  const DetailScreen({super.key, required this.bed});

  String get _flow => bed.flow.toStringAsFixed(1).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final s = styleOf(bed.level);
    final ok = bed.level == Level.ok;
    final diffOk = bed.diff <= 10;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: detailBar(context, bed.name, action: LevelChip(bed.level)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text('Monitoring infus', style: ts(20, FontWeight.w700)),
          const SizedBox(height: 2),
          Text('Bangsal Melati · ${bed.name}', style: ts(12.5, FontWeight.w500, C.muted)),
          const SizedBox(height: 14),
          Panel(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              DripIllustration(fill: bed.fill, width: 72),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Perkiraan habis dalam', style: ts(12, FontWeight.w500, C.muted)),
                  const SizedBox(height: 2),
                  Text(bed.eta, style: ts(28, FontWeight.w800, C.ink, 1.15, -0.5)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: C.blueTint, borderRadius: BorderRadius.circular(99)),
                    child: Text('Prediksi model ML', style: ts(11, FontWeight.w700, C.blueText)),
                  ),
                  const SizedBox(height: 18),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text('Terinfus', style: ts(12.5, FontWeight.w500, C.muted)),
                    Text('${bed.infused} / 500 mL', style: ts(12.5, FontWeight.w700)),
                  ]),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: bed.progress,
                      minHeight: 8,
                      backgroundColor: C.track,
                      color: C.blue,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('Sisa cairan ${bed.remaining} mL', style: ts(12, FontWeight.w500, C.muted)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: s.tint, borderRadius: BorderRadius.circular(12)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(s.icon, size: 18, color: s.text),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(ok ? 'Kedua sensor sinkron' : bed.title, style: ts(13.5, FontWeight.w700, s.text)),
                  if (!ok) ...[
                    const SizedBox(height: 2),
                    Text(bed.detail, style: ts(12.5, FontWeight.w500, s.text, 1.35)),
                  ],
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 18),
          Text('Ringkasan sensor', style: ts(15, FontWeight.w700)),
          const SizedBox(height: 10),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: Column(children: [
              _InfoRow(Icons.water_drop_outlined, C.blueTint, C.blue, 'Laju tetes', '${bed.tpm} tetes/mnt'),
              const Divider(height: 1, color: C.line),
              _InfoRow(Icons.waves, C.aquaTint, C.aqua, 'Aliran', '$_flow mL/mnt'),
              const Divider(height: 1, color: C.line),
              _InfoRow(Icons.speed, C.blueTint, C.blue, 'Faktor tetes', '20 tetes/mL'),
              const Divider(height: 1, color: C.line),
              _InfoRow(Icons.scale_outlined, C.aquaTint, C.aqua, 'Massa tersisa', '${bed.remaining} g'),
            ]),
          ),
          const SizedBox(height: 18),
          Panel(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('Verifikasi dua sensor', style: ts(14, FontWeight.w700))),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: diffOk ? C.okTint : C.warnTint,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    'Selisih ${bed.diff} mL · ${diffOk ? 'aman' : 'periksa'}',
                    style: ts(11, FontWeight.w700, diffOk ? C.okText : C.warnText),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              _Bar('Sensor tetes (IR)', bed.dripVolume, C.blue),
              const SizedBox(height: 10),
              _Bar('Load cell (berat)', bed.infused, C.aqua),
            ]),
          ),
          const SizedBox(height: 20),
          PillButton(
            'Lihat grafik & verifikasi',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => GrafikScreen(bed: bed)),
            ),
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

  const _InfoRow(this.icon, this.tint, this.color, this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          IconChip(icon, tint, color, size: 30),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: ts(13.5, FontWeight.w500))),
          const SizedBox(width: 8),
          Text(value, style: ts(13.5, FontWeight.w700)),
        ]),
      );
}

class _Bar extends StatelessWidget {
  final String label;
  final int value;
  final Color color;

  const _Bar(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: ts(12.5, FontWeight.w500, C.muted)),
          Text('$value mL', style: ts(12.5, FontWeight.w700)),
        ]),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: value / 500,
            minHeight: 7,
            backgroundColor: C.track,
            color: color,
          ),
        ),
      ]);
}
