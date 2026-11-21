import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import '../models/log_entry.dart';
import '../models/sensor_record.dart';
import 'db_service.dart';
import 'payload_parser.dart';

enum ConnStatus { disconnected, connecting, connected }

/// Satu-satunya koneksi MQTT di aplikasi. Login = connect ke broker dengan
/// username/password; kalau broker menolak, user tidak masuk dashboard.
class MqttService extends ChangeNotifier {
  MqttService._();
  static final MqttService instance = MqttService._();

  MqttServerClient? _client;
  StreamSubscription? _sub;
  bool _loggingOut = false;

  ConnStatus status = ConnStatus.disconnected;
  String? error;

  String host = '';
  int port = 1883;
  String username = '';
  String _password = ''; // hanya di memori selama sesi
  String baseTopic = 'polines/data/2015041003';

  double? temperature;
  double? humidity;
  bool ledOn = false;
  DateTime? lastUpdate;
  DateTime? lastSaved;
  int savedCount = 0;

  bool _tempFresh = false;
  bool _humFresh = false;

  final List<LogEntry> log = [];

  String get tempTopic => '$baseTopic/sensor/suhu';
  String get humTopic => '$baseTopic/sensor/humidity';
  String get sensorTopic => '$baseTopic/sensor'; // opsional: JSON gabungan
  String get ledTopic => '$baseTopic/led';

  bool get isConnected => status == ConnStatus.connected;

  // ------------------------------------------------------------------ login

  Future<bool> login({
    required String host,
    required int port,
    required String username,
    required String password,
    required String baseTopic,
  }) async {
    await _teardown();
    _loggingOut = false;
    this.host = host;
    this.port = port;
    this.username = username;
    _password = password;
    this.baseTopic = baseTopic;
    return _connect();
  }

  Future<bool> reconnect() async {
    await _teardown();
    return _connect();
  }

  Future<bool> _connect() async {
    error = null;
    status = ConnStatus.connecting;
    notifyListeners();

    final clientId = 'flutter_${DateTime.now().millisecondsSinceEpoch}';
    final c = MqttServerClient.withPort(host, clientId, port)
      ..keepAlivePeriod = 30
      ..connectTimeoutPeriod = 6000
      ..autoReconnect = false
      ..logging(on: false);
    c.connectionMessage = MqttConnectMessage()
        .withClientIdentifier(clientId)
        .authenticateAs(username, _password)
        .startClean();

    try {
      await c.connect();
    } catch (_) {
      c.disconnect();
    }

    final st = c.connectionStatus;
    if (st?.state != MqttConnectionState.connected) {
      error = _explain(st?.returnCode);
      status = ConnStatus.disconnected;
      notifyListeners();
      return false;
    }

    _client = c;
    c.autoReconnect = true;
    c.onDisconnected = _onDisconnected;
    c.onAutoReconnect = _onAutoReconnect;
    c.onAutoReconnected = _onAutoReconnected;
    _sub = c.updates!.listen(_onUpdates);
    _subscribeAll();

    status = ConnStatus.connected;
    notifyListeners();
    return true;
  }

  String _explain(MqttConnectReturnCode? code) {
    switch (code) {
      case MqttConnectReturnCode.badUsernameOrPassword:
      case MqttConnectReturnCode.notAuthorized:
        return 'Username atau password salah';
      case MqttConnectReturnCode.identifierRejected:
        return 'Client ID ditolak broker';
      case MqttConnectReturnCode.brokerUnavailable:
        return 'Broker tidak tersedia';
      default:
        return 'Tidak bisa terhubung ke broker. Cek IP, port, dan jaringan.';
    }
  }

  void _subscribeAll() {
    final c = _client;
    if (c == null) return;
    c.subscribe(tempTopic, MqttQos.atMostOnce);
    c.subscribe(humTopic, MqttQos.atMostOnce);
    c.subscribe(sensorTopic, MqttQos.atMostOnce);
    c.subscribe(ledTopic, MqttQos.atLeastOnce);
  }

  // -------------------------------------------------------------- callbacks

  void _onDisconnected() {
    if (_loggingOut) return;
    status = ConnStatus.disconnected;
    notifyListeners();
  }

