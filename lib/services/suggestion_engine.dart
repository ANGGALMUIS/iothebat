enum SuggestionLevel { ok, info, warning, danger }

class Suggestion {
  final SuggestionLevel level;
  final String title;
  final List<String> messages;

  const Suggestion(this.level, this.title, this.messages);
}

/// Saran berbasis aturan (rule-based) dari suhu dan kelembapan terbaru.
class SuggestionEngine {
  static Suggestion evaluate(double? temp, double? hum) {
    if (temp == null && hum == null) {
      return const Suggestion(
        SuggestionLevel.info,
        'Menunggu data',
        ['Belum ada data sensor dari ESP32.'],
      );
    }

    var level = SuggestionLevel.ok;
    final msgs = <String>[];

    void add(SuggestionLevel l, String m) {
      msgs.add(m);
      if (l.index > level.index) level = l;
    }

    if (temp != null) {
      final t = temp.toStringAsFixed(1);
      if (temp >= 35) {
        add(SuggestionLevel.danger,
            'Suhu $t°C sangat panas. Nyalakan kipas/AC, hindari aktivitas berat, dan cukupi minum.');
      } else if (temp > 30) {
        add(SuggestionLevel.warning,
            'Suhu $t°C cukup panas. Nyalakan kipas atau buka ventilasi.');
      } else if (temp < 16) {
        add(SuggestionLevel.warning,
            'Suhu $t°C sangat dingin. Gunakan penghangat atau pakaian hangat.');
      } else if (temp < 20) {
        add(SuggestionLevel.info, 'Suhu $t°C agak dingin.');
      } else {
        add(SuggestionLevel.ok, 'Suhu $t°C berada di rentang nyaman.');
      }
    }

    if (hum != null) {
      final h = hum.toStringAsFixed(1);
      if (hum > 80) {
        add(SuggestionLevel.warning,
            'Kelembapan $h% sangat tinggi. Nyalakan dehumidifier dan periksa sirkulasi udara.');
      } else if (hum > 70) {
        add(SuggestionLevel.info,
            'Kelembapan $h% cukup tinggi. Pastikan ventilasi baik.');
      } else if (hum < 30) {
        add(SuggestionLevel.warning,
            'Kelembapan $h% sangat kering. Gunakan humidifier.');
      } else if (hum < 40) {
        add(SuggestionLevel.info, 'Kelembapan $h% agak kering.');
      } else {
        add(SuggestionLevel.ok, 'Kelembapan $h% berada di rentang ideal.');
      }
    }

    if (temp != null && hum != null && temp > 30 && hum > 70) {
      add(SuggestionLevel.warning,
          'Panas dan lembap sekaligus: tidak nyaman dan rawan jamur. Tingkatkan sirkulasi udara.');
    }

    final title = switch (level) {
      SuggestionLevel.ok => 'Kondisi optimal',
      SuggestionLevel.info => 'Informasi',
      SuggestionLevel.warning => 'Perhatian diperlukan',
      SuggestionLevel.danger => 'Peringatan',
    };
    return Suggestion(level, title, msgs);
  }
}
