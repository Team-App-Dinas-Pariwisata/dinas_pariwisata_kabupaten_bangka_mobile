import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_parik_bangka_mobile/core/app_config.dart';

void main() {
  setUpAll(() {
    dotenv.testLoad(
      fileInput: 'SI_PARIK_WEB_URL=https://dinas-pariwisata-kabupaten-bangka-w.vercel.app\nGOOGLE_CLIENT_ID=',
    );
  });

  test('app identity is available', () {
    expect(AppConfig.appName, 'SI PARIK BANGKA');
    expect(AppConfig.regionName, 'Kabupaten Bangka');
  });

  test('relative R2 proxy becomes absolute web URL', () {
    expect(
      AppConfig.absoluteWebUrl('/api/uploads/r2?key=appekraf%2Fberita%2F2026%2F08%2Ffoto.jpg'),
      'https://dinas-pariwisata-kabupaten-bangka-w.vercel.app/api/uploads/r2?key=appekraf%2Fberita%2F2026%2F08%2Ffoto.jpg',
    );
  });

  test('r2.dev URL is routed through SI PARIK proxy', () {
    expect(
      AppConfig.absoluteWebUrl('https://pub-123.r2.dev/appekraf/kuliner/2026/08/foto.jpg'),
      'https://dinas-pariwisata-kabupaten-bangka-w.vercel.app/api/uploads/r2?key=appekraf%2Fkuliner%2F2026%2F08%2Ffoto.jpg',
    );
  });

  test('raw managed R2 key is routed through SI PARIK proxy', () {
    expect(
      AppConfig.absoluteWebUrl('appekraf/hotel/2026/08/foto.webp'),
      'https://dinas-pariwisata-kabupaten-bangka-w.vercel.app/api/uploads/r2?key=appekraf%2Fhotel%2F2026%2F08%2Ffoto.webp',
    );
  });

  test('ordinary remote image URL stays unchanged', () {
    const url = 'https://lh3.googleusercontent.com/avatar.jpg';
    expect(AppConfig.absoluteWebUrl(url), url);
  });

  test('R2 image candidates include proxy and direct public fallback', () {
    final urls = AppConfig.imageCandidates(
      '/api/uploads/r2?key=appekraf%2Fberita%2F2026%2F08%2Ffoto.jpg',
    );
    expect(
      urls.first,
      'https://dinas-pariwisata-kabupaten-bangka-w.vercel.app/api/uploads/r2?key=appekraf%2Fberita%2F2026%2F08%2Ffoto.jpg',
    );
    expect(
      urls,
      contains(
        'https://pub-42413f4e4d54427ea9c35210b03f3539.r2.dev/appekraf/berita/2026/08/foto.jpg',
      ),
    );
  });

  test('approved directory image uses public endpoint without login', () {
    expect(
      AppConfig.publicDirectoryImageUrl('komunitas', 4),
      'https://dinas-pariwisata-kabupaten-bangka-w.vercel.app/api/public/direktori/image?type=komunitas&id=4',
    );
    expect(
      AppConfig.isSubmissionR2Reference(
        'https://dinas-pariwisata-kabupaten-bangka-w.vercel.app/api/uploads/r2/submission?key=appekraf%2Fpengajuan%2Fkomunitas%2Fuser-4%2F2026%2F08%2Flogo.png',
      ),
      isTrue,
    );
  });

}
