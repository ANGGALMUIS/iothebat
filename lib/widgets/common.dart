import 'package:flutter/material.dart';
import '../data.dart';
import '../theme.dart';

class LevelStyle {
  final Color solid;
  final Color tint;
  final Color text;
  final Color onSolid;
  final IconData icon;
  final String label;

  const LevelStyle(
      this.solid, this.tint, this.text, this.onSolid, this.icon, this.label);
}

LevelStyle styleOf(Level l) => switch (l) {
      Level.alarm => const LevelStyle(C.alarm, C.alarmTint, C.alarmText,
          Colors.white, Icons.report_outlined, 'Bahaya'),
      Level.warn => const LevelStyle(C.warn, C.warnTint, C.warnText,
          Color(0xFF3A2A00), Icons.warning_amber_rounded, 'Peringatan'),
      Level.ok => const LevelStyle(C.ok, C.okTint, C.okText, Colors.white,
          Icons.check_circle_outline, 'Normal'),
      Level.info => const LevelStyle(C.info, C.infoTint, C.infoText,
          Colors.white, Icons.info_outline, 'Info'),
    };

class PageTitle extends StatelessWidget {
  final String title;
  final String? subtitle;

  const PageTitle(this.title, {super.key, this.subtitle});

  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: ts(20, FontWeight.w700)),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(subtitle!, style: ts(12.5, FontWeight.w500, C.muted)),
            ],
          ]),
        ),
      );
}

PreferredSizeWidget detailBar(BuildContext context, String title,
        {Widget? action}) =>
    AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, size: 22),
        color: C.ink,
        tooltip: 'Kembali',
        onPressed: () => Navigator.pop(context),
      ),
      title: Text(title, style: ts(16, FontWeight.w600)),
      actions: [
        if (action != null)
          Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(child: action)),
      ],
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, color: C.line),
      ),
    );

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final Color border;
  final double radius;
  final VoidCallback? onTap;

  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.color = C.card,
    this.border = C.line,
    this.radius = 14,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return Material(
      color: color,
      borderRadius: r,
      child: InkWell(
        onTap: onTap,
        borderRadius: r,
        child: Ink(
          padding: padding,
          decoration:
              BoxDecoration(borderRadius: r, border: Border.all(color: border)),
          child: child,
        ),
      ),
    );
  }
}

class PillButton extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  final Color color;
  final bool outlined;
  final double height;

  const PillButton(
    this.text, {
    super.key,
    required this.onTap,
    this.color = C.orange,
    this.outlined = false,
    this.height = 48,
  });

  @override
  Widget build(BuildContext context) {
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(height / 2));
    final label = Text(text,
        style: ts(14, FontWeight.w600, outlined ? color : Colors.white));
    return SizedBox(
      width: double.infinity,
      height: height,
      child: outlined
          ? OutlinedButton(
              onPressed: onTap,
              style: OutlinedButton.styleFrom(
                  side: BorderSide(color: color, width: 1.2), shape: shape),
              child: label,
            )
          : FilledButton(
              onPressed: onTap,
              style:
                  FilledButton.styleFrom(backgroundColor: color, shape: shape),
              child: label,
            ),
    );
  }
}

class LevelChip extends StatelessWidget {
  final Level level;

  const LevelChip(this.level, {super.key});

  @override
  Widget build(BuildContext context) {
    final s = styleOf(level);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: s.solid,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(s.icon, size: 12, color: s.onSolid),
        const SizedBox(width: 4),
        Text(s.label, style: ts(11, FontWeight.w700, s.onSolid)),
      ]),
    );
  }
}

class IconChip extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final Color color;
  final double size;

  const IconChip(this.icon, this.tint, this.color, {super.key, this.size = 32});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            color: tint, borderRadius: BorderRadius.circular(size / 3)),
        child: Icon(icon, size: size * 0.52, color: color),
      );
}

class NavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;

  const NavBar({super.key, required this.index, required this.onTap});

  static const _icons = [Icons.bed_outlined, Icons.history, Icons.tune];
  static const _labels = ['Pasien', 'Riwayat', 'Pengaturan'];

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: C.line)),
        ),
        child: SafeArea(
          top: false,
          child: Row(children: [
            for (var i = 0; i < 3; i++)
              Expanded(
                child: InkWell(
                  onTap: () => onTap(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: 56,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: i == index ? C.blueTint : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(_icons[i],
                            size: 20, color: i == index ? C.blue : C.muted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _labels[i],
                        style: ts(
                            11,
                            i == index ? FontWeight.w700 : FontWeight.w500,
                            i == index ? C.blue : C.muted),
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      );
}
