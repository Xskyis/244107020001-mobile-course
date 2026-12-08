import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraksi penyimpanan kredensial/rahasia agar terisolasi dan mudah diuji.
abstract interface class SecretStore {
  Future<void> saveSecret(String key, String value);
  Future<String?> readSecret(String key);
  Future<void> deleteSecret(String key);
}

/// Implementasi produksi berbasis Keystore (Android) / Keychain (iOS).
class SecureSecretStore implements SecretStore {
  const SecureSecretStore([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(
              storageNamespace: 'week5_secure_store',
              migrateWithBackup: false,
              resetOnError: true,
            ),
          );

  final FlutterSecureStorage _storage;

  @override
  Future<void> saveSecret(String key, String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      await _storage.delete(key: key);
      return;
    }
    await _storage.write(key: key, value: trimmed);
  }

  @override
  Future<String?> readSecret(String key) async {
    final value = await _storage.read(key: key);
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  @override
  Future<void> deleteSecret(String key) => _storage.delete(key: key);
}

/// Implementasi palsu di memori untuk pengujian unit & widget deterministik.
class FakeSecretStore implements SecretStore {
  FakeSecretStore([Map<String, String>? initial])
    : _values = Map<String, String>.from(initial ?? const {});

  final Map<String, String> _values;

  @override
  Future<void> saveSecret(String key, String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      _values.remove(key);
      return;
    }
    _values[key] = trimmed;
  }

  @override
  Future<String?> readSecret(String key) async {
    final value = _values[key]?.trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  @override
  Future<void> deleteSecret(String key) async {
    _values.remove(key);
  }
}
