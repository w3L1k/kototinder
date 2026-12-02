import 'dart:async';
import 'dart:convert';
import 'dart:io' show IOException;

import 'package:http/http.dart' as http;

import 'cat_repository.dart';

final class CatApi implements CatRepository {
  CatApi({
    required this._client,
    required this._baseUrl,
    required String apiKey,
    this._timeout = const Duration(seconds: 10),
  }) : _apiKey = apiKey.trim();

  final http.Client _client;
  final Uri _baseUrl;
  final String _apiKey;
  final Duration _timeout;

  @override
  Future<Cat> fetchCat() async {
    final results = await _getList(
      ['images', 'search'],
      query: {'has_breeds': '1', 'include_breeds': '1'},
    );
    final image = _object(results.first);
    final rawPhoto = _nonBlank(image['url']);
    final photo = rawPhoto == null ? null : Uri.tryParse(rawPhoto);
    if (photo == null || !_isHttps(photo)) {
      throw const CatFailure(CatFailureKind.invalidResponse);
    }

    final breeds = _nonEmptyList(image['breeds']);
    return Cat(photo: photo, breed: _parseBreed(breeds.first));
  }

  @override
  Future<List<Breed>> fetchBreeds() async {
    if (_apiKey.isEmpty) {
      throw const CatFailure(CatFailureKind.missingKey);
    }

    final results = await _getList(['breeds']);
    return results.map(_parseBreed).toList(growable: false);
  }

  Future<List<Object?>> _getList(
    List<String> route, {
    Map<String, String>? query,
  }) async {
    if (!_isHttps(_baseUrl)) {
      throw const CatFailure(CatFailureKind.invalidConfiguration);
    }

    final prefix = _baseUrl.pathSegments;
    final path = prefix.isNotEmpty && prefix.last.isEmpty
        ? prefix.take(prefix.length - 1)
        : prefix;
    final uri = Uri(
      scheme: _baseUrl.scheme,
      host: _baseUrl.host,
      port: _baseUrl.hasPort ? _baseUrl.port : null,
      pathSegments: [...path, ...route],
      queryParameters: query,
    );
    final request = http.Request('GET', uri)
      ..followRedirects = false
      ..headers['accept'] = 'application/json';
    if (_apiKey.isNotEmpty) {
      request.headers['x-api-key'] = _apiKey;
    }

    final response = await _send(request);
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw CatFailure(
        _apiKey.isEmpty
            ? CatFailureKind.missingKey
            : CatFailureKind.unauthorized,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const CatFailure(CatFailureKind.http);
    }

    try {
      return _nonEmptyList(jsonDecode(utf8.decode(response.bodyBytes)));
    } on FormatException {
      throw const CatFailure(CatFailureKind.invalidResponse);
    }
  }

  Future<http.Response> _send(http.Request request) async {
    try {
      return await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(_timeout);
    } on TimeoutException {
      throw const CatFailure(CatFailureKind.timeout);
    } on http.ClientException {
      throw const CatFailure(CatFailureKind.network);
    } on IOException {
      throw const CatFailure(CatFailureKind.network);
    }
  }

  static Breed _parseBreed(Object? value) {
    final breed = _object(value);
    final name = _nonBlank(breed['name']);
    if (name == null) {
      throw const CatFailure(CatFailureKind.invalidResponse);
    }

    final weight = breed['weight'];
    const additionalFields = {
      'history': 'История породы',
      'alt_names': 'Другие названия',
      'breed_group': 'Группа пород',
      'bred_for': 'Назначение',
      'perfect_for': 'Подходит для',
    };
    return Breed(
      name: name,
      description: _nonBlank(breed['description']),
      origin: _nonBlank(breed['origin']),
      temperament: _nonBlank(breed['temperament']),
      lifeSpan: _nonBlank(breed['life_span']),
      weight: weight is Map<String, Object?>
          ? _nonBlank(weight['metric'])
          : null,
      additionalInfo: Map.unmodifiable({
        for (final entry in additionalFields.entries)
          entry.value: ?_nonBlank(breed[entry.key]),
      }),
    );
  }

  static bool _isHttps(Uri uri) =>
      uri.scheme == 'https' && uri.host.isNotEmpty && uri.userInfo.isEmpty;

  static Map<String, Object?> _object(Object? value) {
    if (value is Map<String, Object?>) return value;
    throw const CatFailure(CatFailureKind.invalidResponse);
  }

  static List<Object?> _nonEmptyList(Object? value) {
    if (value is List<Object?> && value.isNotEmpty) return value;
    throw const CatFailure(CatFailureKind.invalidResponse);
  }

  static String? _nonBlank(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
