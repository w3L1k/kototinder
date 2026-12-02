import 'dart:async';

import 'package:flutter/material.dart';

typedef CatImageLoader = Future<ImageProvider<Object>> Function(Uri photo);

final class CatPhotoSource extends ChangeNotifier {
  CatPhotoSource(
    this.photo,
    this._loadImage, {
    this.timeout = const Duration(seconds: 10),
  }) {
    unawaited(_load());
  }

  final Uri photo;
  final CatImageLoader _loadImage;
  final Duration timeout;

  ImageProvider<Object>? _provider;
  ImageInfo? _frame;
  ImageStream? _stream;
  ImageStreamListener? _listener;
  Timer? _timer;
  bool _loading = false;
  bool _failed = false;
  bool _disposed = false;
  int _attempt = 0;

  ImageProvider<Object>? get provider => _provider;
  ImageInfo? get frame => _frame;
  bool get isLoading => _loading;
  bool get hasError => _failed;

  void retry() {
    if (_disposed || _loading || !_failed) return;
    unawaited(_load(evict: _provider));
  }

  bool _isCurrent(int attempt) => !_disposed && _attempt == attempt && !_failed;

  Future<void> _load({ImageProvider<Object>? evict}) async {
    final attempt = ++_attempt;
    _detachStream();
    _frame?.dispose();
    _frame = null;
    _provider = null;
    _failed = false;
    _loading = true;
    _timer?.cancel();
    _timer = Timer(timeout, () => _fail(attempt));
    notifyListeners();

    try {
      if (evict != null) await evict.evict();
      if (!_isCurrent(attempt)) return;
      final provider = await _loadImage(photo);
      if (!_isCurrent(attempt)) return;
      _provider = provider;
      final stream = provider.resolve(const ImageConfiguration());
      final listener = ImageStreamListener((frame, synchronousCall) {
        if (!_isCurrent(attempt)) {
          frame.dispose();
          return;
        }
        _timer?.cancel();
        _frame?.dispose();
        _frame = frame;
        _loading = false;
        notifyListeners();
      }, onError: (Object error, StackTrace? stackTrace) => _fail(attempt));
      _stream = stream;
      _listener = listener;
      stream.addListener(listener);
    } catch (error) {
      _fail(attempt);
    }
  }

  void _fail(int attempt) {
    if (!_isCurrent(attempt)) return;
    _timer?.cancel();
    _detachStream();
    _failed = true;
    _loading = false;
    notifyListeners();
  }

  void _detachStream() {
    final listener = _listener;
    if (listener != null) _stream?.removeListener(listener);
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _detachStream();
    _frame?.dispose();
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
      child: ListenableBuilder(
        listenable: source,
        builder: (context, child) {
          if (source.hasError) {
            return _PhotoUnavailable(onRetry: allowRetry ? source.retry : null);
          }
          final frame = source.frame;
          if (source.isLoading || frame == null) {
            return const Center(
              child: CircularProgressIndicator(semanticsLabel: 'Загрузка фото'),
            );
          }
          return RawImage(
            key: ObjectKey(source.provider),
            image: frame.image,
            scale: frame.scale,
            fit: BoxFit.cover,
          );
        },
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
