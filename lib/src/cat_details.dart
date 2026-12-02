import 'package:flutter/material.dart';

import 'breed_details.dart';
import 'cat_photo.dart';
import 'cat_repository.dart';

final class CatDetails extends StatelessWidget {
  const CatDetails({super.key, required this.cat, required this.image});

  final Cat cat;
  final Future<ImageProvider<Object>> image;

  @override
  Widget build(BuildContext context) => BreedDetails(
    breed: cat.breed,
    photo: CatPhoto(image: image),
  );
}
