import 'package:flutter/material.dart';

import 'breed_details.dart';
import 'cat_photo.dart';
import 'cat_repository.dart';

final class CatDetails extends StatelessWidget {
  const CatDetails({super.key, required this.cat, required this.source});

  final Cat cat;
  final CatPhotoSource source;

  @override
  Widget build(BuildContext context) => BreedDetails(
    breed: cat.breed,
    photo: CatPhoto(source: source),
    showAdditionalInfo: true,
  );
}
