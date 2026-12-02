import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kototinder/src/cat_app.dart';
import 'package:kototinder/src/cat_repository.dart';

import 'support/cat_fixtures.dart';

Finder keyed(String name) => find.byKey(ValueKey(name));

final card = keyed('cat_card');
final breedName = keyed('cat_breed_name');
final like = keyed('like_button');
final skip = keyed('dislike_button');
final counter = keyed('like_counter');
final catalog = keyed('breeds_tab');
final feed = keyed('cats_tab');
final retry = keyed('retry_button');

const pixelPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4v6ABAATBAiA5f0HNAAAAAElFTkSuQmCC';

// Separate provider identities let the tests distinguish the two photos.
final catAPhoto = MemoryImage(base64Decode(pixelPng));
final catBPhoto = MemoryImage(base64Decode(pixelPng));

final class Harness {
  final repository = ControlledRepository();
  final images = <Uri, List<Completer<ImageProvider<Object>>>>{};

  Future<ImageProvider<Object>> loadImage(Uri photo) {
    final request = Completer<ImageProvider<Object>>();
    images.putIfAbsent(photo, () => []).add(request);
    return request.future;
  }

  Future<void> start(WidgetTester tester, {bool photoFails = false}) async {
    await tester.pumpWidget(
      CatApp(repository: repository, loadImage: loadImage),
    );
    await tester.pump();
    expect(
      repository.catRequests,
      hasLength(1),
      reason: 'Opening the app fetches the first cat',
    );
    await showCat(tester, catA, photoFails: photoFails);
  }

  Future<void> showCat(
    WidgetTester tester,
    Cat cat, {
    bool photoFails = false,
  }) async {
    repository.catRequests.last.complete(cat);
    await tester.pump();
    final requests = images[cat.photo];
    expect(
      requests,
      hasLength(1),
      reason: 'The card loads the photo for the returned cat',
    );
    if (photoFails) {
      requests!.single.completeError(
        StateError('private image decoder details'),
      );
    } else {
      requests!.single.complete(
        cat.photo == catA.photo ? catAPhoto : catBPhoto,
      );
    }
    await finishTransition(tester);
  }

  Future<void> switchTab(WidgetTester tester, Finder tab) async {
    await tester.tap(tab);
    await finishTransition(tester);
  }
}

Future<void> finishTransition(WidgetTester tester) async {
  await tester.pump();
  // Image decoding runs on the engine outside the test's fake clock.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 10)),
  );
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

void expectCount(WidgetTester tester, int count) {
  expect(counter, findsOneWidget);
  final counterText = tester
      .widgetList<Text>(
        find.descendant(
          of: counter,
          matching: find.byType(Text),
          matchRoot: true,
        ),
      )
      .map((text) => text.data ?? text.textSpan?.toPlainText() ?? '')
      .join(' ');
  expect(counterText, contains(RegExp('(?<![0-9])$count(?![0-9])')));
}

void expectBreedName(String name) {
  expect(
    find.descendant(of: breedName, matching: find.text(name), matchRoot: true),
    findsOneWidget,
  );
}

Finder imageWith(ImageProvider<Object> provider) => find.byWidgetPredicate(
  (widget) =>
      widget is RawImage &&
      widget.key == ObjectKey(provider) &&
      widget.image != null &&
      widget.image!.width > 0 &&
      widget.image!.height > 0,
);

