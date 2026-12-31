import 'package:flutter/foundation.dart';

import '../ordering/student_api.dart';

/// The student's favourite shops. Preview mode only keeps them in memory.
class Favourites extends ChangeNotifier {
  static final instance = Favourites();

  Set<String> _ids = {};
  bool contains(String shopId) => _ids.contains(shopId);

  /// Starts again for whoever is using the app now. Favourites are an extra,
  /// so when they cannot be loaded the shops are simply shown without them.
  Future<void> load({required bool live}) async {
    _ids = {};
    if (!live) return;
    try {
      _ids = await StudentApi.favourites();
      notifyListeners();
    } on StudentApiException catch (e) {
      debugPrint('Favourites were not loaded: $e');
    }
  }

  /// Changes at once, and changes back if the server refuses it, in which case
  /// it throws a [StudentApiException].
  Future<void> toggle(String shopId, {required bool live}) async {
    final add = !contains(shopId);
    _set(shopId, add);
    if (!live) return;
    try {
      await StudentApi.setFavourite(shopId, add);
    } on StudentApiException {
      _set(shopId, !add);
      rethrow;
    }
  }

  void _set(String shopId, bool favourite) {
    favourite ? _ids.add(shopId) : _ids.remove(shopId);
    notifyListeners();
  }
}
