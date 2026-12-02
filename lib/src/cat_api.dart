import 'package:http/http.dart' as http;

import 'cat_repository.dart';

final class CatApi implements CatRepository {
  CatApi({
    required http.Client client,
    required Uri baseUrl,
    required String apiKey,
    Duration timeout = const Duration(seconds: 10),
  });

  // Compilable API contract for the red phase. T1 supplies the behavior.
  @override
  Future<Cat> fetchCat() async => throw UnimplementedError('T1: fetchCat');

  @override
  Future<List<Breed>> fetchBreeds() async =>
      throw UnimplementedError('T1: fetchBreeds');
}