void main() {
  group('T5 / feed gestures and details', () {
    testWidgets('exposes feed controls at a narrow viewport', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final app = Harness();
      await app.start(tester);

      for (final (element, identifier) in [
        (card, 'cat_card'),
        (breedName, 'cat_breed_name'),
        (counter, 'like_counter'),
        (skip, 'dislike_button'),
        (like, 'like_button'),
      ]) {
        expect(element.hitTestable(), findsOneWidget);
        expect(
          tester.getSemantics(element).getSemanticsData().identifier,
          identifier,
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'a failed feed transition keeps the card and offers manual retry',
      (tester) async {
        final app = Harness();
        await app.start(tester);
        await tester.tap(like);
        await tester.pump();
        app.repository.catRequests.last.completeError(offline);
        await finishTransition(tester);

        expectBreedName(breedA.name);
        expectCount(tester, 1);
        expect(retry, findsOneWidget);
        await tester.tap(skip);
        await tester.tap(card);
        await tester.pump();
        expect(app.repository.catRequests, hasLength(2));
        expect(find.text(breedA.description!), findsNothing);

        await tester.tap(retry);
        await tester.pump();
        expect(app.repository.catRequests, hasLength(3));
        await app.showCat(tester, catB);
        expectBreedName(breedB.name);
        expectCount(tester, 1);
        expect(retry, findsNothing);
      },
    );

    for (final (label, positive, gesture) in [
      ('like button', true, false),
      ('skip button', false, false),
      ('right swipe', true, true),
      ('left swipe', false, true),
    ]) {
      testWidgets('$label requests one new cat and applies the correct count', (
        tester,
      ) async {
        final app = Harness();
        await app.start(tester);
        expectCount(tester, 0);
        if (gesture) {
          final dx = tester.getSize(card).width * (positive ? .31 : -.31);
          await tester.timedDrag(
            card,
            Offset(dx, 0),
            const Duration(milliseconds: 450),
          );
        } else {
          await tester.tap(positive ? like : skip);
        }
        await tester.pump();

        expect(app.repository.catRequests, hasLength(2));
        expectCount(tester, positive ? 1 : 0);
        await app.showCat(tester, catB);
        expectBreedName(breedB.name);
      });
    }

    testWidgets(
      'a swipe below 30 percent and a vertical drag return the card',
      (tester) async {
        final app = Harness();
        await app.start(tester);
        final original = tester.getCenter(card);
        final width = tester.getSize(card).width;

        for (final delta in [Offset(width * .29, 0), const Offset(0, -120)]) {
          await tester.timedDrag(
            card,
            delta,
            const Duration(milliseconds: 450),
          );
          await finishTransition(tester);
          expect((tester.getCenter(card) - original).distance, lessThan(.5));
          expect(app.repository.catRequests, hasLength(1));
          expectCount(tester, 0);
        }
      },
    );

    testWidgets(
      'overlapping input is ignored and Back restores the same cat and count',
      (tester) async {
        final app = Harness();
        await app.start(tester);
        await tester.tap(like);
        await tester.tap(like);
        await tester.drag(card, Offset(tester.getSize(card).width * .5, 0));
        await tester.tap(card);
        await finishTransition(tester);

        expect(app.repository.catRequests, hasLength(2));
        expect(app.images[catA.photo], hasLength(1));
        expectBreedName(breedA.name);
        expect(find.text(breedA.description!), findsNothing);
        expectCount(tester, 1);

        await app.showCat(tester, catB);
        expectBreedName(breedB.name);
        expect(
          find.descendant(of: card, matching: imageWith(catBPhoto)),
          findsOneWidget,
        );

        await tester.tap(card);
        await finishTransition(tester);
        for (final request in app.images[catB.photo]!) {
          if (!request.isCompleted) request.complete(catBPhoto);
        }
        await finishTransition(tester);
        expect(find.text(breedB.name), findsWidgets);
        expect(find.text(breedB.origin!), findsOneWidget);
        expect(imageWith(catBPhoto), findsOneWidget);
        expect(imageWith(catAPhoto), findsNothing);
        expect(app.images.keys, containsAll([catA.photo, catB.photo]));
        await tester.pageBack();
        await finishTransition(tester);
        expectBreedName(breedB.name);
        expectCount(tester, 1);
        expect(app.repository.catRequests, hasLength(2));
      },
    );
  });

  group('T6 / breed catalog', () {
    testWidgets(
      'keeps a pending catalog request across tab changes at 320 px',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 568));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final app = Harness();
        await app.start(tester);
        await app.switchTab(tester, catalog);
        expect(
          tester.getSemantics(catalog).getSemanticsData().identifier,
          'breeds_tab',
        );
        expect(app.repository.breedRequests, hasLength(1));
        await app.switchTab(tester, feed);
        await app.switchTab(tester, catalog);
        expect(app.repository.breedRequests, hasLength(1));
        app.repository.breedRequests.single.complete([breedB]);
        await finishTransition(tester);
        await tester.tap(find.text(breedB.name));
        await finishTransition(tester);
        expect(find.text(breedB.origin!), findsOneWidget);
        expect(find.text('Вес'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'loads once, displays breed details and keeps catalog after a feed error',
      (tester) async {
        final app = Harness();
        await app.start(tester);
        expect(app.repository.breedRequests, isEmpty);
        await app.switchTab(tester, catalog);
        expect(app.repository.breedRequests, hasLength(1));
        app.repository.breedRequests.single.complete([breedA, breedB]);
        await finishTransition(tester);

        await tester.tap(find.text(breedA.name));
        await finishTransition(tester);
        for (final field in [
          breedA.description,
          breedA.origin,
          breedA.temperament,
          breedA.lifeSpan,
          breedA.weight,
        ]) {
          expect(find.textContaining(field!), findsOneWidget);
        }
        await tester.pageBack();
        await finishTransition(tester);

        await app.switchTab(tester, feed);
        await tester.tap(skip);
        await tester.pump();
        app.repository.catRequests.last.completeError(offline);
        await finishTransition(tester);
        expect(retry, findsOneWidget);

        await app.switchTab(tester, catalog);
        expect(find.text(breedA.name), findsOneWidget);
        expect(find.text(breedB.name), findsOneWidget);
        expect(app.repository.breedRequests, hasLength(1));
        expect(retry, findsNothing);
      },
    );

    testWidgets('catalog failure stays visible until manually retried', (
      tester,
    ) async {
      final app = Harness();
      await app.start(tester);
      await app.switchTab(tester, catalog);
      expect(app.repository.breedRequests, hasLength(1));
      app.repository.breedRequests.single.completeError(offline);
      await finishTransition(tester);
      expect(retry, findsOneWidget);

      await app.switchTab(tester, feed);
      await app.switchTab(tester, catalog);
      expect(app.repository.breedRequests, hasLength(1));

      await tester.tap(retry);
      await tester.pump();
      expect(app.repository.breedRequests, hasLength(2));
      app.repository.breedRequests.last.complete([breedA]);
      await finishTransition(tester);
      expect(find.text(breedA.name), findsOneWidget);
      expect(retry, findsNothing);
    });
  });

  group('T7 / photo retry', () {
    testWidgets(
      'a decoder failure retries the same image provider after cache eviction',
      (tester) async {
        final app = Harness();
        await tester.pumpWidget(
          CatApp(repository: app.repository, loadImage: app.loadImage),
        );
        app.repository.catRequests.single.complete(catA);
        await tester.pump();
        final bytes = Uint8List.fromList(base64Decode(pixelPng));
        bytes[0] = 0;
        final provider = MemoryImage(bytes);
        app.images[catA.photo]!.single.complete(provider);
        await tester.runAsync(() async {
          await precacheImage(
            provider,
            tester.element(card),
            onError: (error, stack) {},
          );
        });
        await finishTransition(tester);
        expect(retry, findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(retry);
        await tester.pump();
        await tester.runAsync(() async => Future<void>.delayed(Duration.zero));
        await tester.pump();
        expect(app.images[catA.photo], hasLength(2));
        bytes[0] = 137;
        app.images[catA.photo]!.last.complete(provider);
        await finishTransition(tester);
        expect(imageWith(provider), findsOneWidget);
        expect(retry, findsNothing);
        expect(app.repository.catRequests, hasLength(1));
      },
    );

    testWidgets('retry in details also repairs the feed photo on Back', (
      tester,
    ) async {
      final app = Harness();
      await app.start(tester, photoFails: true);
      await tester.tap(breedName);
      await finishTransition(tester);
      expect(retry, findsOneWidget);
      await tester.tap(retry);
      await tester.pump();
      expect(app.images[catA.photo], hasLength(2));
      app.images[catA.photo]!.last.complete(catAPhoto);
      await finishTransition(tester);
      expect(imageWith(catAPhoto), findsOneWidget);
      await tester.pageBack();
      await finishTransition(tester);
      expect(imageWith(catAPhoto), findsOneWidget);
      expect(retry, findsNothing);
      expectCount(tester, 0);
      expect(app.repository.catRequests, hasLength(1));
    });

    testWidgets(
      'retries the same photo and leaves cat, count and actions intact',
      (tester) async {
        final app = Harness();
        await app.start(tester, photoFails: true);
        expect(card, findsOneWidget);
        expectBreedName(breedA.name);
        expect(
          find.descendant(of: card, matching: imageWith(catAPhoto)),
          findsNothing,
        );
        expect(
          find.textContaining('private image decoder details'),
          findsNothing,
        );
        expect(retry, findsOneWidget);
        expectCount(tester, 0);

        await tester.tap(retry);
        await tester.tap(retry);
        await tester.pump();
        expect(app.repository.catRequests, hasLength(1));
        expect(app.images[catA.photo], hasLength(2));
        expectCount(tester, 0);
        expectBreedName(breedA.name);
        app.images[catA.photo]!.last.complete(catAPhoto);
        await finishTransition(tester);
        expect(
          find.descendant(of: card, matching: imageWith(catAPhoto)),
          findsOneWidget,
        );
        expect(retry, findsNothing);
      },
    );

    testWidgets('transition error takes priority over photo retry', (
      tester,
    ) async {
      final app = Harness();
      await app.start(tester, photoFails: true);
      await tester.tap(like);
      await tester.pump();
      expect(app.repository.catRequests, hasLength(2));
      expectCount(tester, 1);
      app.repository.catRequests.last.completeError(offline);
      await finishTransition(tester);

      expectBreedName(breedA.name);
      expect(retry, findsOneWidget);
      await tester.tap(retry);
      await tester.pump();
      expect(app.repository.catRequests, hasLength(3));
      expect(app.images[catA.photo], hasLength(1));
      await app.showCat(tester, catB);
      expectBreedName(breedB.name);
      expectCount(tester, 1);
    });
  });

  group('T8 / leaving during a request', () {
    for (final fails in [false, true]) {
      testWidgets('keeps a late ${fails ? 'error' : 'success'} in the feed', (
        tester,
      ) async {
        final app = Harness();
        await app.start(tester);
        await tester.tap(like);
        await tester.pump();
        expect(app.repository.catRequests, hasLength(2));

        await app.switchTab(tester, catalog);
        app.repository.breedRequests.single.complete([breedA]);
        await finishTransition(tester);
        if (fails) {
          app.repository.catRequests.last.completeError(offline);
        } else {
          app.repository.catRequests.last.complete(catB);
        }
        await finishTransition(tester);
        expect(retry, findsNothing);
        expect(find.byType(SnackBar), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);

        await app.switchTab(tester, feed);
        if (!fails) {
          expect(app.images[catB.photo], hasLength(1));
          app.images[catB.photo]!.single.complete(catBPhoto);
          await finishTransition(tester);
        }
        expectBreedName(fails ? breedA.name : breedB.name);
        expectCount(tester, 1);
        expect(retry, fails ? findsOneWidget : findsNothing);
        expect(app.repository.catRequests, hasLength(2));
      });
    }

    testWidgets('disposing the app during a pending request is safe', (
      tester,
    ) async {
      final app = Harness();
      await app.start(tester);
      await tester.tap(like);
      await tester.pump();
      expect(app.repository.catRequests, hasLength(2));
      await tester.pumpWidget(const SizedBox.shrink());
      app.repository.catRequests.last.completeError(offline);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}
