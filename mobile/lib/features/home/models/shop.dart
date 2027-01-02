class Shop {
  final String id;
  final String name;
  final String category;
  final String location;
  final bool isOpen;
  final double rating;

  /// How many orders [rating] is based on.
  final int ratingCount;

  /// A photo bundled with the app or an http address; empty for none.
  final String imageAsset;
  final String preparationTime;

  const Shop({
    required this.id,
    required this.name,
    required this.category,
    required this.location,
    required this.rating,
    this.ratingCount = 0,
    required this.isOpen,
    required this.imageAsset,
    this.preparationTime = '10–15 mins',
  });
}

// Preview content from the supplied screen; these are not live shop listings.
const mockShops = [
  Shop(
    id: '1',
    name: 'Royal Box',
    category: 'Rice & Curry',
    location: 'Campus',
    rating: 4.5,
    isOpen: true,
    imageAsset: 'assets/shops/royal-box.jpg',
  ),
  Shop(
    id: '2',
    name: 'Shan Food Cabin',
    category: 'Short Eats',
    location: 'Campus',
    rating: 4.2,
    isOpen: true,
    imageAsset: 'assets/shops/shan-food-cabin.jpg',
  ),
  Shop(
    id: '3',
    name: 'Eat Art',
    category: 'Beverages',
    location: 'Campus',
    rating: 4.7,
    isOpen: true,
    imageAsset: 'assets/shops/eat-art.jpg',
  ),
  Shop(
    id: '4',
    name: 'Uvindu Foods',
    category: 'Rice & Curry',
    location: 'TODO: real data', // TODO: real data
    rating: 0.0, // TODO: real data
    ratingCount: 0, // TODO: real data
    isOpen: false, // TODO: real data
    imageAsset: 'assets/shops/royal-box.jpg',
  ),
  Shop(
    id: '5',
    name: 'Dayashanthi Hotel',
    category: 'Rice & Curry',
    location: 'TODO: real data', // TODO: real data
    rating: 0.0, // TODO: real data
    ratingCount: 0, // TODO: real data
    isOpen: false, // TODO: real data
    imageAsset: 'assets/shops/eat-art.jpg',
  ),
  Shop(
    id: '6',
    name: 'Resto',
    category: 'Rice & Curry',
    location: 'TODO: real data', // TODO: real data
    rating: 0.0, // TODO: real data
    ratingCount: 0, // TODO: real data
    isOpen: false, // TODO: real data
    imageAsset: 'assets/shops/shan-food-cabin.jpg',
  ),
  Shop(
    id: '7',
    name: 'DotCom',
    category: 'Rice & Curry',
    location: 'TODO: real data', // TODO: real data
    rating: 0.0, // TODO: real data
    ratingCount: 0, // TODO: real data
    isOpen: false, // TODO: real data
    imageAsset: 'assets/shops/royal-box.jpg',
  ),
];
