import 'package:flutter/material.dart';

import 'cat_repository.dart';

final class BreedDetails extends StatelessWidget {
  const BreedDetails({
    super.key,
    required this.breed,
    this.photo,
    this.showAdditionalInfo = false,
  });

  final Breed breed;
  final Widget? photo;
  final bool showAdditionalInfo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final description = breed.description;
    final traits = {
      'Происхождение': breed.origin,
      'Темперамент': breed.temperament,
      'Продолжительность жизни': breed.lifeSpan,
      'Вес': breed.weight,
      if (showAdditionalInfo) ...breed.additionalInfo,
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
                if (photo case final image?)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: AspectRatio(aspectRatio: 4 / 3, child: image),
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
