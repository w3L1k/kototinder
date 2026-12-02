import 'dart:async';

import 'package:flutter/material.dart';

import 'breed_details.dart';
import 'cat_controller.dart';
import 'cat_repository.dart';

final class BreedsPage extends StatelessWidget {
  const BreedsPage({super.key, required this.controller});

  final CatController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final breeds = controller.breeds;
        final error = controller.breedsError;
        return Scaffold(
          appBar: AppBar(title: const Text('Породы')),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: breeds != null
                    ? ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: breeds.length,
                        separatorBuilder: (context, index) => const Divider(),
                        itemBuilder: (context, index) {
                          final breed = breeds[index];
                          return ListTile(
                            title: Text(breed.name),
                            subtitle: switch (breed.origin) {
                              final origin? => Text(origin),
                              null => null,
                            },
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => Navigator.of(context).push<void>(
                              MaterialPageRoute(
                                builder: (_) => BreedDetails(breed: breed),
                              ),
                            ),
                          );
                        },
                      )
                    : error != null
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _errorMessage(error),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            Semantics(
                              key: const ValueKey('retry_button'),
                              identifier: 'retry_button',
                              child: TextButton.icon(
                                onPressed: () =>
                                    unawaited(controller.retryBreeds()),
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Повторить'),
                              ),
                            ),
                          ],
                        ),
                      )
                    : const CircularProgressIndicator(
                        semanticsLabel: 'Загрузка пород',
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _errorMessage(CatFailure failure) => switch (failure.kind) {
    CatFailureKind.network => 'Нет связи с сервером. Проверьте подключение.',
    CatFailureKind.timeout => 'Сервер отвечает слишком долго.',
    CatFailureKind.missingKey => 'Добавьте ключ TheCatAPI для загрузки пород.',
    CatFailureKind.unauthorized => 'TheCatAPI не принял ключ доступа.',
    CatFailureKind.invalidConfiguration => 'Проверьте HTTPS-адрес TheCatAPI.',
    CatFailureKind.invalidResponse => 'Сервер не прислал список пород.',
    CatFailureKind.http => 'Сервер не смог загрузить породы.',
  };
}
