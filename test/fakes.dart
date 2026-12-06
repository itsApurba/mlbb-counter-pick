import 'package:mlbb_counter_pick/settings/settings_store.dart';

/// In-memory stand-in for the phone's secure storage.
class FakeKeyStorage implements KeyStorage {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String v) async => value = v;

  @override
  Future<void> delete() async => value = null;
}

/// Secure storage that fails, like a phone whose keystore was reset.
class BrokenKeyStorage implements KeyStorage {
  @override
  Future<String?> read() async => throw Exception('Failed to unwrap key');

  @override
  Future<void> write(String v) async {}

  @override
  Future<void> delete() async {}
}
