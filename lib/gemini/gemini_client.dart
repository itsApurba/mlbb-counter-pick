import 'dart:convert';

import 'package:http/http.dart' as http;

/// A Gemini model that can be chosen in Settings.
class GeminiModel {
  const GeminiModel({required this.id, required this.displayName});

  /// Model id without the `models/` prefix, e.g. `gemini-2.5-flash`.
  final String id;

  /// Human-friendly name from the API, falling back to [id].
  final String displayName;

  @override
  bool operator ==(Object other) =>
      other is GeminiModel &&
      other.id == id &&
      other.displayName == displayName;

  @override
  int get hashCode => Object.hash(id, displayName);

  @override
  String toString() => 'GeminiModel($id, $displayName)';
}

/// An error returned by the Gemini API, or a network failure.
class GeminiException implements Exception {
  const GeminiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() =>
      statusCode == null ? message : 'HTTP $statusCode: $message';
}

/// Removes a leading `models/` so ids can be used in request paths.
String normalizeModelId(String name) {
  final trimmed = name.trim();
  return trimmed.startsWith('models/')
      ? trimmed.substring('models/'.length)
      : trimmed;
}

/// Parses one page of the list-models response, keeping only models that
/// support `generateContent`.
List<GeminiModel> parseModels(Map<String, dynamic> json) {
  final models = json['models'];
  if (models is! List) return const [];
  final result = <GeminiModel>[];
  for (final entry in models) {
    if (entry is! Map<String, dynamic>) continue;
    final methods = entry['supportedGenerationMethods'];
    if (methods is! List || !methods.contains('generateContent')) continue;
    final name = entry['name'];
    if (name is! String || name.trim().isEmpty) continue;
    final id = normalizeModelId(name);
    final displayName = entry['displayName'];
    result.add(
      GeminiModel(
        id: id,
        displayName: displayName is String && displayName.isNotEmpty
            ? displayName
            : id,
      ),
    );
  }
  return result;
}

/// Reads the error message from a Gemini error response body.
String errorMessageFromBody(String body) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) {
      final error = decoded['error'];
      if (error is Map<String, dynamic> && error['message'] is String) {
        return error['message'] as String;
      }
    }
  } on FormatException {
    // Not JSON; fall through.
  }
  return body.isEmpty ? 'Unknown error' : body;
}

/// Decodes a JSON object body, turning bad bodies into [GeminiException].
Map<String, dynamic> decodeJsonObject(String body) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
  } on FormatException {
    // Handled below.
  }
  throw const GeminiException('Unexpected response from Gemini.');
}

/// Small client for the Gemini REST API. The key is sent in the
/// `x-goog-api-key` header, never in the URL.
class GeminiClient {
  GeminiClient({
    http.Client? httpClient,
    this.baseUrl = 'https://generativelanguage.googleapis.com/v1beta',
    this.timeout = const Duration(seconds: 30),
  }) : _http = httpClient ?? http.Client();

  final http.Client _http;
  final String baseUrl;
  final Duration timeout;

  Map<String, String> _headers(String apiKey) => {
    'x-goog-api-key': apiKey,
    'Content-Type': 'application/json',
  };

  Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request.timeout(timeout);
    } on GeminiException {
      rethrow;
    } catch (e) {
      throw GeminiException('Network error: $e');
    }
  }

  /// Lists all models that support `generateContent`, following pages.
  Future<List<GeminiModel>> listModels(String apiKey) async {
    final models = <GeminiModel>[];
    String? pageToken;
    var pages = 0;
    do {
      final uri = Uri.parse(
        '$baseUrl/models',
      ).replace(queryParameters: {'pageSize': '1000', 'pageToken': ?pageToken});
      final response = await _send(_http.get(uri, headers: _headers(apiKey)));
      if (response.statusCode != 200) {
        throw GeminiException(
          errorMessageFromBody(response.body),
          statusCode: response.statusCode,
        );
      }
      final json = decodeJsonObject(response.body);
      models.addAll(parseModels(json));
      final next = json['nextPageToken'];
      pageToken = next is String && next.isNotEmpty ? next : null;
      pages++;
    } while (pageToken != null && pages < 20);
    models.sort((a, b) => a.id.compareTo(b.id));
    return models;
  }

  /// Sends a tiny text prompt to [model] and returns the reply text.
  Future<String> testModel(String apiKey, String model) async {
    final id = normalizeModelId(model);
    final uri = Uri.parse('$baseUrl/models/$id:generateContent');
    final body = jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': 'Reply with the single word OK.'},
          ],
        },
      ],
    });
    final response = await _send(
      _http.post(uri, headers: _headers(apiKey), body: body),
    );
    if (response.statusCode != 200) {
      throw GeminiException(
        errorMessageFromBody(response.body),
        statusCode: response.statusCode,
      );
    }
    return replyText(decodeJsonObject(response.body));
  }

  void close() => _http.close();
}

/// Joins the text parts of the first candidate in a generateContent reply.
String replyText(Map<String, dynamic> json) {
  final candidates = json['candidates'];
  if (candidates is List &&
      candidates.isNotEmpty &&
      candidates.first is Map<String, dynamic>) {
    final content = (candidates.first as Map<String, dynamic>)['content'];
    if (content is Map<String, dynamic> && content['parts'] is List) {
      final text = (content['parts'] as List)
          .whereType<Map<String, dynamic>>()
          .map((p) => p['text'])
          .whereType<String>()
          .join()
          .trim();
      if (text.isNotEmpty) return text;
    }
  }
  return '(empty reply)';
}
