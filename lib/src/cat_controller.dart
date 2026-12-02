import 'package:flutter/foundation.dart';

import 'cat_repository.dart';

final class CatController extends ChangeNotifier {
  CatController(this._repository);

  final CatRepository _repository;

  Cat? _cat;
  int _likes = 0;
  bool _isLoadingCat = false;
  CatFailure? _catError;
  List<Breed>? _breeds;
  bool _isLoadingBreeds = false;
  CatFailure? _breedsError;
  bool _disposed = false;

  Cat? get cat => _cat;
  int get likes => _likes;
  bool get isLoadingCat => _isLoadingCat;
  CatFailure? get catError => _catError;
  bool get canActOnCat => _canLoad && _cat != null && _catError == null;
  List<Breed>? get breeds => _breeds;
  bool get isLoadingBreeds => _isLoadingBreeds;
  CatFailure? get breedsError => _breedsError;

  bool get _canLoad => !_disposed && !_isLoadingCat;

  Future<void> start() async {
    if (!_canLoad || _cat != null || _catError != null) return;
    await _loadCat();
  }

  Future<void> like() async {
    if (!canActOnCat) return;
    _likes++;
    await _loadCat();
  }

  Future<void> skip() async {
    if (!canActOnCat) return;
    await _loadCat();
  }

  Future<void> retryCat() async {
    if (!_canLoad || _catError == null) return;
    await _loadCat();
  }

  Future<void> openBreeds() async {
    if (_breedsError != null) return;
    await _loadBreeds();
  }

  Future<void> retryBreeds() async {
    if (_breedsError == null) return;
    await _loadBreeds();
  }

  Future<void> _loadBreeds() async {
    if (_disposed || _isLoadingBreeds || _breeds != null) return;
    _isLoadingBreeds = true;
    _breedsError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchBreeds();
      if (!_disposed) _breeds = List.unmodifiable(result);
    } on CatFailure catch (error) {
      if (!_disposed) _breedsError = error;
    } finally {
      if (!_disposed) {
        _isLoadingBreeds = false;
        notifyListeners();
      }
    }
  }

  Future<void> _loadCat() async {
    _isLoadingCat = true;
    _catError = null;
    notifyListeners();

    try {
      final nextCat = await _repository.fetchCat();
      if (!_disposed) _cat = nextCat;
    } on CatFailure catch (error) {
      if (!_disposed) _catError = error;
    } finally {
      if (!_disposed) {
        _isLoadingCat = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
