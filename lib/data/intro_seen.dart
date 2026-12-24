import '../core/secure_store.dart';

/// Ingatan bahwa slide pengenalan sudah pernah dilihat di HP ini.
class IntroSeen {
  IntroSeen(this._store);

  static const _key = 'intro.seen';

  final SecureStore _store;

  bool get value => _value;
  bool _value = true;

  Future<void> load() async {
    try {
      _value = await _store.read(_key) != null;
    } on Object {
      // Penyimpanan bermasalah: langsung ke beranda, jangan mengulang slide di setiap pembukaan.
      _value = true;
    }
  }

  Future<void> mark() async {
    if (_value) return;
    _value = true;
    try {
      await _store.write(_key, '1');
    } on Object {
      // Paling buruk slide tampil sekali lagi.
    }
  }
}
