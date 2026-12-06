import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mlbb_counter_pick/gemini/gemini_client.dart';

void main() {
  group('parseModels', () {
    test('keeps only models that support generateContent', () {
      final models = parseModels({
        'models': [
          {
            'name': 'models/gemini-2.5-flash',
            'displayName': 'Gemini 2.5 Flash',
            'supportedGenerationMethods': ['generateContent', 'countTokens'],
          },
          {
            'name': 'models/text-embedding-004',
            'displayName': 'Text Embedding 004',
            'supportedGenerationMethods': ['embedContent'],
          },
          {'name': 'models/no-methods'},
          {
            'name': 'models/gemini-2.5-pro',
            'supportedGenerationMethods': ['generateContent'],
          },
        ],
      });
      expect(models, const [
        GeminiModel(id: 'gemini-2.5-flash', displayName: 'Gemini 2.5 Flash'),
        GeminiModel(id: 'gemini-2.5-pro', displayName: 'gemini-2.5-pro'),
      ]);
    });

    test('returns empty list for missing or malformed models', () {
      expect(parseModels({}), isEmpty);
      expect(parseModels({'models': 'nope'}), isEmpty);
      expect(
        parseModels({
          'models': [1, 'x', null],
        }),
        isEmpty,
      );
    });
  });

  test('normalizeModelId strips models/ prefix and whitespace', () {
    expect(normalizeModelId(' models/gemini-2.5-flash '), 'gemini-2.5-flash');
    expect(normalizeModelId('gemini-2.5-flash'), 'gemini-2.5-flash');
  });

  test('errorMessageFromBody reads Gemini error JSON', () {
    expect(
      errorMessageFromBody(
        '{"error":{"code":400,"message":"API key not valid."}}',
      ),
      'API key not valid.',
    );
    expect(errorMessageFromBody('plain text'), 'plain text');
    expect(errorMessageFromBody(''), 'Unknown error');
  });

  group('GeminiClient', () {
    test('listModels sends key in header, follows pages, sorts', () async {
      final requests = <http.Request>[];
      final client = GeminiClient(
        httpClient: MockClient((request) async {
          requests.add(request);
          final token = request.url.queryParameters['pageToken'];
          if (token == null) {
            return http.Response(
              jsonEncode({
                'models': [
                  {
                    'name': 'models/gemini-b',
                    'supportedGenerationMethods': ['generateContent'],
                  },
                ],
                'nextPageToken': 'page2',
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'models': [
                {
                  'name': 'models/gemini-a',
                  'supportedGenerationMethods': ['generateContent'],
                },
              ],
            }),
            200,
          );
        }),
      );

      final models = await client.listModels('secret-key');

      expect(models.map((m) => m.id), ['gemini-a', 'gemini-b']);
      expect(requests, hasLength(2));
      for (final r in requests) {
        expect(r.method, 'GET');
        expect(r.headers['x-goog-api-key'], 'secret-key');
        expect(r.url.path, '/v1beta/models');
        expect(r.url.queryParameters.containsKey('key'), isFalse);
      }
      expect(requests[1].url.queryParameters['pageToken'], 'page2');
    });

    test('listModels throws GeminiException with API message', () async {
      final client = GeminiClient(
        httpClient: MockClient(
          (_) async => http.Response(
            '{"error":{"code":400,"message":"API key not valid."}}',
            400,
          ),
        ),
      );
      expect(
        () => client.listModels('bad'),
        throwsA(
          isA<GeminiException>()
              .having((e) => e.message, 'message', 'API key not valid.')
              .having((e) => e.statusCode, 'statusCode', 400),
        ),
      );
    });

    test('testModel posts to generateContent and returns reply text', () async {
      late http.Request sent;
      final client = GeminiClient(
        httpClient: MockClient((request) async {
          sent = request;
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

      final reply = await client.testModel('k', 'models/gemini-2.5-flash');

      expect(reply, 'OK');
      expect(sent.method, 'POST');
      expect(sent.url.path, '/v1beta/models/gemini-2.5-flash:generateContent');
      expect(sent.headers['x-goog-api-key'], 'k');
      expect(jsonDecode(sent.body)['contents'], isNotEmpty);
    });

    test('network failure becomes GeminiException', () async {
      final client = GeminiClient(
        httpClient: MockClient((_) async => throw Exception('offline')),
      );
      expect(() => client.testModel('k', 'm'), throwsA(isA<GeminiException>()));
    });
  });

  test('a non-JSON 200 response becomes GeminiException', () async {
    final client = GeminiClient(
      httpClient: MockClient((_) async => http.Response('<html>oops', 200)),
    );
    expect(() => client.listModels('k'), throwsA(isA<GeminiException>()));
    expect(() => client.testModel('k', 'm'), throwsA(isA<GeminiException>()));
  });

  test('replyText handles odd shapes', () {
    expect(replyText({}), '(empty reply)');
    expect(
      replyText({
        'candidates': ['x'],
      }),
      '(empty reply)',
    );
    expect(
      replyText({
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': 'O'},
                {'text': 'K '},
              ],
            },
          },
        ],
      }),
      'OK',
    );
  });
}
