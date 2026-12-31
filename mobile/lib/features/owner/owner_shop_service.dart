import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../auth/auth_service.dart';
import 'photo_picker.dart' show isJpg;

/// The signed-in owner's shop, as returned by `/api/shops/mine`.
class OwnerShop {
  OwnerShop({
    required this.id,
    required this.name,
    required this.category,
    required this.location,
    required this.isOpen,
    this.approval = 'approved',
    this.photoUrl,
  });

  factory OwnerShop.fromJson(Map<String, dynamic> json) => OwnerShop(
    id: '${json['id']}',
    name: json['name'] as String? ?? '',
    category: json['category'] as String? ?? '',
    location: json['location'] as String? ?? '',
    isOpen: json['is_open'] != false,
    approval: json['approval_status'] as String? ?? 'approved',
    photoUrl: json['photo_url'] as String?,
  );

  final String id, name, category, location;
  final bool isOpen;

  /// `pending`, `approved` or `rejected`. Students only see approved shops.
  final String approval;
  final String? photoUrl;
}

/// Shop and menu endpoints for shop owners (`/api/shops/mine`, `/api/menu`).
class OwnerShopService {
  /// The owner's shop, or null if they have not created one yet.
  static Future<OwnerShop?> myShop({http.Client? client}) async {
    try {
      return OwnerShop.fromJson(
        _map(await _send('GET', '/api/shops/mine', client: client)),
      );
    } on ShopException catch (e) {
      if (e.notFound) return null;
      rethrow;
    }
  }

  static Future<OwnerShop> createShop({
    required String name,
    required String category,
    required String location,
    http.Client? client,
  }) async => OwnerShop.fromJson(
    _map(
      await _send(
        'POST',
        '/api/shops',
        body: {'name': name, 'category': category, 'location': location},
        client: client,
      ),
    ),
  );

  /// Updates only the fields that are passed.
  static Future<OwnerShop> updateShop({
    String? name,
    String? category,
    String? location,
    bool? isOpen,
    http.Client? client,
  }) async => OwnerShop.fromJson(
    _map(
      await _send(
        'PUT',
        '/api/shops/mine',
        body: {
          'name': ?name,
          'category': ?category,
          'location': ?location,
          'is_open': ?isOpen,
        },
        client: client,
      ),
    ),
  );

  /// Adds or replaces the shop's photo.
  static Future<OwnerShop> uploadShopPhoto(
    Uint8List photo, {
    http.Client? client,
  }) async => OwnerShop.fromJson(
    _map(
      await _send('PUT', '/api/shops/mine/photo', photo: photo, client: client),
    ),
  );

  /// The owner's menu items, newest first. Throws a [ShopException] with
  /// `notFound` set when the owner has no shop yet.
  static Future<List<Map<String, dynamic>>> myMenu({
    http.Client? client,
  }) async {
    final data = await _send('GET', '/api/menu/mine', client: client);
    if (data is! List) throw const ShopException(_unexpected);
    return data.whereType<Map<String, dynamic>>().toList();
  }

  static Future<Map<String, dynamic>> addItem({
    required String name,
    required String description,
    required num price,
    required String category,
    http.Client? client,
  }) async => _map(
    await _send(
      'POST',
      '/api/menu',
      body: {
        'name': name,
        'description': description,
        'price': price,
        'category': category,
      },
      client: client,
    ),
  );

  /// Updates only the fields that are passed.
  static Future<Map<String, dynamic>> updateItem(
    String id, {
    String? name,
    String? description,
    num? price,
    String? category,
    bool? isAvailable,
    http.Client? client,
  }) async => _map(
    await _send(
      'PUT',
      '/api/menu/$id',
      body: {
        'name': ?name,
        'description': ?description,
        'price': ?price,
        'category': ?category,
        'is_available': ?isAvailable,
      },
      client: client,
    ),
  );

  /// Adds or replaces the item's photo.
  static Future<void> uploadItemPhoto(
    String id,
    Uint8List photo, {
    http.Client? client,
  }) => _send('PUT', '/api/menu/$id/photo', photo: photo, client: client);

  static Future<void> deleteItem(String id, {http.Client? client}) =>
      _send('DELETE', '/api/menu/$id', client: client);

  static const _unexpected =
      'The server returned an unexpected response. Please try again.';

  static Map<String, dynamic> _map(Object? data) {
    if (data is! Map<String, dynamic>) throw const ShopException(_unexpected);
    return data;
  }

  static Future<Object?> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Uint8List? photo,
    http.Client? client,
  }) async {
    final bearer = AuthService.token;
    if (bearer == null) {
      throw const ShopException('Please sign in to manage your shop.');
    }
    final base = AuthService.apiBaseUrl.replaceFirst(RegExp(r'/+$'), '');
    if (base.isEmpty) {
      throw const ShopException('The server address has not been configured.');
    }
    final transport = client ?? http.Client();
    try {
      final uri = Uri.parse('$base$path');
      final http.BaseRequest request;
      if (photo != null) {
        final type = isJpg(photo) ? 'jpeg' : 'png';
        request = http.MultipartRequest(method, uri)
          ..files.add(
            http.MultipartFile.fromBytes(
              'photo',
              photo,
              filename: 'photo.$type',
              contentType: MediaType('image', type),
            ),
          );
      } else {
        final plain = http.Request(method, uri);
        if (body != null) {
          plain
            ..headers['Content-Type'] = 'application/json'
            ..body = jsonEncode(body);
        }
        request = plain;
      }
      request.headers['Authorization'] = 'Bearer $bearer';
      final response = await http.Response.fromStream(
        await transport
            .send(request)
            .timeout(Duration(seconds: photo == null ? 20 : 60)),
      );
      if (response.statusCode == 401) {
        AuthService.logout();
        throw const ShopException(
          'Your session has expired. Please sign in again.',
        );
      }
      if (response.statusCode >= 500) {
        throw const ShopException(
          'The server is unavailable. Please try again later.',
        );
      }
      final data = jsonDecode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ShopException(
          data is Map && data['message'] is String
              ? data['message'] as String
              : 'Unable to complete the request. Please try again.',
          notFound: response.statusCode == 404,
        );
      }
      return data;
    } on TimeoutException {
      throw const ShopException(
        'The server took too long to respond. Please try again.',
      );
    } on http.ClientException {
      throw const ShopException(
        'Could not connect to the server. Check your connection and try again.',
      );
    } on FormatException {
      throw const ShopException(_unexpected);
    } finally {
      if (client == null) transport.close();
    }
  }
}

class ShopException implements Exception {
  const ShopException(this.message, {this.notFound = false});
  final String message;

  /// True for a 404, e.g. the owner has not created a shop yet.
  final bool notFound;

  @override
  String toString() => message;
}
