enum Level { alarm, warn, ok, info }

class Bed {
  final int no;
  final Level level;
  final String title;
  final String detail;
  final String eta;
  final double fill;
  final int tpm;
  final int diff;

  const Bed(this.no, this.level, this.title, this.detail, this.eta, this.fill, this.tpm, this.diff);

  String get name => 'Bed ${no.toString().padLeft(2, '0')}';
  int get remaining => (fill * 500).round();
  int get infused => 500 - remaining;
  double get progress => infused / 500;
  double get flow => tpm / 20;
  int get dripVolume => infused - diff;
}

const beds = [
  Bed(4, Level.alarm, 'Aliran berhenti', 'Tidak ada tetes selama 60 detik', '—', 0.24, 0, 0),
  Bed(7, Level.warn, 'Sensor tidak cocok', 'Selisih 18 mL bertahan 2 menit, melewati ambang batas', '3 j 15 mnt', 0.58, 30, 18),
  Bed(2, Level.warn, 'Infus hampir habis', 'Prediksi habis sekitar 10 menit lagi', '10 mnt', 0.03, 30, 1),
  Bed(1, Level.ok, 'Normal', 'Kedua sensor sinkron', '1 j 40 mnt', 0.30, 30, 2),
  Bed(3, Level.ok, 'Normal', 'Kedua sensor sinkron', '2 j 05 mnt', 0.35, 28, 1),
  Bed(5, Level.ok, 'Normal', 'Kedua sensor sinkron', '4 j 50 mnt', 0.87, 30, 2),
  Bed(6, Level.ok, 'Normal', 'Kedua sensor sinkron', '3 j 20 mnt', 0.60, 30, 1),
  Bed(8, Level.ok, 'Normal', 'Kedua sensor sinkron', '2 j 40 mnt', 0.48, 30, 2),
];

class Event {
  final Level level;
  final String title;
  final String detail;
  final String time;
  final bool telegram;

  const Event(this.level, this.title, this.detail, this.time, this.telegram);
}

const events = [
  Event(Level.warn, 'Bed 07 · Sensor tidak cocok', 'Selisih 18 mL antara sensor tetes dan load cell', '10:42', true),
  Event(Level.warn, 'Bed 02 · Infus hampir habis', 'Prediksi habis sekitar 10 menit lagi', '10:06', true),
  Event(Level.alarm, 'Bed 04 · Aliran berhenti', 'Tidak ada tetes selama 60 detik', '10:14', true),
  Event(Level.info, 'Bed 05 · Sesi infus dimulai', 'Target 500 mL, faktor tetes 20 tetes/mL', '09:40', false),
];

const dripSeries = [0.0, 51.0, 100.0, 140.0, 192.0];
const weightSeries = [0.0, 52.0, 105.0, 158.0, 210.0];
