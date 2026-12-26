import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_on_user/core/config.dart';
import 'package:park_on_user/data/models.dart';

import 'helpers.dart';

Map<String, dynamic> locationJson(String name, {String area = 'Kabupaten Malang', String kind = 'tju', double? lat, double? lng}) => {
      'id': name,
      'name': name,
      'kind': kind,
      'area_name': area,
      'tenant_name': 'Dishub $area',
      'lat': lat,
      'lng': lng,
    };

void main() {
  final locations = {
    'items': [
      locationJson('Pasar Kepanjen', kind: 'kantong', lat: -8.1303, lng: 112.5727),
      locationJson('Jalan Panglima Sudirman'),
      locationJson('Alun-Alun Batu', area: 'Kota Batu', lat: -7.8712, lng: 112.5269),
    ],
  };

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  testWidgets('lokasi parkir dari beranda: per daerah, cari, buka Maps', (tester) async {
    final opened = <String>[];
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      opened.add((call.arguments as Map)['url'] as String);
      return true;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    final env = TestEnv()..on('GET /v1/public/locations', (_) => jsonResp(200, locations));
    await env.pumpApp(tester);
    await tap(tester, 'Lokasi parkir');
    expect(find.text('Kabupaten Malang'), findsOneWidget);
    expect(find.text('Kota Batu'), findsOneWidget);
    expect(find.text('Kantong parkir · Dishub Kabupaten Malang'), findsOneWidget);
    expect(find.text('Buka di Maps'), findsNWidgets(2), reason: 'lokasi tanpa koordinat tidak punya tautan peta');

    await tester.enterText(find.byType(TextField), 'batu');
    await tester.pumpAndSettle();
    expect(find.text('Pasar Kepanjen'), findsNothing);
    await tester.enterText(find.byType(TextField), 'surabaya');
    await tester.pumpAndSettle();
    expect(find.text('Lokasi tidak ditemukan. Coba kata lain.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    await tap(tester, 'Pasar Kepanjen');
    expect(opened, ['https://www.google.com/maps/search/?api=1&query=-8.1303%2C112.5727']);
    await tap(tester, 'Jalan Panglima Sudirman');
    expect(opened, hasLength(1));
  });

  testWidgets('lokasi parkir setelah masuk: gagal tanpa sinyal, lalu coba lagi', (tester) async {
    final env = TestEnv()..on('GET /v1/public/locations', (_) => jsonResp(200, locations));
    await env.login();
    await env.pumpApp(tester);
    env.offline = true;
    await tap(tester, 'Lokasi parkir');
    expect(find.text('Pasar Kepanjen'), findsNothing);
    env.offline = false;
    await tap(tester, 'Coba lagi');
    expect(find.text('Pasar Kepanjen'), findsOneWidget);
  });

  testWidgets('lokasi dan bantuan dengan huruf besar 2x di layar kecil tidak meluber', (tester) async {
    final env = TestEnv()..on('GET /v1/public/locations', (_) => jsonResp(200, locations));
    await env.pumpApp(tester);
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tap(tester, 'Lokasi parkir');
    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tap(tester, 'Bantuan dan CS');
    expect(tester.takeException(), isNull);
  });

  testWidgets('beranda setelah masuk dengan huruf besar 2x tidak meluber', (tester) async {
    final env = TestEnv();
    await env.login();
    await env.pumpApp(tester);
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('nomor CS: kosong berarti nomor contoh', () {
    AppConfig config(String raw) =>
        AppConfig(apiBaseUrl: Uri.parse('http://test.local'), csWhatsapp: AppConfig.parseCsWhatsapp(raw));
    expect(config('').isDummyCs, isTrue);
    final real = config('+62 811-0000-0000');
    expect(real.isDummyCs, isFalse);
    expect(real.whatsappLink('Halo').toString(), 'https://wa.me/6281100000000?text=Halo');
  });

  test('koordinat tidak lengkap tidak membuat tautan peta', () {
    expect(ParkingLocation.fromJson(locationJson('A', lat: -8)).mapsLink, isNull);
  });
}
