import 'package:flutter_test/flutter_test.dart';
import 'package:mlbb_counter_pick/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  late FakeKeyStorage keys;
  late SettingsStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    keys = FakeKeyStorage();
    store = SettingsStore(
      keyStorage: keys,
      prefs: await SharedPreferences.getInstance(),
    );
  });

  test('key round trip: save trims, read, remove', () async {
    expect(await store.readApiKey(), isNull);
    await store.saveApiKey('  AIzaSecret123  ');
    expect(keys.value, 'AIzaSecret123');
    expect(await store.readApiKey(), 'AIzaSecret123');
    await store.removeApiKey();
    expect(await store.readApiKey(), isNull);
  });

  test('saving an empty key is rejected', () async {
    expect(() => store.saveApiKey('   '), throwsArgumentError);
    expect(keys.value, isNull);
  });

  test('model is saved without models/ prefix and can be cleared', () async {
    expect(await store.readModel(), isNull);
    await store.saveModel('models/gemini-2.5-flash');
    expect(await store.readModel(), 'gemini-2.5-flash');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(SettingsStore.modelPrefKey), 'gemini-2.5-flash');
    await store.saveModel('  ');
    expect(await store.readModel(), isNull);
  });

  test('the key is never written to shared_preferences', () async {
    await store.saveApiKey('AIzaSecret123');
    final prefs = await SharedPreferences.getInstance();
    for (final k in prefs.getKeys()) {
      expect(prefs.get(k), isNot('AIzaSecret123'));
    }
  });

  test('maskApiKey hides the middle of the key', () {
    expect(maskApiKey('AIzaSyABCDEFGHIJ1234'), 'AIza…1234');
    expect(maskApiKey('short'), '•••••');
  });
}
