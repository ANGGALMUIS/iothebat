import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../models/infusion_history.dart';
import 'eta_background_service.dart';
import 'eta_lokal.dart';
import 'firebase_demo_seed_service.dart';

class FirebaseRealtimeDemoState {
  const FirebaseRealtimeDemoState({
    this.running = false,
    this.status,
    this.remainingMl = 100,
    this.dropsPerMinute = 80,
    this.etaMinutes,
    this.elapsedSeconds = 0,
    this.error,
  });

  final bool running;
  final FirebaseDemoStatus? status;
  final double remainingMl;
  final double dropsPerMinute;
  final double? etaMinutes;
  final int elapsedSeconds;
  final String? error;

  FirebaseRealtimeDemoState copyWith({
    bool? running,
    FirebaseDemoStatus? status,
    double? remainingMl,
    double? dropsPerMinute,
    double? etaMinutes,
    int? elapsedSeconds,
    String? error,
  }) {
    return FirebaseRealtimeDemoState(
      running: running ?? this.running,
      status: status ?? this.status,
      remainingMl: remainingMl ?? this.remainingMl,
      dropsPerMinute: dropsPerMinute ?? this.dropsPerMinute,
      etaMinutes: etaMinutes ?? this.etaMinutes,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      error: error,
    );
  }
}

class FirebaseRealtimeDemoService {
  FirebaseRealtimeDemoService._();

  static final instance = FirebaseRealtimeDemoService._();

  static const _interval = Duration(seconds: 2);
  static const _intervalSeconds = 2.0;
  static const _factor = 20.0;
  static const _startingVolumeMl = 100.0;
  static const _startingDropsPerMinute = 80.0;
  static const _tareMassG = 100.0;
  static const _historyLimit = 200;

  final EtaLokalService _etaService = EtaLokalService();
  final ValueNotifier<FirebaseRealtimeDemoState> state =
      ValueNotifier(const FirebaseRealtimeDemoState());

  Timer? _timer;
  Completer<void>? _tickCompleter;
  DateTime? _startedAt;
  bool _writing = false;
  double _totalDrops = 0;
  int _tickCount = 0;
  FirebaseDemoStatus _lastStatus = FirebaseDemoStatus.normal;
  List<InfusionHistory> _history = [];
  List<String> _historyKeys = [];
  Future<void> Function(FirebaseDemoStatus)? _onStatusTransition;

