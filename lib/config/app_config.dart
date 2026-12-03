import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConfig {
  static String get appName => dotenv.env['APP_NAME'] ?? 'DripOMeter';

  static String get environment => dotenv.env['APP_ENV'] ?? 'development';

  static String get firebaseDatabaseUrl {
    final url = dotenv.env['FIREBASE_DATABASE_URL'];

    if (url == null || url.isEmpty) {
      throw Exception('FIREBASE_DATABASE_URL belum dikonfigurasi di .env');
    }

    return url;
  }

  static const firebaseDatabaseEmulatorHost = String.fromEnvironment(
    'FIREBASE_DATABASE_EMULATOR_HOST',
  );
  static const firebaseDatabaseEmulatorPort = int.fromEnvironment(
    'FIREBASE_DATABASE_EMULATOR_PORT',
    defaultValue: 9200,
  );

  static bool get useFirebaseDatabaseEmulator =>
      kDebugMode && firebaseDatabaseEmulatorHost.isNotEmpty;
}
