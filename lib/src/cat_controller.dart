import 'package:flutter/foundation.dart';

import 'cat_repository.dart';

final class CatController extends ChangeNotifier {
  CatController(CatRepository repository);

  Cat? get cat => null;
  int get likes => 0;
  bool get isLoadingCat => false;
  CatFailure? get catError => null;
  bool get canActOnCat => false;

  // Compilable state contract for the red phase. T2–T4 supply the behavior.
  Future<void> start() async {}
  Future<void> like() async {}
  Future<void> skip() async {}
  Future<void> retryCat() async {}
}
