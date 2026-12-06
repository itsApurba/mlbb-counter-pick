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
