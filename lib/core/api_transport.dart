import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_exception.dart';

/// Pemanggil HTTP mentah ke backend. Tidak tahu soal token; itu tugas `AuthService`.
/// Semua kegagalan diubah menjadi [ApiException] atau [NetworkException].
class ApiTransport {
  ApiTransport({
    required this.baseUrl,
    http.Client? client,
    this.accessKey = '',
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  final Uri baseUrl;

  /// Kunci untuk Cloudflare di depan server uji, bukan untuk backend.
  final String accessKey;
  final Duration timeout;
  final http.Client _client;

  Future<Map<String, dynamic>?> send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    String? accessToken,
  }) async {
    final base = baseUrl.path.endsWith('/') ? baseUrl.path.substring(0, baseUrl.path.length - 1) : baseUrl.path;
    final req = http.Request(method, baseUrl.replace(path: '$base$path', queryParameters: query))
      ..headers['Accept'] = 'application/json';
    // Hanya lewat HTTPS, supaya kunci tidak terbaca di jaringan.
    if (accessKey.isNotEmpty && baseUrl.scheme == 'https') req.headers['X-Parkon-Access'] = accessKey;
    if (accessToken != null) req.headers['Authorization'] = 'Bearer $accessToken';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }

    final http.Response resp;
    try {
      resp = await _client.send(req).then(http.Response.fromStream).timeout(timeout);
    } on Exception catch (e) {
      // Tanpa sinyal, DNS, timeout, TLS gagal, koneksi putus di tengah jalan.
      throw NetworkException(e);
    }

    final status = resp.statusCode;
    Object? decoded;
    if (resp.bodyBytes.isNotEmpty) {
      try {
        decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      } on FormatException {
        decoded = null;
      }
    }

    if (status >= 200 && status < 300) {
      if (resp.bodyBytes.isEmpty) return null;
      if (decoded is Map<String, dynamic>) return decoded;
      // Mis. halaman login Wi-Fi publik yang membalas 200 berisi HTML.
      throw const NetworkException('balasan bukan JSON');
    }
    if (decoded is Map<String, dynamic> && decoded['code'] is String) {
      final code = decoded['code'] as String;
      throw ApiException(
        statusCode: status,
        code: code,
        message: sentence((decoded['message'] as String?) ?? 'Terjadi kesalahan ($code)'),
        requestId: decoded['request_id'] as String?,
      );
    }
    // 403 tanpa `code` bukan dari backend, tetapi dari Cloudflare di depannya. Diperlakukan seperti
    // tanpa sinyal, supaya kunci idempoten pembayaran yang belum pasti tidak dibuang.
    if (status == 403) throw const NetworkException('ditolak sebelum sampai ke backend');
    throw ApiException(
      statusCode: status,
      code: 'http_$status',
      message: status >= 500
          ? 'Server sedang bermasalah. Coba lagi beberapa saat lagi.'
          : 'Permintaan ditolak server (status $status).',
    );
  }
}

/// Pesan server ditulis huruf kecil tanpa titik: "kartu sudah diblokir" -> "Kartu sudah diblokir."
String sentence(String s) {
  final t = s.trim();
  if (t.isEmpty) return t;
  final first = t[0].toUpperCase() + t.substring(1);
  return RegExp(r'[.!?]$').hasMatch(first) ? first : '$first.';
}
