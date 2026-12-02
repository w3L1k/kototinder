import 'package:flutter/material.dart';

typedef CatImageLoader = Future<ImageProvider<Object>> Function(Uri photo);

final class CatPhotoSource
    extends ValueNotifier<Future<ImageProvider<Object>>> {
  CatPhotoSource(this.photo, this._loadImage)
    : super(Future.sync(() => _loadImage(photo)));

  final Uri photo;
  final CatImageLoader _loadImage;
  bool _retrying = false;
  bool _disposed = false;

  void retry() {
    if (_retrying || _disposed) return;
    _retrying = true;
    value = _reload(value);
  }

  Future<ImageProvider<Object>> _reload(
    Future<ImageProvider<Object>> previous,
  ) async {
    try {
      // A loader failure has no provider to evict. A decode failure does.
      final provider = await previous.then<ImageProvider<Object>?>(
        (provider) => provider,
        onError: (Object error) => null,
      );
      if (provider != null) await provider.evict();
      return await _loadImage(photo);
    } finally {
      _retrying = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

final class CatPhoto extends StatelessWidget {
  const CatPhoto({super.key, required this.source, this.allowRetry = true});

  final CatPhotoSource source;
  final bool allowRetry;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: ValueListenableBuilder<Future<ImageProvider<Object>>>(
        valueListenable: source,
        builder: (context, image, child) =>
            FutureBuilder<ImageProvider<Object>>(
              future: image,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Загрузка фото',
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return _PhotoUnavailable(
                    onRetry: allowRetry ? source.retry : null,
                  );
                }
                final provider = snapshot.data;
                if (provider == null) {
                  return const Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Загрузка фото',
                    ),
                  );
                }
                return Image(
                  key: ObjectKey(image),
                  image: provider,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: (context, error, stackTrace) =>
                      _PhotoUnavailable(
                        onRetry: allowRetry ? source.retry : null,
                      ),
                );
              },
            ),
      ),
    );
  }
}

final class _PhotoUnavailable extends StatelessWidget {
  const _PhotoUnavailable({required this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.image_not_supported_outlined,
            semanticLabel: 'Фото недоступно',
          ),
          if (onRetry != null)
            Semantics(
              key: const ValueKey('retry_button'),
              identifier: 'retry_button',
              child: TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Повторить фото'),
              ),
            ),
        ],
      ),
    );
  }
}
