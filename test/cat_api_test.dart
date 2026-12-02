import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kototinder/src/cat_api.dart';
import 'package:kototinder/src/cat_repository.dart';

final baseUrl = Uri.parse('https://api.example.test/v1');
const fakeKey = 'test-key';
const catResponse =
    '[{"url":"https://images.example.test/cat.jpg","breeds":[{"name":"Сибирская"}]}]';

http.Response jsonResponse(String body, [int status = 200]) => http.Response(
  body,
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

CatApi apiWith(
  Future<http.Response> Function(http.Request) handler, {
  String key = fakeKey,
  Duration timeout = const Duration(seconds: 10),
  Uri? endpoint,
}) {
  final client = MockClient(handler);
  addTearDown(client.close);
  return CatApi(
    client: client,
    baseUrl: endpoint ?? baseUrl,
    apiKey: key,
    timeout: timeout,
  );
}

Matcher failure(CatFailureKind kind) =>
    isA<CatFailure>().having((error) => error.kind, 'kind', kind);

void main() {
  group('T1 / HTTP', () {
    test(
      'requests a cat with a breed and keeps the photo and breed together',
      () async {
        final requests = <http.Request>[];
        final api = apiWith((request) async {
          requests.add(request);
          return jsonResponse(catResponse);
        });

        final cat = await api.fetchCat();

        expect(requests, hasLength(1));
        expect(requests.single.method, 'GET');
        expect(requests.single.url.host, baseUrl.host);
        expect(requests.single.url.path, '/v1/images/search');
        expect(requests.single.url.queryParameters['has_breeds'], '1');
        expect(requests.single.url.queryParameters['include_breeds'], '1');
        expect(requests.single.headers['x-api-key'], fakeKey);
        expect(cat.photo.toString(), 'https://images.example.test/cat.jpg');
        expect(cat.breed.name, 'Сибирская');
        expect(cat.breed.description, isNull);
      },
    );

    test('loads the catalog through the configured base URL and key', () async {
      final requests = <http.Request>[];
      final api = apiWith((request) async {
        requests.add(request);
        return jsonResponse(
          '[{"name":"Сибирская","origin":"Россия","weight":{"metric":"4 - 8"}}]',
        );
      });

      final breeds = await api.fetchBreeds();

      expect(requests, hasLength(1));
      expect(requests.single.method, 'GET');
      expect(requests.single.url, baseUrl.replace(path: '/v1/breeds'));
      expect(requests.single.headers['x-api-key'], fakeKey);
      expect(breeds.single.name, 'Сибирская');
      expect(breeds.single.origin, 'Россия');
      expect(breeds.single.weight, '4 - 8');
    });

    const badResponses = {
      'empty body': '',
      'empty array': '[]',
      'malformed JSON': '[',
      'wrong JSON shape': '{}',
      'missing photo': '[{"breeds":[{"name":"Сибирская"}]}]',
      'blank photo': '[{"url":"  ","breeds":[{"name":"Сибирская"}]}]',
      'missing breeds': '[{"url":"https://images.example.test/cat.jpg"}]',
      'empty breeds':
          '[{"url":"https://images.example.test/cat.jpg","breeds":[]}]',
      'blank breed name': '[{"url":"https://images.example.test/cat.jpg","breeds":[{"name":"  "}]}]',
    };
    for (final entry in badResponses.entries) {
      test('rejects ${entry.key} as an invalid response', () async {
        final api = apiWith((_) async => jsonResponse(entry.value));
        await expectLater(
          api.fetchCat(),
          throwsA(failure(CatFailureKind.invalidResponse)),
        );
      });
    }

    test('rejects an empty breed catalog as an invalid response', () async {
      final api = apiWith((_) async => jsonResponse('[]'));
      await expectLater(
        api.fetchBreeds(),
        throwsA(failure(CatFailureKind.invalidResponse)),
      );
    });

    test(
      'identifies a server error without parsing the body as a cat',
      () async {
        final api = apiWith(
          (_) async => jsonResponse('service unavailable', 503),
        );
        await expectLater(
          api.fetchCat(),
          throwsA(failure(CatFailureKind.http)),
        );
      },
    );

    for (final status in [401, 403]) {
      test('identifies HTTP $status as authorization failure', () async {
        final api = apiWith((_) async => jsonResponse('invalid key', status));
        await expectLater(
          api.fetchBreeds(),
          throwsA(failure(CatFailureKind.unauthorized)),
        );
      });
    }

    test('reports missing catalog configuration without a real key', () async {
      final api = apiWith(
        (_) async => fail('Missing key must fail before HTTP'),
        key: '',
      );
      await expectLater(
        api.fetchBreeds(),
        throwsA(failure(CatFailureKind.missingKey)),
      );
    });

    test('rejects an HTTP endpoint before sending the key', () async {
      final api = apiWith(
        (_) async => fail('The key must only be sent over HTTPS'),
        endpoint: baseUrl.replace(scheme: 'http'),
      );
      await expectLater(
        api.fetchBreeds(),
        throwsA(failure(CatFailureKind.invalidConfiguration)),
      );
    });

    test('does not forward the key on a redirect', () async {
      final requests = <http.Request>[];
      final api = apiWith((request) async {
        requests.add(request);
        return http.Response(
          '',
          302,
          headers: {'location': 'https://other.example.test/'},
        );
      });

      await expectLater(
        api.fetchBreeds(),
        throwsA(failure(CatFailureKind.http)),
      );
      expect(requests.single.followRedirects, isFalse);
    });

    test('maps an offline client failure to a network error', () async {
      final api = apiWith((_) async => throw http.ClientException('offline'));
      await expectLater(
        api.fetchCat(),
        throwsA(failure(CatFailureKind.network)),
      );
    });

    test('fails a stalled request at the injected timeout', () {
      fakeAsync((clock) {
        const deadline = Duration(milliseconds: 100);
        final response = Completer<http.Response>();
        final api = apiWith((_) => response.future, timeout: deadline);
        final outcomes = <Object>[];
        unawaited(
          api.fetchCat().then<void>(
            outcomes.add,
            onError: (Object error) {
              outcomes.add(error);
            },
          ),
        );

        clock.elapse(const Duration(milliseconds: 99));
        expect(outcomes, isEmpty);
        clock.elapse(const Duration(milliseconds: 1));
        expect(outcomes, [failure(CatFailureKind.timeout)]);
      });
    });
  });
}