  void _onAutoReconnect() {
    status = ConnStatus.connecting;
    notifyListeners();
  }

  void _onAutoReconnected() {
    status = ConnStatus.connected;
    notifyListeners();
  }

  void _onUpdates(List<MqttReceivedMessage<MqttMessage?>>? events) {
    if (events == null) return;
    for (final e in events) {
      final msg = e.payload as MqttPublishMessage;
      final text = MqttPublishPayload.bytesToStringAsString(msg.payload.message);
      _handle('${e.topic}', text);
    }
  }

  // ---------------------------------------------------------------- handler

  void _handle(String topic, String payload) {
    _addLog(LogEntry(
      time: DateTime.now(),
      topic: topic,
      payload: payload,
      outgoing: false,
    ));

    if (topic == tempTopic) {
      final v = parseNumber(payload, ['suhu', 'temperature', 'temp', 'value']);
      if (v != null) {
        temperature = v;
        _tempFresh = true;
        lastUpdate = DateTime.now();
      }
    } else if (topic == humTopic) {
      final v =
          parseNumber(payload, ['humidity', 'kelembapan', 'hum', 'value']);
      if (v != null) {
        humidity = v;
        _humFresh = true;
        lastUpdate = DateTime.now();
      }
    } else if (topic == sensorTopic) {
      final t = parseNumber(payload, ['temperature', 'suhu', 'temp']);
      final h = parseNumber(payload, ['humidity', 'kelembapan', 'hum']);
      if (t != null) {
        temperature = t;
        _tempFresh = true;
      }
      if (h != null) {
        humidity = h;
        _humFresh = true;
      }
      if (t != null || h != null) lastUpdate = DateTime.now();
    } else if (topic == ledTopic) {
      final v = parseLed(payload);
      if (v != null) ledOn = v;
    }

    _maybeSave();
    notifyListeners();
  }

  /// Simpan satu baris riwayat setiap suhu DAN kelembapan sudah sama-sama baru.
  void _maybeSave() {
    final t = temperature;
    final h = humidity;
    if (_tempFresh && _humFresh && t != null && h != null) {
      _tempFresh = false;
      _humFresh = false;
      final r = SensorRecord(timestamp: DateTime.now(), temperature: t, humidity: h);
      DbService.instance.insert(r).then((_) {
        lastSaved = r.timestamp;
        savedCount++;
        notifyListeners();
      }).catchError((Object e) {
        debugPrint('DB error: $e');
      });
    }
  }

  void _addLog(LogEntry e) {
    log.insert(0, e);
    if (log.length > 100) log.removeLast();
  }

  // --------------------------------------------------------------- publish

  /// Kontrol LED: payload JSON {"led":1} / {"led":0}, retained.
  bool publishLed(bool on) {
    final ok = publishRaw(ledTopic, json.encode({'led': on ? 1 : 0}), retain: true);
    if (ok) {
      ledOn = on;
      notifyListeners();
    }
    return ok;
  }

  bool publishRaw(String topic, String payload, {bool retain = false}) {
    final c = _client;
    if (c == null || !isConnected) return false;
    final b = MqttClientPayloadBuilder()..addString(payload);
    c.publishMessage(topic, MqttQos.atLeastOnce, b.payload!, retain: retain);
    _addLog(LogEntry(
      time: DateTime.now(),
      topic: topic,
      payload: payload,
      outgoing: true,
    ));
    notifyListeners();
    return true;
  }

  void clearLog() {
    log.clear();
    notifyListeners();
  }

  // ---------------------------------------------------------------- logout

  Future<void> logout() async {
    _loggingOut = true;
    await _teardown();
    _password = '';
    status = ConnStatus.disconnected;
    temperature = null;
    humidity = null;
    ledOn = false;
    lastUpdate = null;
    lastSaved = null;
    savedCount = 0;
    _tempFresh = false;
    _humFresh = false;
    log.clear();
    notifyListeners();
  }

  Future<void> _teardown() async {
    await _sub?.cancel();
    _sub = null;
    final c = _client;
    _client = null;
    if (c != null) {
      c.autoReconnect = false;
      c.onDisconnected = null;
      c.disconnect();
    }
  }
}
