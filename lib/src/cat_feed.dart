import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'cat_controller.dart';
import 'cat_details.dart';
import 'cat_photo.dart';
import 'cat_repository.dart';

final class CatFeed extends StatelessWidget {
  const CatFeed({super.key, required this.controller, required this.loadImage});

  final CatController controller;
  final CatImageLoader loadImage;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final cat = controller.cat;
        final error = controller.catError;
        final busy = controller.isLoadingCat;
        final enabled = controller.canActOnCat;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Кототиндер'),
            actions: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 16),
                child: Semantics(
                  key: const ValueKey('like_counter'),
                  identifier: 'like_counter',
                  label: 'Лайки',
                  child: Chip(
                    avatar: const Icon(Icons.favorite_rounded, size: 18),
                    label: Text('${controller.likes}'),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: cat != null
                            ? _CatCard(
                                key: ObjectKey(cat),
                                cat: cat,
                                loadImage: loadImage,
                                enabled: enabled,
                                canOpenDetails: () => controller.canActOnCat,
                                onSwipe: (right) => unawaited(
                                  right ? controller.like() : controller.skip(),
                                ),
                              )
                            : Center(
                                child: error == null
                                    ? const CircularProgressIndicator(
                                        semanticsLabel: 'Загрузка кота',
                                      )
                                    : Text(
                                        _failureMessage(error),
                                        textAlign: TextAlign.center,
                                      ),
                              ),
                      ),
                      if (busy && cat != null)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: LinearProgressIndicator(
                            semanticsLabel: 'Загрузка следующего кота',
                          ),
                        ),
                      if (error != null) ...[
                        if (cat != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              _failureMessage(error),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        Semantics(
                          key: const ValueKey('retry_button'),
                          identifier: 'retry_button',
                          child: TextButton.icon(
                            onPressed: () => unawaited(controller.retryCat()),
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Повторить'),
                          ),
                        ),
                      ],
                      if (cat != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Semantics(
                                  key: const ValueKey('dislike_button'),
                                  identifier: 'dislike_button',
                                  child: OutlinedButton.icon(
                                    onPressed: enabled
                                        ? () => unawaited(controller.skip())
                                        : null,
                                    icon: const Icon(Icons.close_rounded),
                                    label: const Text('Пропустить'),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Semantics(
                                  key: const ValueKey('like_button'),
                                  identifier: 'like_button',
                                  child: FilledButton.icon(
                                    onPressed: enabled
                                        ? () => unawaited(controller.like())
                                        : null,
                                    icon: const Icon(Icons.favorite_rounded),
                                    label: const Text('Лайк'),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _failureMessage(CatFailure failure) => switch (failure.kind) {
    CatFailureKind.network => 'Нет связи с сервером. Проверьте подключение.',
    CatFailureKind.timeout => 'Сервер отвечает слишком долго.',
    CatFailureKind.missingKey => 'Добавьте ключ TheCatAPI для загрузки.',
    CatFailureKind.unauthorized => 'TheCatAPI не принял ключ доступа.',
    CatFailureKind.invalidConfiguration => 'Проверьте HTTPS-адрес TheCatAPI.',
    CatFailureKind.invalidResponse =>
      'Сервер не прислал данные кота с породой.',
    CatFailureKind.http => 'Сервер не смог загрузить кота.',
  };
}

final class _CatCard extends StatefulWidget {
  const _CatCard({
    super.key,
    required this.cat,
    required this.loadImage,
    required this.enabled,
    required this.canOpenDetails,
    required this.onSwipe,
  });

  final Cat cat;
  final CatImageLoader loadImage;
  final bool enabled;
  final bool Function() canOpenDetails;
  final ValueChanged<bool> onSwipe;

  @override
  State<_CatCard> createState() => _CatCardState();
}

final class _CatCardState extends State<_CatCard> {
  late final CatPhotoSource _image;
  double _dragOffset = 0;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _image = CatPhotoSource(widget.cat.photo, widget.loadImage);
  }

  @override
  void dispose() {
    _image.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _CatCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _dragging = false;
      _dragOffset = 0;
    }
  }

  void _openDetails() {
    if (!widget.canOpenDetails() || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final cat = widget.cat;
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => CatDetails(cat: cat, source: _image),
        ),
      ),
    );
  }

  void _resetDrag() {
    setState(() {
      _dragging = false;
      _dragOffset = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return AnimatedSlide(
          offset: Offset(_dragOffset / width, 0),
          duration: _dragging
              ? Duration.zero
              : const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: Semantics(
            key: const ValueKey('cat_card'),
            identifier: 'cat_card',
            button: true,
            enabled: widget.enabled,
            onTap: widget.enabled ? _openDetails : null,
            child: GestureDetector(
              excludeFromSemantics: true,
              dragStartBehavior: DragStartBehavior.down,
              onTap: widget.enabled ? _openDetails : null,
              onHorizontalDragStart: widget.enabled
                  ? (_) => setState(() => _dragging = true)
                  : null,
              onHorizontalDragUpdate: widget.enabled
                  ? (details) => setState(() {
                      _dragOffset += details.primaryDelta ?? 0;
                    })
                  : null,
              onHorizontalDragEnd: widget.enabled
                  ? (_) {
                      final displacement = _dragOffset;
                      _resetDrag();
                      if (displacement.abs() >= width * .30) {
                        widget.onSwipe(displacement > 0);
                      }
                    }
                  : null,
              onHorizontalDragCancel: widget.enabled ? _resetDrag : null,
              child: Card(
                clipBehavior: Clip.antiAlias,
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: CatPhoto(
                        source: _image,
                        allowRetry: widget.enabled,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Semantics(
                        key: const ValueKey('cat_breed_name'),
                        identifier: 'cat_breed_name',
                        child: Text(
                          widget.cat.breed.name,
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
