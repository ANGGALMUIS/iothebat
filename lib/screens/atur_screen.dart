import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets/common.dart';

class AturScreen extends StatefulWidget {
  const AturScreen({super.key});

  @override
  State<AturScreen> createState() => _AturScreenState();
}

class _AturScreenState extends State<AturScreen> {
  bool _telegram = true;
  bool _buzzer = true;

  @override
  Widget build(BuildContext context) => Column(children: [
        const PageTitle('Pengaturan', subtitle: 'Bed 01 · Bangsal Melati'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: C.blueTint,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: C.blue),
                ),
                child: Row(children: [
                  const IconChip(Icons.memory, Colors.white, C.blue, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Perangkat', style: ts(11.5, FontWeight.w500, C.muted)),
                      Text('ESP32 Bed 01', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, FontWeight.w700)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Container(width: 8, height: 8, decoration: const BoxDecoration(color: C.ok, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text('Terhubung', style: ts(12, FontWeight.w700, C.okText)),
                ]),
              ),
              const _Section('Sesi infus', [
                _Row(Icons.water_drop_outlined, C.blueTint, C.blue, 'Faktor tetes', '20 tetes/mL'),
                _Row(Icons.science_outlined, C.aquaTint, C.aqua, 'Volume target', '500 mL'),
                _Row(Icons.monitor_heart_outlined, C.blueTint, C.blue, 'Laju yang diatur', '30 tetes/mnt'),
              ]),
              const _Section('Ambang alarm', [
                _Row(Icons.timer_outlined, C.alarmTint, C.alarmText, 'Waktu aliran berhenti', '60 detik'),
                _Row(Icons.scale_outlined, C.warnTint, C.warnText, 'Selisih dua sensor', '10 mL atau 5%'),
                _Row(Icons.notifications_none, C.warnTint, C.warnText, 'Beri tahu sebelum habis', '10 menit'),
              ]),
              _Section('Notifikasi', [
                _Switch(Icons.send_outlined, C.blueTint, C.blue, 'Telegram', _telegram, (v) => setState(() => _telegram = v)),
                _Switch(Icons.volume_up_outlined, C.aquaTint, C.aqua, 'Buzzer perangkat', _buzzer, (v) => setState(() => _buzzer = v)),
              ]),
            ],
          ),
        ),
      ]);
}

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> rows;

  const _Section(this.title, this.rows);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Text(title, style: ts(15, FontWeight.w700)),
          ),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C.line),
            ),
            child: Column(children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: C.line),
                rows[i],
              ],
            ]),
          ),
        ]),
      );
}

class _Row extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final Color color;
  final String label;
  final String value;

  const _Row(this.icon, this.tint, this.color, this.label, this.value);

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () {},
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            IconChip(icon, tint, color, size: 30),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: ts(14, FontWeight.w600))),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: ts(13, FontWeight.w500, C.muted),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 18, color: C.muted),
          ]),
        ),
      );
}

class _Switch extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final Color color;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _Switch(this.icon, this.tint, this.color, this.label, this.value, this.onChanged);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(children: [
          IconChip(icon, tint, color, size: 30),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: ts(14, FontWeight.w600))),
          Switch(
            value: value,
            onChanged: onChanged,
            activeTrackColor: C.blue,
            activeColor: Colors.white,
          ),
        ]),
      );
}
