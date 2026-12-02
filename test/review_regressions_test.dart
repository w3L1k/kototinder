import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kototinder/main.dart' as app;
import 'package:kototinder/src/cat_api.dart';
import 'package:kototinder/src/cat_app.dart';

import 'cat_app_test.dart'
    show Harness, breedName, catAPhoto, catalog, finishTransition, retry;
import 'support/cat_fixtures.dart';

const invalidEndpoint = 'https://[broken';

final class ReviewPhotoClient extends Fake implements HttpClient {
  ReviewPhotoClient(this.respond);

  final Future<HttpClientRequest> Function() respond;
  final requests = <Uri>[];

  @override
  Future<HttpClientRequest> getUrl(Uri url) {
    requests.add(url);
    return respond();
  }
}

Future<void> showNetworkPhoto(WidgetTester tester, HttpClient client) async {
  debugNetworkImageHttpClientProvider = () => client;
  final repository = ControlledRepository();
  await tester.pumpWidget(
    CatApp(
      repository: repository,
      loadImage: (photo) async => NetworkImage(photo.toString()),
    ),
  );
  repository.catRequests.single.complete(catA);
  await finishTransition(tester);
}

void main() {
  testWidgets('a malformed configured endpoint shows a startup error', (
    tester,
  ) async {
    app.main();
    await tester.pump();
    expect(find.text('Проверьте HTTPS-адрес TheCatAPI.'), findsOneWidget);
  }, skip: const String.fromEnvironment('CAT_API_BASE_URL') != invalidEndpoint);

  testWidgets('opening details after an image failure does not retry the CDN', (
    tester,
  ) async {
    final client = ReviewPhotoClient(
      () async => throw const SocketException('image server unavailable'),
    );
    try {
      await showNetworkPhoto(tester, client);
      expect(retry, findsOneWidget);
      expect(client.requests, [catA.photo]);

      await tester.tap(breedName);
      await finishTransition(tester);
      expect(retry, findsOneWidget);
      expect(client.requests, [catA.photo]);
    } finally {
      debugNetworkImageHttpClientProvider = null;
    }
  });

  testWidgets('a stalled image shows progress and then allows retry', (
    tester,
  ) async {
    final noResponse = Completer<HttpClientRequest>();
    final client = ReviewPhotoClient(() => noResponse.future);
    try {
      await showNetworkPhoto(tester, client);
      expect(client.requests, [catA.photo]);
      final loadingWhilePending = find
          .bySemanticsLabel('Загрузка фото')
          .evaluate()
          .isNotEmpty;

      await tester.pump(const Duration(seconds: 11));
      await tester.pump();
      expect(
        (loadingWhilePending, retry.evaluate().isNotEmpty),
        (true, true),
        reason: 'Show progress while waiting and a retry after the deadline.',
      );
    } finally {
      debugNetworkImageHttpClientProvider = null;
    }
  });

  testWidgets('cat details show the breed history when supplied by the API', (
    tester,
  ) async {
    const history = 'Developed in Great Britain in the 1860s.';
    final api = CatApi(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode([
            {
              'url': catA.photo.toString(),
              'breeds': [
                {'name': 'Abyssinian', 'origin': 'Egypt', 'history': history},
              ],
            },
          ]),
          200,
        ),
      ),
      baseUrl: Uri.parse('https://api.example.test/v1'),
      apiKey: 'fixture-key',
    );
    await tester.pumpWidget(
      CatApp(repository: api, loadImage: (_) async => catAPhoto),
    );
    await finishTransition(tester);
    await tester.tap(breedName);
    await finishTransition(tester);
    expect(find.text('Egypt'), findsOneWidget);
    expect(find.text(history, skipOffstage: false), findsOneWidget);
  });

  testWidgets('breed tab identifier has the semantic tap action', (
    tester,
  ) async {
    final harness = Harness();
    await harness.start(tester);
    final node = tester.getSemantics(catalog).getSemanticsData();
    expect(node.identifier, 'breeds_tab');
    expect(node.hasAction(SemanticsAction.tap), isTrue);
  });
}
