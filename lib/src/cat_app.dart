import 'dart:async';

import 'package:flutter/material.dart';

import 'cat_controller.dart';
import 'cat_feed.dart';
import 'cat_photo.dart';
import 'cat_repository.dart';

export 'cat_photo.dart' show CatImageLoader;

final class CatApp extends StatefulWidget {
  const CatApp({super.key, required this.repository, required this.loadImage});

  final CatRepository repository;
  final CatImageLoader loadImage;

  @override
  State<CatApp> createState() => _CatAppState();
}

final class _CatAppState extends State<CatApp> {
  late final CatController _controller;

  @override
  void initState() {
    super.initState();
    _controller = CatController(widget.repository);
    unawaited(_controller.start());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Кототиндер',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF923D64),
          surface: const Color(0xFFFFF8F3),
        ),
      ),
      home: CatFeed(controller: _controller, loadImage: widget.loadImage),
    );
  }
}
