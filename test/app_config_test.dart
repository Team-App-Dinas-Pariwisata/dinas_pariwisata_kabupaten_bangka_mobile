import 'package:flutter_test/flutter_test.dart';
import 'package:si_parik_bangka_mobile/core/app_config.dart';

void main() {
  test('app identity is available', () {
    expect(AppConfig.appName, 'SI PARIK BANGKA');
    expect(AppConfig.regionName, 'Kabupaten Bangka');
  });
}