  FirebaseDatabase get _database => FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: AppConfig.firebaseDatabaseUrl,
      );

  Future<void> start({
    Future<void> Function(FirebaseDemoStatus)? onStatusTransition,
  }) async {
    if (!AppConfig.useFirebaseDatabaseEmulator) {
      throw StateError(
        'Simulator real-time hanya boleh berjalan di Firebase Emulator.',
      );
    }
    if (state.value.running) return;
    if (_writing) {
      throw StateError('Tunggu penulisan data sebelumnya selesai.');
    }

    _timer?.cancel();
    _startedAt = DateTime.now();
    _totalDrops = 0;
    _tickCount = 0;
    _lastStatus = FirebaseDemoStatus.normal;
    _history = [];
    _historyKeys = [];
    _onStatusTransition = onStatusTransition;

    try {
      await _writeInitialReading();
      state.value = FirebaseRealtimeDemoState(
        running: true,
        status: FirebaseDemoStatus.normal,
        remainingMl: _startingVolumeMl,
        dropsPerMinute: _startingDropsPerMinute,
      );
      _timer = Timer.periodic(_interval, (_) => unawaited(_tick()));
    } catch (e) {
      state.value = FirebaseRealtimeDemoState(error: e.toString());
      rethrow;
    }
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    await _tickCompleter?.future;
    final previous = state.value;
    state.value = FirebaseRealtimeDemoState(
      running: false,
      status: previous.status,
      remainingMl: previous.remainingMl,
      dropsPerMinute: previous.dropsPerMinute,
      etaMinutes: previous.etaMinutes,
      elapsedSeconds: previous.elapsedSeconds,
      error: previous.error,
    );
  }

  Future<void> _writeInitialReading() async {
    final timestamp = _startedAt!.millisecondsSinceEpoch;
    final key = 'realtime_$timestamp';
    final initialReading = InfusionHistory(
      timestampMs: timestamp,
      irVolumeMl: 0,
      weightVolumeMl: _startingVolumeMl,
      massaG: _tareMassG + _startingVolumeMl,
      dropCount: 0,
    );
    _history = [initialReading];
    _historyKeys = [key];

    await _database.ref().update({
      'infusion/history': {
        key: _historyMap(initialReading),
      },
      'infusion/monitoring': _monitoringMap(
        status: FirebaseDemoStatus.normal,
        timestamp: timestamp,
        dropCount: 0,
        dropsPerMinute: _startingDropsPerMinute,
        remainingMl: _startingVolumeMl,
      ),
    }).timeout(const Duration(seconds: 10));
  }

  Future<void> _tick() async {
    if (_writing || _timer == null) return;
    _writing = true;
    final tickCompleter = Completer<void>();
    _tickCompleter = tickCompleter;

    try {
      _tickCount++;
      final elapsedFraction = (_totalDrops / _factor) / _startingVolumeMl;
      final variation = math.sin(_tickCount * 0.37) * 0.025 +
          math.sin(_tickCount * 0.13) * 0.015;
      final dropsPerMinute = math
          .max(
            1.0,
            _startingDropsPerMinute *
                (1 - 0.25 * elapsedFraction) *
                (1 + variation),
          )
          .toDouble();
      _totalDrops += dropsPerMinute * _intervalSeconds / 60;

      final dropCount = _totalDrops.floor();
      final infusedMl = _totalDrops / _factor;
      final remainingMl =
          math.max(0.0, _startingVolumeMl - infusedMl).toDouble();
      final weightNoise = math.sin(_tickCount * 0.79) * 0.15;
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final historyKey = 'realtime_${timestamp}_$_tickCount';
      final reading = InfusionHistory(
        timestampMs: timestamp,
        irVolumeMl: infusedMl,
        weightVolumeMl: math.max(0.0, remainingMl + weightNoise).toDouble(),
        massaG: _tareMassG + remainingMl + weightNoise,
        dropCount: dropCount,
      );

      _history.add(reading);
      _historyKeys.add(historyKey);
      final removedKey =
          _historyKeys.length > _historyLimit ? _historyKeys.removeAt(0) : null;
      if (removedKey != null) _history.removeAt(0);

      final massG = _tareMassG + remainingMl + weightNoise;
      final prediction = await _etaService.prediksi(
        history: List<InfusionHistory>.unmodifiable(_history),
        faktorTetes: _factor,
        tsMulai: (timestamp - dropCount / dropsPerMinute * 60000.0) / 1000.0,
        dropCount: dropCount,
        massaG: massG,
        lajuTetesPerMenit: dropsPerMinute,
      );
      final physicalEta =
          remainingMl / math.max(dropsPerMinute / _factor, 0.01);
      final etaForStatus = prediction.etaMenit == null
          ? physicalEta
          : math.min(prediction.etaMenit!, physicalEta).toDouble();
      final newStatus = _nextStatus(remainingMl, etaForStatus);
      final statusChanged = newStatus != _lastStatus;
      final updates = <String, Object?>{
        'infusion/history/$historyKey': _historyMap(reading),
        'infusion/monitoring': _monitoringMap(
          status: newStatus,
          timestamp: timestamp,
          dropCount: dropCount,
          dropsPerMinute: dropsPerMinute,
          remainingMl: remainingMl,
          massG: massG,
        ),
      };

      if (removedKey != null) {
        updates['infusion/history/$removedKey'] = null;
      }

      if (statusChanged &&
          (newStatus == FirebaseDemoStatus.warning ||
              newStatus == FirebaseDemoStatus.alarm)) {
        final eventId = _database.ref('infusion/events').push().key;
        if (eventId == null) {
          throw StateError('Tidak dapat membuat ID event simulator.');
        }
        updates['infusion/events/$eventId'] = {
          'type': newStatus.databaseValue,
          'title': '${newStatus.label} (simulator real-time)',
          'detail': newStatus == FirebaseDemoStatus.warning
              ? 'ETA model ${prediction.etaMenit?.toStringAsFixed(1) ?? 'belum tersedia'} menit; sisa sekitar ${remainingMl.toStringAsFixed(1)} mL.'
              : 'Kantong simulasi hampir kosong; sisa sekitar ${remainingMl.toStringAsFixed(1)} mL.',
          'timestamp_ms': timestamp,
          'fcm_sent': false,
          'handled': false,
          'source': 'app_realtime_emulator',
        };
      }

      await _database.ref().update(updates).timeout(
            const Duration(seconds: 10),
          );
      if (_timer == null) return;
      _lastStatus = newStatus;

      final now = DateTime.now();
      final elapsedSeconds = now.difference(_startedAt!).inSeconds;
      state.value = FirebaseRealtimeDemoState(
        running: newStatus != FirebaseDemoStatus.alarm,
        status: newStatus,
        remainingMl: remainingMl,
        dropsPerMinute: dropsPerMinute,
        etaMinutes: prediction.etaMenit,
        elapsedSeconds: elapsedSeconds,
      );

      if (statusChanged &&
          (newStatus == FirebaseDemoStatus.warning ||
              newStatus == FirebaseDemoStatus.alarm)) {
        await _onStatusTransition?.call(newStatus);
      }

      if (newStatus == FirebaseDemoStatus.alarm) {
        _timer?.cancel();
        _timer = null;
      }
    } catch (e) {
      _timer?.cancel();
      _timer = null;
      state.value = state.value.copyWith(
        running: false,
        error: e.toString(),
      );
    } finally {
      _writing = false;
      if (!tickCompleter.isCompleted) tickCompleter.complete();
      _tickCompleter = null;
    }
  }

  FirebaseDemoStatus _nextStatus(double remainingMl, double etaMinutes) {
    if (remainingMl <= 1) return FirebaseDemoStatus.alarm;

    final leadTime = EtaBackgroundService.instance.leadTimeMenit.value;
    if (etaMinutes <= leadTime ||
        (_lastStatus == FirebaseDemoStatus.warning &&
            etaMinutes <= leadTime + 2)) {
      return FirebaseDemoStatus.warning;
    }
    return FirebaseDemoStatus.normal;
  }

  Map<String, Object?> _historyMap(InfusionHistory reading) => {
        'timestamp_ms': reading.timestampMs,
        'ir_volume_ml': reading.irVolumeMl,
        'weight_volume_ml': reading.weightVolumeMl,
        'weight': reading.massaG ?? (_tareMassG + reading.weightVolumeMl),
        'drop_count':
            reading.dropCount ?? (reading.irVolumeMl * _factor).round(),
        'drop_factor': _factor,
      };

  Map<String, Object?> _monitoringMap({
    required FirebaseDemoStatus status,
    required int timestamp,
    required int dropCount,
    required double dropsPerMinute,
    required double remainingMl,
    double? massG,
  }) =>
      {
        'weight': massG ?? _tareMassG + remainingMl,
        'drop_count': dropCount,
        'drops_per_minute': dropsPerMinute,
        'flow_rate': dropsPerMinute / _factor,
        'drop_factor': _factor,
        'status': status.databaseValue,
        'device': 'dripometer_realtime_emulator',
        'updated_at_ms': timestamp,
      };
}
