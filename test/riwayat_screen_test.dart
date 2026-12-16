import 'dart:async';

import 'package:dripometer/models/infusion_event.dart';
import 'package:dripometer/screens/riwayat_screen.dart';
import 'package:dripometer/services/infusion_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('alarm dapat ditandai ditangani dan statusnya diperbarui',
      (tester) async {
    final service = _MemoryInfusionService([
      InfusionEvent.fromMap('alarm-1', {
        'type': 'alarm',
        'title': 'Alarm uji',
        'detail': 'Simulasi alarm',
        'timestamp_ms': DateTime.now().millisecondsSinceEpoch,
      }),
    ]);
    addTearDown(service.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RiwayatScreen(service: service),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sudah ditangani'), findsOneWidget);
    await tester.tap(find.text('Sudah ditangani'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Sudah ditangani ·'), findsOneWidget);
    expect(service.lastHandledId, 'alarm-1');
  });

  test('menampilkan status notifikasi Firebase dari flag event', () {
    final event = InfusionEvent.fromMap('alarm-2', {
      'type': 'alarm',
      'title': 'Alarm uji',
      'detail': 'Simulasi alarm',
      'timestamp_ms': DateTime.now().millisecondsSinceEpoch,
      'fcm_sent': true,
    });

    expect(event.notifikasiTerkirim, isTrue);
  });

  test('tidak menganggap event tanpa flag FCM sebagai terkirim', () {
    final event = InfusionEvent.fromMap('alarm-3', {
      'type': 'alarm',
      'title': 'Alarm uji',
      'detail': 'Simulasi alarm',
      'timestamp_ms': DateTime.now().millisecondsSinceEpoch,
    });

    expect(event.notifikasiTerkirim, isFalse);
  });
}

class _MemoryInfusionService extends InfusionService {
  _MemoryInfusionService(this._events);

  List<InfusionEvent> _events;
  final StreamController<List<InfusionEvent>> _controller =
      StreamController<List<InfusionEvent>>.broadcast();
  String? lastHandledId;

  @override
  Stream<List<InfusionEvent>> eventsStream({int limit = 100}) async* {
    yield _events;
    yield* _controller.stream;
  }

  @override
  Future<void> tandaiEventDitangani(String id) async {
    lastHandledId = id;
    final handledAtMs = DateTime.now().millisecondsSinceEpoch;
    _events = _events
        .map(
          (event) => event.id == id
              ? InfusionEvent(
                  id: event.id,
                  type: event.type,
                  title: event.title,
                  detail: event.detail,
                  timestampMs: event.timestampMs,
                  notifikasiTerkirim: event.notifikasiTerkirim,
                  handled: true,
                  handledAtMs: handledAtMs,
                  handledBy: event.handledBy,
                )
              : event,
        )
        .toList();
    _controller.add(_events);
  }

  Future<void> dispose() => _controller.close();
}
