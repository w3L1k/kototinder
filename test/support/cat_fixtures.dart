import 'dart:async';

import 'package:kototinder/src/cat_repository.dart';

const breedA = Breed(
  name: 'Сибирская',
  description: 'Крупная кошка с густой шерстью.',
  origin: 'Россия',
  temperament: 'Любопытная',
  lifeSpan: '12–15 лет',
  weight: '4–8 кг',
);
const breedB = Breed(name: 'Турецкая ангора', origin: 'Турция');

final catA = Cat(
  photo: Uri.parse('https://images.example.test/a.jpg'),
  breed: breedA,
);
final catB = Cat(
  photo: Uri.parse('https://images.example.test/b.jpg'),
  breed: breedB,
);

const offline = CatFailure(CatFailureKind.network);

final class ControlledRepository implements CatRepository {
  final catRequests = <Completer<Cat>>[];
  final breedRequests = <Completer<List<Breed>>>[];

  @override
  Future<Cat> fetchCat() {
    final request = Completer<Cat>();
    catRequests.add(request);
    return request.future;
  }

  @override
  Future<List<Breed>> fetchBreeds() {
    final request = Completer<List<Breed>>();
    breedRequests.add(request);
    return request.future;
  }
}
