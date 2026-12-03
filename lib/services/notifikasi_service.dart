import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Notifikasi push Firebase Cloud Messaging (FCM) + tampilan lokal.
///
/// Pembagian tugas:
/// - **Pengirim** (backend/pemantau) menghitung ETA lalu mengirim pesan FCM
///   ke topik [topikFcm] saat sisa waktu melewati ambang.
/// - **Aplikasi** berlangganan topik tersebut. Saat aplikasi di latar
///   belakang/tertutup, Android/iOS menampilkan notifikasi dari payload FCM.
///   Saat aplikasi di depan, [FirebaseMessaging.onMessage] menangkap pesan dan
///   [FlutterLocalNotificationsPlugin] menampilkannya.
///
/// Tidak ada pengiriman FCM dari perangkat, karena kunci server tidak boleh
/// ditanam di aplikasi.
class NotifikasiService {
  NotifikasiService._();

  static final NotifikasiService instance = NotifikasiService._();

  /// Topik FCM yang dipakai pemantau (`eta_infus/notifikasi_fcm.py`).
  static const topikFcm = 'eta_infus_alerts';

  static const _channelId = 'eta_infus';
  static const _channelName = 'Estimasi Infus';
  static const _channelDescription =
      'Peringatan saat infus diperkirakan hampir habis';
  static const _idEta = 1001;
  static const _idTes = 1000;
  static const _idUjiStatus = 1002;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// Token FCM perangkat, ditampilkan di halaman uji untuk keperluan tes.
  final ValueNotifier<String?> fcmToken = ValueNotifier<String?>(null);

  Future<void>? _inisialisasi;
  bool? _izinDiberikan;

  bool get _didukung =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> init() {
    return _inisialisasi ??= _lakukanInisialisasi();
  }

  Future<void> _lakukanInisialisasi() async {
    if (!_didukung) return;

    try {
      await _initNotifikasiLokal();
    } catch (e) {
      debugPrint('Inisialisasi notifikasi lokal gagal: $e');
    }
    try {
      await _initFcm();
    } catch (e) {
      debugPrint('Inisialisasi FCM gagal: $e');
    }
  }

  Future<void> _initNotifikasiLokal() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(android: android, iOS: darwin);

    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (_) {},
    );

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDescription,
        importance: Importance.max,
        playSound: true,
      ),
    );
  }

  Future<void> _initFcm() async {
    final messaging = FirebaseMessaging.instance;

    // Di depan, tampilkan lewat flutter_local_notifications agar tampilannya
    // sama dengan notifikasi dari sistem saat aplikasi di belakang.
    await messaging.setForegroundNotificationPresentationOptions(
      alert: false,
      badge: true,
      sound: false,
    );

    FirebaseMessaging.onMessage.listen(_tampilkanPesanFcm);
    FirebaseMessaging.onMessageOpenedApp.listen((pesan) {
      debugPrint('Notifikasi dibuka: ${pesan.data}');
    });

    try {
      await messaging.register();
    } catch (e) {
      debugPrint('Registrasi FCM gagal: $e');
    }

    // ignore: deprecated_member_use
    messaging.onTokenRefresh.listen((token) {
      fcmToken.value = token;
      debugPrint('Token FCM diperbarui.');
    });

    await _perbaruiToken();

    try {
      await messaging.subscribeToTopic(topikFcm);
      debugPrint('Berlangganan topik FCM: $topikFcm');
    } catch (e) {
      debugPrint('Gagal berlangganan topik FCM: $e');
    }
  }

  Future<void> _perbaruiToken() async {
    try {
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      fcmToken.value = token;
      if (token != null) {
        debugPrint('Token FCM: $token');
      }
    } catch (e) {
      // Di iOS simulator/APNs belum siap, token bisa belum tersedia.
      debugPrint('Token FCM belum tersedia: $e');
    }
  }

  /// Meminta izin notifikasi Android 13+ dan iOS.
  ///
  /// Hasil disimpan agar dialog tidak muncul berulang kali. Bila pengguna
  /// menolak, izin harus diaktifkan manual lewat pengaturan sistem.
  Future<bool> mintaIzin() async {
    await init();
    if (!_didukung) return false;
    if (_izinDiberikan != null) return _izinDiberikan!;

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();

    bool? hasilAndroid;
    bool? hasilIos;
    bool hasilFcm = false;
    try {
      hasilAndroid = await android?.requestNotificationsPermission();
      hasilIos = await ios?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      final pengaturan = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      hasilFcm =
          pengaturan.authorizationStatus == AuthorizationStatus.authorized ||
              pengaturan.authorizationStatus == AuthorizationStatus.provisional;
    } catch (e) {
      debugPrint('Permintaan izin notifikasi gagal: $e');
    }

    _izinDiberikan = hasilAndroid ?? hasilIos ?? hasilFcm;
    return _izinDiberikan!;
  }

  Future<bool> aktif() async {
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.areNotificationsEnabled() ?? false;
    }
    if (!_didukung) return false;
    return _izinDiberikan ?? true;
  }

  void _tampilkanPesanFcm(RemoteMessage pesan) {
    final judul = pesan.notification?.title ??
        pesan.data['judul'] ??
        'Infus hampir habis';
    final isi = pesan.notification?.body ??
        pesan.data['isi'] ??
        'Perkiraan sisa waktu infus sudah melewati ambang.';
    unawaited(_tampilkan(judul, isi, id: _idEta));
  }

  Future<void> tampilkanEtaRendah(double menit) async {
    final bulat = menit.round();
    await _tampilkan(
      'Infus hampir habis',
      'Perkiraan sisa waktu $bulat menit. Siapkan penggantian kantong.',
      id: _idEta,
    );
  }

  Future<void> tampilkanTes() async {
    await _tampilkan(
      'Notifikasi lokal aktif',
      'Peringatan FCM dari Firebase akan tampil seperti ini.',
      id: _idTes,
    );
  }

  Future<void> tampilkanPeringatanUji({required bool alarm}) async {
    await _tampilkan(
      alarm ? 'Alarm infus (uji)' : 'Peringatan infus (uji)',
      alarm
          ? 'Contoh alarm tersimpan di riwayat Firebase Emulator.'
          : 'Contoh peringatan tersimpan di riwayat Firebase Emulator.',
      id: _idUjiStatus,
    );
  }

  Future<void> _tampilkan(String judul, String isi, {required int id}) async {
    await init();
    if (!_didukung) return;

    await _plugin.show(
      id: id,
      title: judul,
      body: isi,
      notificationDetails: _detail,
      payload: 'eta_infus',
    );
  }

  static const NotificationDetails _detail = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.alarm,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );
}
