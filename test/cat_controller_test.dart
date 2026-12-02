import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kototinder/src/cat_controller.dart';
import 'package:kototinder/src/cat_repository.dart';

import 'support/cat_fixtures.dart';

void main() {
  late ControlledRepository repository;
  late CatController controller;

  setUp(() {
    repository = ControlledRepository();
    controller = CatController(repository);
    addTearDown(controller.dispose);
  });

  Future<void> startWithCat() async {
    final start = controller.start();
    expect(repository.catRequests, hasLength(1));
    repository.catRequests.single.complete(catA);
    await start;
  }

  test(
    'T2 / waits for the first cat and recovers only after manual retry',
    () async {
      expect(controller.likes, 0);
      final start = controller.start();
      expect(controller.isLoadingCat, isTrue);
      expect(controller.cat, isNull);
      expect(controller.canActOnCat, isFalse);
      expect(repository.catRequests, hasLength(1));
      repository.catRequests.single.completeError(offline);
      await start;

      expect(controller.isLoadingCat, isFalse);
      expect(controller.cat, isNull);
      expect(controller.catError?.kind, CatFailureKind.network);
      expect(repository.catRequests, hasLength(1));

      final retry = controller.retryCat();
      expect(repository.catRequests, hasLength(2));
      expect(controller.isLoadingCat, isTrue);
      repository.catRequests.last.complete(catA);
      await retry;

      expect(controller.cat, catA);
      expect(controller.likes, 0);
      expect(controller.catError, isNull);
      expect(controller.canActOnCat, isTrue);
    },
  );

  test('T2 / repeated start cannot bypass a manual retry', () async {
    final start = controller.start();
    final repeatedStart = controller.start();
    expect(repository.catRequests, hasLength(1));
    repository.catRequests.single.completeError(offline);
    await Future.wait([start, repeatedStart]);

    await controller.start();
    expect(controller.catError?.kind, CatFailureKind.network);
    expect(repository.catRequests, hasLength(1));

    final retry = controller.retryCat();
    repository.catRequests.last.complete(catA);
    await retry;
    await controller.start();
    expect(controller.cat, catA);
    expect(repository.catRequests, hasLength(2));
  });

  for (final fails in [false, true]) {
    test(
      'T2 / ignores a late ${fails ? 'error' : 'success'} after disposal',
      () async {
        final detached = CatController(repository);
        var notifications = 0;
        detached.addListener(() => notifications++);
        final start = detached.start();
        detached.dispose();
        expect(repository.catRequests, hasLength(1));
        final request = repository.catRequests.single;
        if (fails) {
          request.completeError(offline);
        } else {
          request.complete(catA);
        }

        await start;
        expect(
          notifications,
          1,
          reason: 'Only the initial loading state was published',
        );
      },
    );
  }

  for (final likeFirst in [true, false]) {
    final firstAction = likeFirst ? 'like' : 'skip';
    test(
      'T3 / first $firstAction wins while button and gesture actions overlap',
      () async {
        await startWithCat();
        final first = likeFirst ? controller.like() : controller.skip();
        final duplicateLike = controller.like();
        final duplicateSkip = controller.skip();

        expect(controller.likes, likeFirst ? 1 : 0);
        expect(controller.canActOnCat, isFalse);
        expect(repository.catRequests, hasLength(2));

        repository.catRequests.last.complete(catB);
        await Future.wait([first, duplicateLike, duplicateSkip]);

        expect(controller.cat, catB);
        expect(controller.likes, likeFirst ? 1 : 0);
        expect(controller.canActOnCat, isTrue);
        expect(
          repository.catRequests,
          hasLength(2),
          reason: 'Ignored actions are never queued',
        );
      },
    );
  }

  test('T3 / publishes likes and the input lock together', () async {
    await startWithCat();
    final states = <(bool, bool, int)>[];
    controller.addListener(() {
      states.add((
        controller.isLoadingCat,
        controller.canActOnCat,
        controller.likes,
      ));
      if (states.length == 1) {
        unawaited(controller.like());
      }
    });

    final like = controller.like();
    expect(states, [(true, false, 1)]);
    expect(repository.catRequests, hasLength(2));
    repository.catRequests.last.complete(catB);
    await like;

    expect(states, [(true, false, 1), (false, true, 1)]);
    expect(controller.cat, catB);
  });

  test(
    'T4 / keeps the accepted like and ignores actions until retry succeeds',
    () async {
      await startWithCat();
      final like = controller.like();
      expect(repository.catRequests, hasLength(2));
      repository.catRequests.last.completeError(offline);
      await like;

      expect(controller.likes, 1);
      expect(controller.cat, catA);
      expect(controller.catError?.kind, CatFailureKind.network);
      expect(controller.canActOnCat, isFalse);
      await controller.like();
      await controller.skip();
      expect(repository.catRequests, hasLength(2));

      final retry = controller.retryCat();
      final duplicateRetry = controller.retryCat();
      expect(repository.catRequests, hasLength(3));
      repository.catRequests.last.complete(catB);
      await Future.wait([retry, duplicateRetry]);

      expect(controller.likes, 1);
      expect(controller.cat, catB);
      expect(controller.catError, isNull);
      expect(controller.canActOnCat, isTrue);
    },
  );
}
