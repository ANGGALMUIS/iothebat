import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'config/app_config.dart';
import 'firebase_options.dart';
import 'screens/auth_gate.dart';
import 'services/eta_background_service.dart';
import 'services/notifikasi_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  if (AppConfig.useFirebaseDatabaseEmulator) {
    // Keep localhost unchanged for physical Android devices using adb reverse.
    FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: AppConfig.firebaseDatabaseUrl,
    ).useDatabaseEmulator(
      AppConfig.firebaseDatabaseEmulatorHost,
      AppConfig.firebaseDatabaseEmulatorPort,
      automaticHostMapping: false,
    );
  }

  // Siapkan penerima FCM, topik, izin, dan pemantau status Firebase.
  unawaited(
    NotifikasiService.instance.mintaIzin().catchError((_) => false),
  );

  // Prediksi ML berjalan di perangkat dan diperbarui di latar belakang.
  EtaBackgroundService.instance.start();
  NotifikasiService.instance.mulaiPemantauan();

  runApp(const DripApp());
}

class DripApp extends StatelessWidget {
  const DripApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DripOMeter',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),

      builder: (context, child) {
        return MediaQuery.withClampedTextScaling(
          minScaleFactor: 0.9,
          maxScaleFactor: 1.0,
          child: child!,
        );
      },

      // Halaman sementara untuk pengujian Firebase
      home: const AuthGate(),
    );
  }
}
