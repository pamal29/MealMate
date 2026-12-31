import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'auth_service.dart';

/// Keeps the session in the phone's encrypted storage.
class SecureSession implements SessionStore {
  static const _key = 'session';
  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String? session) => session == null
      ? _storage.delete(key: _key)
      : _storage.write(key: _key, value: session);
}
