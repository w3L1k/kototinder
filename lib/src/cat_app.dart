import 'dart:async';

import 'package:flutter/material.dart';

import 'cat_controller.dart';
import 'breeds_page.dart';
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
      home: _CatTabs(controller: _controller, loadImage: widget.loadImage),
    );
  }
}

final class _CatTabs extends StatefulWidget {
  const _CatTabs({required this.controller, required this.loadImage});

  final CatController controller;
  final CatImageLoader loadImage;

  @override
  State<_CatTabs> createState() => _CatTabsState();
}

final class _CatTabsState extends State<_CatTabs> {
  int _selected = 0;
  bool _visitedBreeds = false;

  void _select(int index) {
    setState(() {
      _selected = index;
      if (index == 1) _visitedBreeds = true;
    });
    if (index == 1) unawaited(widget.controller.openBreeds());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selected,
        children: [
          CatFeed(controller: widget.controller, loadImage: widget.loadImage),
          if (_visitedBreeds)
            BreedsPage(controller: widget.controller)
          else
            const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selected,
        onDestinationSelected: _select,
        destinations: [
          NavigationDestination(
            icon: Semantics(
              key: const ValueKey('cats_tab'),
              identifier: 'cats_tab',
              child: const Icon(Icons.pets_outlined),
            ),
            label: 'Коты',
          ),
          NavigationDestination(
            icon: Semantics(
              key: const ValueKey('breeds_tab'),
              identifier: 'breeds_tab',
              child: const Icon(Icons.list_alt_rounded),
            ),
            label: 'Породы',
          ),
        ],
      ),
    );
  }
}
