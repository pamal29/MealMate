import 'package:flutter/foundation.dart';

import '../home/models/shop.dart';

/// Reads a price from the API, keeping whole rupees as `int`.
num parsePrice(Object? value) {
  final price = num.tryParse('$value') ?? 0;
  return price == price.roundToDouble() ? price.round() : price;
}

/// Formats a price without a trailing ".0", e.g. 480 or 480.50.
String money(num value) => value == value.roundToDouble()
    ? value.round().toString()
    : value.toStringAsFixed(2);

class FoodItem {
  final String id, name, description, category;
  final String? image;
  final num price;
  const FoodItem(
    this.id,
    this.name,
    this.description,
    this.category,
    this.price,
    this.image,
  );
}

const sampleMenu = [
  FoodItem(
    'rice',
    'Chicken Fried Rice (SUSL Special)',
    'Wok fried basmati rice with chicken and vegetables',
    'Rice & Curry',
    480,
    'assets/food/rice.jpg',
  ),
  FoodItem(
    'samosa',
    'Vegetable Samosa (2 pcs)',
    'Crispy pastry triangles filled with spiced vegetables',
    'Short Eats',
    150,
    'assets/food/samosa.jpg',
  ),
  FoodItem(
    'kothu',
    'Devilled Chicken Kothu',
    'Spicy chopped roti tossed with chicken',
    'Rice & Curry',
    550,
    'assets/food/kothu.jpg',
  ),
];

// Illustrative preview menus; these are not live shop listings.
const _sampleMenusByShopId = {
  '4': [
    FoodItem(
      'uvindu-chicken-rice',
      'Chicken Curry Rice',
      'Steamed rice with chicken curry and vegetable sides',
      'Rice & Curry',
      480,
      'assets/food/rice.jpg',
    ),
    FoodItem(
      'uvindu-egg-rice',
      'Egg Curry Rice',
      'Steamed rice served with egg curry and dhal',
      'Rice & Curry',
      450,
      'assets/food/rice.jpg',
    ),
    FoodItem(
      'uvindu-vegetable-rice',
      'Vegetable Rice & Curry',
      'Steamed rice with vegetable curry and dhal',
      'Rice & Curry',
      420,
      'assets/food/rice.jpg',
    ),
  ],
  '5': [
    FoodItem(
      'dayashanthi-fish-rice',
      'Fish Curry Rice',
      'Steamed rice with fish curry and seasonal sides',
      'Rice & Curry',
      550,
      'assets/food/rice.jpg',
    ),
    FoodItem(
      'dayashanthi-chicken-rice',
      'Chicken Rice & Curry',
      'Steamed rice served with chicken curry and vegetables',
      'Rice & Curry',
      480,
      'assets/food/rice.jpg',
    ),
    FoodItem(
      'dayashanthi-dhal-rice',
      'Dhal & Vegetable Rice',
      'Rice with dhal, vegetable curry and sambol',
      'Rice & Curry',
      420,
      'assets/food/rice.jpg',
    ),
  ],
  '6': [
    FoodItem(
      'resto-special-rice',
      'Resto Special Rice & Curry',
      'Steamed rice with chicken curry and mixed vegetables',
      'Rice & Curry',
      550,
      'assets/food/rice.jpg',
    ),
    FoodItem(
      'resto-egg-rice',
      'Egg Curry Rice',
      'Steamed rice served with egg curry and dhal',
      'Rice & Curry',
      450,
      'assets/food/rice.jpg',
    ),
    FoodItem(
      'resto-vegetable-rice',
      'Mixed Vegetable Rice & Curry',
      'Rice with mixed vegetable curry and dhal',
      'Rice & Curry',
      420,
      'assets/food/rice.jpg',
    ),
  ],
  '7': [
    FoodItem(
      'dotcom-chicken-rice',
      'DotCom Chicken Curry Rice',
      'Steamed rice with chicken curry and sides',
      'Rice & Curry',
      480,
      'assets/food/rice.jpg',
    ),
    FoodItem(
      'dotcom-fish-rice',
      'Fish Rice & Curry',
      'Steamed rice served with fish curry and vegetables',
      'Rice & Curry',
      550,
      'assets/food/rice.jpg',
    ),
    FoodItem(
      'dotcom-egg-rice',
      'Egg Curry Rice',
      'Rice with egg curry, dhal and vegetables',
      'Rice & Curry',
      450,
      'assets/food/rice.jpg',
    ),
  ],
};

class Tray extends ChangeNotifier {
  Shop shop;

  /// True for a real shop: the menu comes from the API and the order is
  /// sent to the backend.
  final bool live;
  Tray(this.shop, {this.live = false})
    : menu = live
          ? const []
          : (_sampleMenusByShopId[shop.id] ?? sampleMenu);
  List<FoodItem> menu;
  final Map<String, int> _quantities = {};

  /// Replaces the menu, dropping anything no longer on sale.
  void setMenu(List<FoodItem> items) {
    menu = items;
    _quantities.removeWhere((id, _) => !items.any((item) => item.id == id));
    notifyListeners();
  }

  List<FoodItem> get items => menu.where((item) => quantity(item) > 0).toList();
  int quantity(FoodItem item) => _quantities[item.id] ?? 0;
  int get count => _quantities.values.fold(0, (sum, value) => sum + value);
  num get subtotal =>
      items.fold<num>(0, (sum, item) => sum + item.price * quantity(item));
  // The API charges item totals only, so preview orders do the same.
  int get packaging => 0;
  num get total => subtotal + packaging;
  void change(FoodItem item, int delta) {
    if (!shop.isOpen && delta > 0) return;
    final next = (quantity(item) + delta).clamp(0, 20);
    if (next == 0) {
      _quantities.remove(item.id);
    } else {
      _quantities[item.id] = next;
    }
    notifyListeners();
  }

  void remove(FoodItem item) {
    _quantities.remove(item.id);
    notifyListeners();
  }

  void clear() {
    _quantities.clear();
    notifyListeners();
  }
}
