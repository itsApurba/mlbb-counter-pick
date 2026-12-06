import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mlbb_counter_pick/gemini/gemini_client.dart';
import 'package:mlbb_counter_pick/settings/settings_screen.dart';
import 'package:mlbb_counter_pick/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// Fake Gemini API: one model list and a fixed reply. Wrong keys get 400.
GeminiClient fakeGemini() => GeminiClient(
  httpClient: MockClient((request) async {
    if (request.headers['x-goog-api-key'] != 'AIzaGoodKey1234') {
      return http.Response(
        '{"error":{"code":400,"message":"API key not valid."}}',
        400,
      );
    }
    if (request.method == 'GET') {
      return http.Response(
        jsonEncode({
          'models': [
            {
              'name': 'models/gemini-2.5-flash',
              'displayName': 'Gemini 2.5 Flash',
              'supportedGenerationMethods': ['generateContent'],
            },
            {
              'name': 'models/embedding-001',
              'supportedGenerationMethods': ['embedContent'],
            },
          ],
        }),
        200,
      );
    }
    return http.Response(
      jsonEncode({
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': 'OK'},
              ],
            },
          },
        ],
      }),
      200,
    );
  }),
);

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

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(store: store, gemini: fakeGemini()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('save key, see it masked, pick a model, test it', (tester) async {
    await pump(tester);

    await tester.enterText(
      find.byKey(const Key('apiKeyField')),
      'AIzaGoodKey1234',
    );
    await tester.tap(find.byKey(const Key('saveKeyButton')));
    await tester.pumpAndSettle();

    expect(keys.value, 'AIzaGoodKey1234');
    expect(find.text('AIza…1234'), findsOneWidget);
    expect(find.text('AIzaGoodKey1234'), findsNothing);

    // Only the generateContent model is offered.
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    expect(find.textContaining('embedding-001'), findsNothing);
    await tester.tap(find.text('Gemini 2.5 Flash (gemini-2.5-flash)').last);
    await tester.pumpAndSettle();
    expect(await store.readModel(), 'gemini-2.5-flash');

    await tester.tap(find.byKey(const Key('testKeyButton')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Works. gemini-2.5-flash replied "OK"'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('removeKeyButton')));
    await tester.pumpAndSettle();
    expect(keys.value, isNull);
    expect(find.byKey(const Key('apiKeyField')), findsOneWidget);
  });

  testWidgets('typed model name is saved and a bad key shows the error', (
    tester,
  ) async {
    keys.value = 'AIzaWrongKey999';
    await pump(tester);

    expect(find.textContaining('API key not valid.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('modelField')),
      'models/gemini-custom',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(await store.readModel(), 'gemini-custom');

    await tester.tap(find.byKey(const Key('testKeyButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('testResult')), findsOneWidget);
    expect(
      find.textContaining('Failed: HTTP 400: API key not valid.'),
      findsOneWidget,
    );
  });

  testWidgets('a storage read failure still shows a usable screen', (
    tester,
  ) async {
    store = SettingsStore(
      keyStorage: BrokenKeyStorage(),
      prefs: await SharedPreferences.getInstance(),
    );
    await pump(tester);

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(const Key('storageError')), findsOneWidget);
    expect(find.byKey(const Key('apiKeyField')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('apiKeyField')),
      'AIzaGoodKey1234',
    );
    await tester.tap(find.byKey(const Key('saveKeyButton')));
    await tester.pumpAndSettle();
    expect(find.text('AIza…1234'), findsOneWidget);
    expect(find.byKey(const Key('storageError')), findsNothing);
  });
}
