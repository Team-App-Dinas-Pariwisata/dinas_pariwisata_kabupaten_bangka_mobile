import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConfig {
  const AppConfig._();

  static String get apiBaseUrl {
    final value = dotenv.env['API_BASE_URL']?.trim() ?? '';
    return value.isNotEmpty ? value : 'http://10.0.2.2:3000';
  }

  static String get googleServerClientId =>
      dotenv.env['GOOGLE_SERVER_CLIENT_ID']?.trim() ?? '';

  static const String appName = 'SI PARIK BANGKA';
  static const String regionName = 'Kabupaten Bangka';
}
