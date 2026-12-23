import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:park_on_user/core/api_exception.dart';
import 'package:park_on_user/core/api_transport.dart';

void main() {
  Future<http.Request> kirim(String baseUrl, String key) async {
    late http.Request terkirim;
    final t = ApiTransport(
      baseUrl: Uri.parse(baseUrl),
      accessKey: key,
      client: MockClient((r) async {
        terkirim = r;
        return http.Response('{}', 200);
      }),
    );
    await t.send('GET', '/v1/x');
    return terkirim;
  }

  test('kunci akses server uji hanya dikirim lewat HTTPS', () async {
    expect((await kirim('https://uji.local', 'k')).headers['X-Parkon-Access'], 'k');
    expect((await kirim('http://uji.local', 'k')).headers.containsKey('X-Parkon-Access'), isFalse);
    expect((await kirim('https://uji.local', '')).headers.containsKey('X-Parkon-Access'), isFalse);
  });

  test('403 dari Cloudflare tidak dianggap jawaban backend', () async {
    ApiTransport balas(String body) => ApiTransport(
          baseUrl: Uri.parse('https://uji.local'),
          client: MockClient((_) async => http.Response(body, 403)),
        );
    await expectLater(
      balas('<html>blocked</html>').send('POST', '/v1/x'),
      throwsA(isA<NetworkException>()),
    );
    await expectLater(
      balas('{"code":"forbidden","message":"tidak boleh"}').send('POST', '/v1/x'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'forbidden')),
    );
  });
}
