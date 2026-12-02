import 'package:flutter/material.dart';

import 'cat_repository.dart';

typedef CatImageLoader = Future<ImageProvider<Object>> Function(Uri photo);

final class CatApp extends StatelessWidget {
  const CatApp({super.key, required this.repository, required this.loadImage});

  final CatRepository repository;
  final CatImageLoader loadImage;

  // Compilable widget entry point for the red phase. T5–T8 supply the UI.
  @override
  Widget build(BuildContext context) => const MaterialApp(home: Scaffold());
}
