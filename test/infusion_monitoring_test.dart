import 'package:flutter_test/flutter_test.dart';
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
}
