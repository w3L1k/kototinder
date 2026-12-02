final class Breed {
  const Breed({
    required this.name,
    this.description,
    this.origin,
    this.temperament,
    this.lifeSpan,
    this.weight,
    this.additionalInfo = const {},
  });

  final String name;
  final String? description;
  final String? origin;
  final String? temperament;
  final String? lifeSpan;
  final String? weight;
  final Map<String, String> additionalInfo;
}

final class Cat {
  const Cat({required this.photo, required this.breed});

  final Uri photo;
  final Breed breed;
}

enum CatFailureKind {
  invalidConfiguration,
  invalidResponse,
  network,
  timeout,
  http,
  missingKey,
  unauthorized,
}

final class CatFailure implements Exception {
  const CatFailure(this.kind);

  final CatFailureKind kind;
}

abstract interface class CatRepository {
  Future<Cat> fetchCat();
  Future<List<Breed>> fetchBreeds();
}
