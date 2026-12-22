import 'package:uuid/uuid.dart';

import '../core/api_exception.dart';

/// Kunci idempoten untuk pembayaran. Isi yang sama memakai kunci yang sama sampai server memberi
/// jawaban pasti, walaupun pengguna menutup layar lalu mencoba lagi. Jadi jaringan putus setelah
/// server memproses tidak menghasilkan isi saldo atau karcis ganda.
class PendingKeys {
  final _keys = <String, String>{};

  Future<T> run<T>(String content, Future<T> Function(String key) send) async {
    final key = _keys.putIfAbsent(content, () => const Uuid().v7());
    try {
      final r = await send(key);
      _keys.remove(content);
      return r;
    } on NetworkException {
      rethrow;
    } on ApiException catch (e) {
      // QRIS gagal dibuat di payment gateway: kunci lama sudah tercatat gagal, jadi harus kunci baru.
      if (!e.isRetryable || e.code == 'payment_gateway_error') _keys.remove(content);
      rethrow;
    } on ApiFailure {
      // Server sudah menjawab pasti (mis. karcis ditolak atau pembayaran gagal).
      _keys.remove(content);
      rethrow;
    }
  }
}
