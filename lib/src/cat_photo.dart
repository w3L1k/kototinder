import 'package:flutter/material.dart';

typedef CatImageLoader = Future<ImageProvider<Object>> Function(Uri photo);

final class CatPhoto extends StatelessWidget {
  const CatPhoto({super.key, required this.image});

  final Future<ImageProvider<Object>> image;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: FutureBuilder<ImageProvider<Object>>(
        future: image,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const _PhotoUnavailable();
          final provider = snapshot.data;
          if (provider == null) {
            return const Center(
              child: CircularProgressIndicator(semanticsLabel: 'Загрузка фото'),
            );
          }
          return Image(
            image: provider,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            errorBuilder: (context, error, stackTrace) =>
                const _PhotoUnavailable(),
          );
        },
      ),
    );
  }
}

final class _PhotoUnavailable extends StatelessWidget {
  const _PhotoUnavailable();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        semanticLabel: 'Фото недоступно',
      ),
    );
  }
}
