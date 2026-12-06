import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../gemini/gemini_client.dart';

/// Where the Gemini key lives. The app uses [SecureKeyStorage]; tests use a
/// fake.
abstract class KeyStorage {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

/// Keeps the key in the phone's encrypted storage (Android Keystore / iOS
/// Keychain) through flutter_secure_storage.
class SecureKeyStorage implements KeyStorage {
  SecureKeyStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'gemini_api_key';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);

  @override
  Future<void> delete() => _storage.delete(key: _key);
}

/// Shows only the start and end of a key, e.g. `AIza…3xQk`.
String maskApiKey(String key) {
  if (key.length <= 8) return '•' * key.length;
  return '${key.substring(0, 4)}…${key.substring(key.length - 4)}';
}

/// Reads and writes the app settings: the Gemini key (secure storage) and the
/// chosen model (shared_preferences).
class SettingsStore {
  SettingsStore({required this._keyStorage, SharedPreferences? prefs})
    : _prefsOverride = prefs;

  static const modelPrefKey = 'gemini_model';

  final KeyStorage _keyStorage;
  final SharedPreferences? _prefsOverride;

  Future<SharedPreferences> get _prefs async =>
      _prefsOverride ?? await SharedPreferences.getInstance();

  Future<String?> readApiKey() async {
    final key = await _keyStorage.read();
    return key == null || key.trim().isEmpty ? null : key;
  }

  /// Saves a trimmed key. Throws [ArgumentError] if it is empty.
  Future<void> saveApiKey(String key) async {
    final trimmed = key.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(key, 'key', 'must not be empty');
    }
    await _keyStorage.write(trimmed);
  }

  Future<void> removeApiKey() => _keyStorage.delete();

  Future<String?> readModel() async {
    final model = (await _prefs).getString(modelPrefKey);
    return model == null || model.trim().isEmpty ? null : model;
  }

  /// Saves the model id (without `models/`). An empty name clears it.
  Future<void> saveModel(String model) async {
    final id = normalizeModelId(model);
    final prefs = await _prefs;
    if (id.isEmpty) {
      await prefs.remove(modelPrefKey);
    } else {
      await prefs.setString(modelPrefKey, id);
    }
  }
}
