import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConfig {
  static String get appName =>
      dotenv.env['APP_NAME'] ?? 'DripOMeter';

  static String get environment =>
      dotenv.env['APP_ENV'] ?? 'development';

  static String get firebaseDatabaseUrl {
    final url = dotenv.env['FIREBASE_DATABASE_URL'];

    if (url == null || url.isEmpty) {
      throw Exception('FIREBASE_DATABASE_URL belum dikonfigurasi di .env');
    }

    return url;
  }
}
