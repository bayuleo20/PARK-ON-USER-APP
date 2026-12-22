import 'package:flutter_test/flutter_test.dart';
import 'package:park_on_user/device/card_reader.dart';
import 'package:park_on_user/device/qr_tools.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('event NFC: kartu diterima, kartu lain ditolak', () {
    CardEvent? read(String uid, String type) => CardEvent.parse({'uid': uid, 'type': type});
    expect((read('04a1b2c3d49f3a', 'A')! as CardFound).uid, '04A1B2C3D49F3A');
    expect(read('E004010012345678', 'V'), isA<CardFound>());
    expect(read('08112233', 'A'), isA<CardRejected>(), reason: 'nomor acak dari HP');
    expect(read('11223344', 'B'), isA<CardRejected>(), reason: 'e-KTP');
    expect(read('', 'other'), isA<CardRejected>());
    expect((CardEvent.parse({'status': 'off'})! as CardStatus).status, NfcStatus.off);
    expect((CardEvent.parse({'status': 'baru'})! as CardStatus).status, NfcStatus.unsupported);
    expect(CardEvent.parse('x'), isNull);
  });

  testWidgets('gambar QR untuk dicetak berupa PNG', (tester) async {
    final png = await tester.runAsync(() => renderQrCard(qr: 'PV1.contoh', plate: 'N 1234 AB'));
    expect(png!.take(4), [0x89, 0x50, 0x4E, 0x47]);
  });
}
