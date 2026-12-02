import 'package:flutter/material.dart';

import 'cat_photo.dart';
import 'cat_repository.dart';

final class CatDetails extends StatelessWidget {
  const CatDetails({super.key, required this.cat, required this.image});

  final Cat cat;
  final Future<ImageProvider<Object>> image;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final breed = cat.breed;
    final description = breed.description;
    final traits = {
      'Происхождение': breed.origin,
      'Темперамент': breed.temperament,
      'Продолжительность жизни': breed.lifeSpan,
      'Вес': breed.weight,
    };

    return Scaffold(
      appBar: AppBar(title: Text(breed.name)),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: CatPhoto(image: image),
                  ),
                ),
                if (description != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(description, style: theme.textTheme.bodyLarge),
                  ),
                for (final MapEntry(key: label, value: value) in traits.entries)
                  if (value != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: theme.textTheme.labelLarge),
                          Text(value, style: theme.textTheme.bodyLarge),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
