import 'package:flutter_test/flutter_test.dart';
import 'package:dripometer/data.dart';
import 'package:dripometer/models/infusion_monitoring.dart';

void main() {
  test('parses the reported buzzer status', () {
    final active = InfusionMonitoring.fromMap({
      'buzzer_active': true,
      'status': 'alarm',
      'device': 'esp32',
    });
    final inactive = InfusionMonitoring.fromMap({
      'buzzer_active': false,
      'status': 'alarm',
      'device': 'esp32',
    });

    expect(active.buzzerActive, isTrue);
    expect(inactive.buzzerActive, isFalse);
  });

  test('leaves buzzer status unknown when it is not reported', () {
    final monitoring = InfusionMonitoring.fromMap({
      'status': 'alarm',
      'device': 'esp32',
    });

    expect(monitoring.buzzerActive, isNull);
  });

  test('parses string numbers and alternate sensor keys', () {
    final monitoring = InfusionMonitoring.fromMap({
      'weight_g': '325.5',
      'drop_count': '42',
      'drops_per_minute': '30.5',
      'flow_rate': '1.53',
      'drop_factor': '20',
      'status': 'monitoring',
      'device': 'esp32',
      'timestamp': 1700000000,
    });

    expect(monitoring.weight, closeTo(325.5, 1e-9));
    expect(monitoring.dropCount, 42);
    expect(monitoring.dropsPerMinute, closeTo(30.5, 1e-9));
    expect(monitoring.flowRate, closeTo(1.53, 1e-9));
    expect(monitoring.dropFactor, closeTo(20, 1e-9));
    expect(monitoring.updatedAtMs, 1700000000000);
    expect(monitoring.hasValidTimestamp, isTrue);
  });

  test('memetakan status bahaya/danger dan warning ke level warna', () {
    expect(
      levelMonitoring(status: 'bahaya', online: true, lengkap: true),
      Level.alarm,
    );
    expect(
      levelMonitoring(status: 'danger', online: false, lengkap: false),
      Level.alarm,
    );
    expect(
      levelMonitoring(status: 'alarm', online: false, lengkap: false),
      Level.alarm,
    );
    expect(
      levelMonitoring(status: 'warning', online: true, lengkap: true),
      Level.warn,
    );
    expect(
      levelMonitoring(status: 'normal', online: true, lengkap: true),
      Level.ok,
    );
    expect(
      levelMonitoring(status: 'normal', online: false, lengkap: true),
      Level.info,
    );
    expect(
      levelMonitoring(status: 'monitoring', online: true, lengkap: false),
      Level.info,
    );
  });
}
