import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:park_on_user/app/code_input.dart';
import 'package:park_on_user/app/qris_view.dart';
import 'package:park_on_user/app/ticket_card.dart';
import 'package:park_on_user/app/widgets.dart';
import 'package:park_on_user/data/card_controller.dart';
import 'package:park_on_user/data/models.dart';
import 'package:park_on_user/data/parking_watch.dart';
import 'package:park_on_user/features/tickets/ticket_screen.dart';

import 'helpers.dart';

void main() {
  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  Future<void> openLogin(WidgetTester tester) async {
    await tap(tester, 'Masuk atau daftar');
  }

  Future<void> fillCard(WidgetTester tester) async {
    await tap(tester, 'Kartu tidak terbaca? Ketik nomor kartu');
    await tester.enterText(find.byType(TextField).first, 'n 1234 ab');
    await tester.enterText(find.byType(TextField).last, '9f3a');
    await tester.pumpAndSettle();
  }

  testWidgets('masuk dengan OTP lalu melihat saldo', (tester) async {
    final env = TestEnv();
    await env.pumpApp(tester);
    expect(find.byType(TextField), findsNothing);
    await openLogin(tester);
    await tester.enterText(find.byType(TextField), 'siti@contoh.com');
    await tap(tester, 'Kirim kode');
    expect(find.textContaining('Kodenya 123456'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    expect(find.text('Kendaraan saya'), findsOneWidget);
    expect(find.text('N 1234 AB'), findsOneWidget);
    expect(find.text('Rp50.000'), findsOneWidget);
  });

  testWidgets('tanpa masuk: beli karcis dari beranda, nomor HP tidak diminta', (tester) async {
    final env = TestEnv()
      ..on('GET /v1/public/locations', (_) => jsonResp(200, {
            'items': [
              {'id': 'l1', 'name': 'Pasar Kepanjen', 'area_name': 'Kabupaten Malang', 'tenant_name': 'Kab. Malang'},
            ],
          }))
      ..on('GET /v1/public/tickets/quote', (_) => jsonResp(200, {'outcome': 'accepted', 'price': 2000, 'use_date': 'x'}))
      ..on('POST /v1/public/tickets', (_) => jsonResp(200, ticketJson()));
    await env.pumpApp(tester);
    await tap(tester, 'Beli karcis');
    await tap(tester, 'Pasar Kepanjen');
    await tap(tester, 'Motor');
    await tap(tester, 'Hari ini');
    await tap(tester, 'Lanjut');
    await tester.enterText(find.byType(TextField), 'n77cd');
    await tester.pumpAndSettle();
    final keyboard = tester.testTextInput.setClientArgs!;
    expect(keyboard['textCapitalization'], 'TextCapitalization.characters');
    // false = tipe "visible password" di Android; huruf besarnya bisa diabaikan keyboard.
    expect(keyboard['enableSuggestions'], isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.text('Ketik plat nomor kendaraan'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse, reason: 'tap di luar kolom menutup keyboard');
    await tap(tester, 'Lanjut');
    await tap(tester, 'Plat benar, bayar Rp2.000');
    final bought = env.calls.lastWhere((c) => c.url.path == '/v1/public/tickets');
    expect((jsonDecode(bought.body) as Map)['plate'], 'N 77 CD');
    expect(find.byType(QrImage), findsOneWidget);
    await back(tester);
    expect(find.text('Tampilkan QR karcis'), findsOneWidget);
    expect(find.text('N 77 CD'), findsOneWidget);
    expect(env.calls.where((c) => c.url.path.startsWith('/v1/user')), isEmpty);
  });

  testWidgets('kembali dari layar masuk, lalu buka bantuan', (tester) async {
    final env = TestEnv();
    await env.pumpApp(tester);
    await openLogin(tester);
    await tester.enterText(find.byType(TextField), 'siti@contoh.com');
    await tap(tester, 'Kirim kode');
    await back(tester);
    expect(find.text('Kirim kode'), findsOneWidget);
    await back(tester);
    expect(find.text('Mau parkir?'), findsOneWidget);
    await tap(tester, 'Bantuan dan CS');
    expect(find.text('Chat lewat WhatsApp'), findsOneWidget);
    expect(find.text('Nomor contoh, belum aktif.'), findsOneWidget);
    expect(find.text('Kartu saya hilang.'), findsOneWidget);
  });

  testWidgets('sesi berakhir kembali ke beranda dengan ajakan masuk lagi', (tester) async {
    final env = TestEnv();
    await env.login();
    env
      ..on('GET /v1/user/me', (_) => apiError(401, 'unauthorized', 'token ditolak'))
      ..on('POST /v1/user/refresh', (_) => apiError(401, 'unauthorized', 'token ditolak'));
    await env.pumpApp(tester);
    expect(find.text('Sesi berakhir. Silakan masuk lagi.'), findsOneWidget);
    expect(find.text('Mau parkir?'), findsOneWidget);
    await tap(tester, 'Masuk lagi');
    expect(find.text('Email'), findsOneWidget);
  });

  testWidgets('beranda dengan huruf besar 2x di layar kecil tidak meluber', (tester) async {
    final env = TestEnv();
    await env.pumpApp(tester);
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tap(tester, 'Cek saldo');
    expect(tester.takeException(), isNull);
    await tap(tester, 'Kartu tidak terbaca? Ketik nomor kartu');
    await tap(tester, 'Di mana nomor kartu saya?');
    expect(tester.takeException(), isNull);
    await back(tester);
    await back(tester);
    await tap(tester, 'Masuk atau daftar');
    expect(tester.takeException(), isNull);
  });

  Map<String, dynamic> balanceJson(int balance) => {'plate_no': 'N1234AB', 'vehicle_type': 'motor', 'balance': balance};

  testWidgets('tanpa masuk: tempel kartu, lihat saldo, isi saldo', (tester) async {
    var balance = 50000;
    final env = TestEnv()
      ..on('POST /v1/public/balance', (_) => jsonResp(200, balanceJson(balance)))
      ..on('POST /v1/public/topups', (_) {
        balance = 100000;
        return jsonResp(200, topupJson('paid', balance: balance));
      });
    await env.pumpApp(tester);
    await tap(tester, 'Cek saldo');
    expect(find.text('Tempelkan kartu Park-On'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    env.cardReader.tapCard('04A1B2C3D49F3A');
    await tester.pumpAndSettle();
    expect(env.callsTo('POST /v1/public/balance').single.body, '{"card_uid":"04A1B2C3D49F3A"}');
    expect(find.text('Rp50.000'), findsOneWidget);
    // Kartu yang tertempel lagi di layar saldo diabaikan.
    env.cardReader.tapCard('04A1B2C3D49F3A');
    await tester.pumpAndSettle();
    expect(env.callsTo('POST /v1/public/balance'), hasLength(1));
    await tap(tester, 'Isi saldo');
    await tap(tester, 'Bayar Rp50.000');
    expect(env.callsTo('POST /v1/public/topups').single.body, contains('"card_uid":"04A1B2C3D49F3A"'));
    expect(find.text('Saldo sekarang Rp100.000'), findsOneWidget);
    await tap(tester, 'Selesai');
    expect(find.text('Rp100.000'), findsOneWidget);
    expect(env.calls.where((c) => c.url.path.startsWith('/v1/user')), isEmpty);
    await back(tester);
    await back(tester);
    expect(env.cardReader.isListening, isFalse, reason: 'NFC mati di luar layar tempel kartu');
  });

  testWidgets('tanpa masuk: QR dari kamera atau galeri, QR lain ditolak', (tester) async {
    final env = TestEnv()..on('POST /v1/public/balance', (_) => jsonResp(200, balanceJson(50000)));
    await env.pumpApp(tester);
    await tap(tester, 'Cek saldo');
    env.qrTools.camera = 'https://contoh.id/karcis#PO1.abc';
    await tap(tester, 'Scan QR');
    expect(find.textContaining('bukan QR kendaraan'), findsOneWidget);
    await tap(tester, 'Pilih gambar QR dari galeri');
    expect(find.text('Tidak ada QR yang terbaca.'), findsOneWidget);
    expect(env.callsTo('POST /v1/public/balance'), isEmpty);
    env.qrTools.gallery = 'PV1.contoh';
    await tap(tester, 'Pilih gambar QR dari galeri');
    expect(env.callsTo('POST /v1/public/balance').single.body, '{"qr":"PV1.contoh"}');
    expect(find.text('Rp50.000'), findsOneWidget);
  });

  testWidgets('NFC mati, tidak ada, atau iPhone', (tester) async {
    final env = TestEnv();
    env.cardReader.status = 'off';
    await env.pumpApp(tester);
    await tap(tester, 'Cek saldo');
    await tap(tester, 'Nyalakan NFC');
    expect(env.cardReader.settingsOpened, 1);
    env.cardReader.emit({'status': 'idle'});
    await tester.pumpAndSettle();
    await tap(tester, 'Tempel kartu');
    expect(env.cardReader.started, 1);
    env.cardReader.emit({'status': 'unsupported'});
    await tester.pumpAndSettle();
    expect(find.text('HP ini tidak bisa membaca kartu'), findsOneWidget);
    expect(find.text('Scan QR'), findsOneWidget);
  });

  testWidgets('cadangan: ketik plat dan nomor kartu', (tester) async {
    final env = TestEnv()
      ..on('POST /v1/public/balance', (_) => apiError(404, 'vehicle_not_found', 'plat atau nomor kartu tidak cocok'));
    await env.pumpApp(tester);
    await tap(tester, 'Isi saldo');
    await fillCard(tester);
    await tap(tester, 'Lanjut');
    expect(env.callsTo('POST /v1/public/balance').single.body, '{"plate":"N 1234 AB","card_suffix":"9F3A"}');
    expect(find.text('Plat atau nomor kartu tidak cocok.'), findsOneWidget);
    env.on('POST /v1/public/balance', (_) => jsonResp(200, balanceJson(50000)));
    await tap(tester, 'Lanjut');
    expect(find.text('Pilih nominal'), findsOneWidget);
  });

  testWidgets('akun baru: isi nomor HP, lalu tambah kendaraan', (tester) async {
    final env = TestEnv()..me = meJson([], phone: null);
    env
      ..on('PUT /v1/user/me', (_) => jsonResp(200, env.me = meJson([])))
      ..on('POST /v1/user/wallets', (_) {
        env.me = meJson([walletJson(balance: 0)]);
        return jsonResp(201, walletJson(balance: 0));
      });
    await env.pumpApp(tester);
    await openLogin(tester);
    await tester.enterText(find.byType(TextField), 'siti@contoh.com');
    await tap(tester, 'Kirim kode');
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    expect(find.text('Nomor HP Anda'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '0813 0000 1111');
    await tap(tester, 'Simpan');
    expect(env.callsTo('PUT /v1/user/me').single.body, '{"phone":"+6281300001111"}');
    await tap(tester, 'Tambah kendaraan');
    await tester.enterText(find.byType(TextField), 'n 1234 ab');
    await tap(tester, 'Tambahkan');
    expect(find.text('Pilih jenis kendaraan.'), findsOneWidget);
    await tap(tester, 'Motor');
    await tap(tester, 'Tambahkan');
    expect(env.callsTo('POST /v1/user/wallets').single.body, '{"plate":"N 1234 AB","vehicle_type":"motor"}');
    expect(find.text('Kendaraan saya'), findsOneWidget);
    expect(find.text('Saldo kosong. Isi saldo sebelum parkir.'), findsOneWidget);
  });

  testWidgets('hubungkan kartu: saldo digabung hanya setelah disetujui', (tester) async {
    final env = TestEnv()
      ..on(
          'POST /v1/user/wallets/link-card',
          (r) => r.body.contains('"merge":true')
              ? jsonResp(200, walletJson(balance: 80000))
              : apiError(409, 'merge_required', 'x'));
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Tambah kendaraan atau kartu');
    await tap(tester, 'Hubungkan kartu');
    // Panel masih memutar tanda tunggu di belakang dialog, jadi pumpAndSettle tidak akan selesai.
    Future<void> tapCard() async {
      env.cardReader.tapCard('04A1B2C3D49F3A');
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    await tapCard();
    await tap(tester, 'Batal');
    expect(env.callsTo('POST /v1/user/wallets/link-card'), hasLength(1));
    await tapCard();
    await tap(tester, 'Gabungkan');
    expect(env.callsTo('POST /v1/user/wallets/link-card').last.body, '{"card_uid":"04A1B2C3D49F3A","merge":true}');
    expect(find.text('Kendaraan saya'), findsOneWidget);
    expect(find.text('Kartu terhubung ke N 1234 AB. Saldo Rp80.000.'), findsOneWidget);
  });

  testWidgets('tambah anggota: undang, langsung ketahuan saat bergabung, lalu keluarkan', (tester) async {
    final env = TestEnv();
    env
      ..on('POST /v1/user/wallets/v1/invitations',
          (_) => jsonResp(201, {'code': 'K7Q2-M9XT-4H', 'expires_at': '2026-12-23T02:00:00Z'}))
      ..on('DELETE /v1/user/wallets/v1/members/m2', (_) {
        env.me = meJson([walletJson()]);
        return http.Response('', 204);
      });
    await env.login();
    await env.pumpApp(tester);
    // Belum ada anggota: langsung ke undangan.
    await tap(tester, 'Tambah anggota');
    expect(find.text('K7Q2-M9XT-4H'), findsOneWidget);
    await tap(tester, 'Kirim undangan');
    expect(env.qrTools.shared.single, contains('K7Q2-M9XT-4H'));
    await tester.pump(ParkingPoller.interval);
    await tester.pumpAndSettle();
    expect(find.text('Anggota bertambah'), findsNothing);
    env.me = meJson([
      walletJson(members: [memberJson('m1', owner: true, you: true), memberJson('m2')]),
    ]);
    await tester.pump(ParkingPoller.interval);
    await tester.pumpAndSettle();
    expect(find.text('Anggota bertambah'), findsOneWidget);
    expect(find.textContaining('m2***@contoh.com'), findsOneWidget);
    await tap(tester, 'Selesai');
    expect(find.text('Saldo bersama (2 orang)'), findsOneWidget);
    await tap(tester, '2 anggota');
    await tap(tester, 'Keluarkan');
    await tap(tester, 'Keluarkan');
    expect(env.callsTo('DELETE /v1/user/wallets/v1/members/m2'), hasLength(1));
    expect(find.text('Keluarkan'), findsNothing);
  });

  testWidgets('undangan gagal dibuat: pesannya tampil dan tombolnya bisa dicoba lagi', (tester) async {
    final env = TestEnv()
      ..on('POST /v1/user/wallets/v1/invitations',
          (_) => apiError(409, 'member_limit_reached', 'anggota sudah penuh'));
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Tambah anggota');
    expect(find.textContaining('nggota sudah penuh'), findsOneWidget);
    expect(find.text('Tambah anggota'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('gabung saldo bersama: tempel pesan undangan, lalu buat QR sendiri', (tester) async {
    final shared = walletJson(
      owner: false,
      qrActive: false,
      members: [memberJson('m0', owner: true), memberJson('m1', you: true)],
    );
    final env = TestEnv()..me = meJson([]);
    env
      ..on('POST /v1/user/invitations/accept', (_) {
        env.me = meJson([shared]);
        return jsonResp(200, shared);
      })
      ..on('POST /v1/user/wallets/v1/qr', (_) => jsonResp(200, qrBody('PV1.anggota')));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.getData'
          ? {'text': 'Pakai saldo parkir Park-On saya.\n\nKode undangan: k7q2-m9xt-4h\n\nBuka Park-On'}
          : null,
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Gabung saldo bersama');
    await tap(tester, 'Gabung');
    expect(find.textContaining('10 huruf dan angka'), findsOneWidget);
    await tap(tester, 'Tempel kode');
    await tap(tester, 'Gabung');
    expect(env.callsTo('POST /v1/user/invitations/accept').single.body, '{"code":"K7Q2M9XT4H"}');
    expect(find.text('Anda sudah bergabung'), findsOneWidget);
    await tap(tester, 'Buat QR kendaraan saya');
    expect(env.callsTo('POST /v1/user/wallets/v1/qr'), hasLength(1));
    expect(find.byType(VehicleQrCard), findsOneWidget);
    await back(tester);
    expect(find.text('2 anggota'), findsOneWidget);
  });

  testWidgets('diundang sebelum punya akun: kode dulu, lalu masuk, langsung bergabung', (tester) async {
    final shared = walletJson(owner: false, qrActive: false, members: [memberJson('m0', owner: true), memberJson('m1', you: true)]);
    final env = TestEnv()..me = meJson([]);
    var valid = false;
    env.on('POST /v1/user/invitations/accept', (_) {
      if (!valid) return apiError(404, 'invitation_invalid', 'kode undangan salah');
      env.me = meJson([shared]);
      return jsonResp(200, shared);
    });
    await env.pumpApp(tester);
    await tap(tester, 'Gabung saldo bersama');
    await tester.enterText(find.byType(TextField), 'k7q2-m9xt-4h');
    await tap(tester, 'Lanjut');
    expect(env.callsTo('POST /v1/user/invitations/accept'), isEmpty);
    await tester.enterText(find.byType(TextField), 'siti@contoh.com');
    await tap(tester, 'Kirim kode');
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    // Kode ditolak: sudah masuk, kodenya masih terisi dan bisa dicoba lagi.
    expect(env.callsTo('POST /v1/user/invitations/accept').single.body, '{"code":"K7Q2M9XT4H"}');
    expect(find.textContaining('ode undangan salah'), findsOneWidget);
    valid = true;
    await tap(tester, 'Gabung');
    expect(find.text('Anda sudah bergabung'), findsOneWidget);
    await tap(tester, 'Nanti saja');
    expect(find.text('Kendaraan saya'), findsOneWidget);
    expect(find.text('2 anggota'), findsOneWidget);
  });

  test('kode undangan dibaca dari ketikan maupun seluruh pesan', () {
    expect(cleanInvitationCode('k7q2 m9xt 4h'), 'K7Q2M9XT4H');
    expect(cleanInvitationCode('K7Q2-M9XT-4H'), 'K7Q2M9XT4H');
    expect(cleanInvitationCode('Pakai saldo saya. Kode undangan: K7Q2-M9XT-4H\nBuka'), 'K7Q2M9XT4H');
    expect(cleanInvitationCode('k7'), 'K7');
  });

  testWidgets('anggota tidak bisa memblokir kartu, tetapi bisa keluar', (tester) async {
    final env = TestEnv()
      ..me = meJson([
        walletJson(owner: false, members: [memberJson('m0', owner: true), memberJson('m1', you: true)]),
      ]);
    env.on('DELETE /v1/user/wallets/v1/members/m1', (_) {
      env.me = meJson([]);
      return http.Response('', 204);
    });
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Kelola');
    expect(find.text('Blokir'), findsNothing);
    expect(find.text('Tambah anggota'), findsNothing);
    await tap(tester, 'Keluar dari saldo ini');
    await tap(tester, 'Keluar');
    expect(find.textContaining('Belum ada kendaraan'), findsOneWidget);
    expect(env.account.cachedQr('v1'), isNull);
  });

  testWidgets('QR kendaraan bisa dibagikan untuk dicetak', (tester) async {
    final env = TestEnv();
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Tampilkan QR kendaraan');
    await tester.runAsync(() async {
      await tester.tap(find.text('Bagikan'));
      for (var i = 0; i < 100 && env.qrTools.shared.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(env.qrTools.shared.single, 'QR kendaraan Park-On N 1234 AB');
    expect(env.qrTools.image!.take(4), [0x89, 0x50, 0x4E, 0x47]);
  });

  testWidgets('tanpa masuk: isi saldo QRIS bisa dilanjutkan setelah app ditutup', (tester) async {
    final env = TestEnv();
    final gateway = FakeGateway(env);
    await env.cards.topup(CardProof.qr('PV1.contoh'), 50000);
    final sent = env.callsTo('POST /v1/public/topups').single.body;
    await env.pumpApp(tester);
    await tap(tester, 'Lanjutkan');
    expect(find.byType(QrImage), findsOneWidget);
    gateway.status = 'paid';
    await tester.pump(QrisView.pollInterval);
    await tester.pumpAndSettle();
    expect(find.text('Saldo sekarang Rp100.000'), findsOneWidget);
    // Permintaan yang sama persis, jadi tidak ada pembayaran kedua.
    expect(env.callsTo('POST /v1/public/topups').map((c) => c.body).toSet(), {sent});
    await tap(tester, 'Selesai');
    expect(find.text('Isi saldo belum selesai dibayar'), findsNothing);
    expect(env.store.values.keys, ['intro.seen']);
  });

  testWidgets('kode salah menampilkan pesan server', (tester) async {
    final env = TestEnv()
      ..on('POST /v1/user/otp/verify', (_) => apiError(401, 'otp_invalid', 'kode salah atau sudah kedaluwarsa'));
    await env.pumpApp(tester);
    await openLogin(tester);
    await tester.enterText(find.byType(TextField), 'siti@contoh.com');
    await tap(tester, 'Kirim kode');
    await tester.enterText(find.byType(TextField), '000000');
    await tester.pumpAndSettle();
    expect(find.text('Kode salah atau sudah kedaluwarsa.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('QR kendaraan tampil tanpa sinyal setelah pernah dibuka', (tester) async {
    final env = TestEnv();
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Tampilkan QR kendaraan');
    expect(find.byType(QrImage), findsOneWidget);
    await back(tester);
    env.offline = true;
    await tap(tester, 'Tampilkan QR kendaraan');
    expect(find.byType(QrImage), findsOneWidget);
    expect(find.text('Sinyal sedang lemah'), findsOneWidget);
  });

  testWidgets('isi saldo dengan nominal ketikan', (tester) async {
    final env = TestEnv()
      ..on('POST /v1/user/topups', (_) => jsonResp(200, {...topupJson('paid', balance: 125000), 'amount': 75000}));
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Isi saldo');
    await tester.enterText(find.byType(TextField), '5000');
    await tester.pumpAndSettle();
    expect(find.text('Antara Rp10.000 dan Rp2.000.000'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '75000');
    await tester.pumpAndSettle();
    await tap(tester, 'Bayar Rp75.000');
    expect(find.text('Saldo sekarang Rp125.000'), findsOneWidget);
    expect(env.callsTo('POST /v1/user/topups').single.body, contains('"amount":75000'));
  });

  // Layar QRIS terus memantau status, jadi pumpAndSettle hanya dipakai setelah layarnya hilang.
  testWidgets('isi saldo dengan QRIS: tunggu lunas, tutup layar, lanjutkan', (tester) async {
    final env = TestEnv();
    final gateway = FakeGateway(env);
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Isi saldo');
    await tap(tester, 'Bayar Rp50.000');
    expect(find.byType(QrImage), findsOneWidget);
    expect(find.text('Salin alamat QRIS'), findsOneWidget);
    await tester.pump(QrisView.pollInterval);
    expect(find.textContaining('Saldo bertambah'), findsNothing);

    await back(tester);
    expect(find.text('Isi saldo belum selesai dibayar'), findsOneWidget);
    await tap(tester, 'Lanjutkan');
    env.offline = true;
    await tester.pump(QrisView.pollInterval);
    await tester.pump();
    expect(find.text('Status pembayaran belum bisa dicek'), findsOneWidget);
    env.offline = false;
    gateway.status = 'paid';
    await tester.pump(QrisView.pollInterval);
    await tester.pumpAndSettle();
    expect(find.text('Saldo bertambah Rp50.000'), findsOneWidget);
    expect(find.text('Saldo sekarang Rp100.000'), findsOneWidget);
    await tap(tester, 'Selesai');
    expect(find.text('Isi saldo belum selesai dibayar'), findsNothing);
  });

  testWidgets('QRIS kedaluwarsa kembali ke pilihan nominal', (tester) async {
    final env = TestEnv();
    final gateway = FakeGateway(env);
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Isi saldo');
    await tap(tester, 'Bayar Rp50.000');
    gateway.status = 'expired';
    await tester.pump(QrisView.pollInterval);
    await tester.pumpAndSettle();
    expect(find.text('Waktu pembayaran habis'), findsOneWidget);
    await tap(tester, 'Buat pembayaran baru');
    expect(find.text('Pilih nominal'), findsOneWidget);
    expect(env.account.topupOrders, isEmpty);
  });

  testWidgets('blokir kartu meminta konfirmasi', (tester) async {
    final env = TestEnv();
    env.on('POST /v1/user/wallets/v1/cards/c1/block', (_) {
      env.me = meJson([walletJson(cardStatus: 'blocked')]);
      return jsonResp(200, <String, dynamic>{});
    });
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Kelola');
    await tap(tester, 'Blokir');
    await tap(tester, 'Batal');
    expect(env.callsTo('POST /v1/user/wallets/v1/cards/c1/block'), isEmpty);
    await tap(tester, 'Blokir');
    await tap(tester, 'Blokir');
    expect(env.callsTo('POST /v1/user/wallets/v1/cards/c1/block'), hasLength(1));
    expect(find.text('Diblokir'), findsOneWidget);
  });

  testWidgets('beli karcis langkah demi langkah, lalu tetap ada setelah keluar', (tester) async {
    final env = TestEnv()
      ..on('GET /v1/public/locations', (_) => jsonResp(200, {
            'items': [
              {'id': 'l1', 'name': 'Pasar Kepanjen', 'area_name': 'Kabupaten Malang', 'tenant_name': 'Kab. Malang'},
            ],
          }))
      ..on('GET /v1/public/tickets/quote', (_) => jsonResp(200, {'outcome': 'accepted', 'price': 2000, 'use_date': 'x'}))
      ..on('POST /v1/public/tickets', (_) => jsonResp(200, ticketJson()));
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Karcis');
    await tap(tester, 'Beli karcis');
    await tap(tester, 'Pasar Kepanjen');
    await tap(tester, 'Motor');
    await tap(tester, 'Hari ini');
    expect(find.text('Harga karcis: Rp2.000'), findsOneWidget);
    await tap(tester, 'Lanjut');
    await tester.enterText(find.byType(TextField), 'n 77 cd');
    await tester.pumpAndSettle();
    await tap(tester, 'Lanjut');
    await tap(tester, 'Plat benar, bayar Rp2.000');
    // Server status belum menjawab dengan benar (404), QR tetap tampil.
    expect(find.byType(QrImage), findsOneWidget);
    await back(tester);
    await tap(tester, 'Akun');
    await tap(tester, 'Keluar dari akun');
    await tap(tester, 'Keluar');
    expect(find.text('Tampilkan QR karcis'), findsOneWidget);
    expect(find.text('N 77 CD'), findsOneWidget);
    expect(env.store.values.keys, unorderedEquals(['intro.seen', 'tickets']));
  });

  testWidgets('karcis QRIS yang belum dibayar bisa dilanjutkan dari beranda', (tester) async {
    final env = TestEnv();
    final gateway = FakeGateway(env);
    await env.tickets.buy(locationId: 'l1', type: VehicleType.motor, date: env.now, plate: 'N 77 CD');
    await env.pumpApp(tester);
    await tap(tester, 'Lanjutkan');
    expect(find.text('Rp2.000'), findsOneWidget);
    gateway.status = 'paid';
    await tester.pump(QrisView.pollInterval);
    await tester.pumpAndSettle();
    expect(find.byType(TicketScreen), findsOneWidget);
    await back(tester);
    expect(find.text('Pembayaran karcis belum selesai'), findsNothing);
    expect(find.text('N 77 CD'), findsOneWidget);
  });

  testWidgets('huruf besar 2x di layar kecil tidak meluber', (tester) async {
    final env = TestEnv();
    await env.login();
    await env.pumpApp(tester);
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tap(tester, 'Isi saldo');
    await back(tester);
    await tap(tester, 'Kelola');
    expect(tester.takeException(), isNull);
  });

  test('status karcis', () {
    TicketStatus s(String state, {String? parked}) => TicketStatus(
          state: state,
          validFrom: DateTime(2026, 12, 22),
          validUntil: DateTime(2026, 12, 23),
          useDate: DateTime(2026, 12, 22),
          parkedLocationName: parked,
        );
    final day = DateTime(2026, 12, 22, 9);
    expect(describeTicket(s('unused'), day).title, 'Karcis berlaku hari ini');
    expect(describeTicket(s('used'), day).title, 'Karcis berlaku hari ini');
    expect(describeTicket(s('used', parked: 'Pasar'), day).title, 'Sedang parkir di Pasar');
    expect(describeTicket(s('unused'), DateTime(2026, 12, 21)).title, 'Belum bisa dipakai');
    expect(describeTicket(s('used'), DateTime(2026, 12, 23)).title, 'Karcis sudah berakhir');
    expect(describeTicket(s('forfeited'), day).tone, Tone.error);
    expect(describeTicket(s('void'), day).tone, Tone.error);
  });
}
