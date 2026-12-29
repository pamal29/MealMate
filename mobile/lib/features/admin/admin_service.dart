import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../auth/auth_service.dart';

/// A user as returned by `GET /api/admin/users`.
class AdminUser {
  AdminUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.isActive,
  });

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
    id: json['id'] as String,
    name: json['name'] as String? ?? 'Unnamed user',
    email: json['email'] as String? ?? '',
    role: json['role'] as String? ?? 'student',
    isActive: json['is_active'] != false,
  );

  final String id, name, email, role;
  bool isActive;

  String get roleLabel => switch (role) {
    'shop_owner' => 'Shop owner',
    'admin' => 'Admin',
    _ => 'Student',
  };
}

/// A shop as returned by `GET /api/admin/shops`.
class AdminShop {
  AdminShop({
    required this.id,
    required this.name,
    required this.location,
    required this.isOpen,
    required this.orderCount,
    this.approval = 'approved',
    this.ownerName,
    this.ownerEmail,
  });

  factory AdminShop.fromJson(Map<String, dynamic> json) => AdminShop(
    id: json['id'] as String,
    name: json['name'] as String? ?? 'Unnamed shop',
    location: json['location'] as String? ?? '',
    isOpen: json['is_open'] == true,
    orderCount: int.tryParse('${json['order_count']}') ?? 0,
    approval: json['approval_status'] as String? ?? 'approved',
    ownerName: json['owner_name'] as String?,
    ownerEmail: json['owner_email'] as String?,
  );

  final String id, name, location;
  final bool isOpen;
  final int orderCount;
  final String? ownerName, ownerEmail;

  /// `pending`, `approved` or `rejected`. Students only see approved shops.
  String approval;
}

/// An order as returned by `GET /api/admin/orders`.
class AdminOrder {
  const AdminOrder({
    required this.id,
    required this.status,
    required this.total,
    required this.createdAt,
    required this.shopName,
    required this.studentName,
  });

  factory AdminOrder.fromJson(Map<String, dynamic> json) => AdminOrder(
    id: json['id'] as String,
    status: json['status'] as String? ?? 'pending',
    total: num.tryParse('${json['total']}') ?? 0,
    createdAt:
        DateTime.tryParse('${json['created_at']}')?.toLocal() ?? DateTime.now(),
    shopName: json['shop_name'] as String? ?? 'Shop',
    studentName: json['student_name'] as String? ?? 'Student',
  );

  final String id, status, shopName, studentName;
  final num total;
  final DateTime createdAt;

  /// Short, readable reference built from the order's UUID.
  String get shortId => id.split('-').first.toUpperCase();
}

class AdminService {
  /// Users newest first, optionally only one [role].
  static Future<List<AdminUser>> users({
    String? role,
    http.Client? client,
  }) async {
    final query = role == null ? '' : '?role=$role';
    final data = await _send('GET', '/api/admin/users$query', client: client);
    return _list(data['users'], AdminUser.fromJson);
  }

  /// Activates or deactivates a user. A deactivated user cannot sign in.
  static Future<void> setActive(
    String userId,
    bool active, {
    http.Client? client,
  }) => _send(
    'PATCH',
    '/api/admin/users/$userId/status',
    body: {'is_active': active},
    client: client,
  );

  static Future<List<AdminShop>> shops({http.Client? client}) async {
    final data = await _send('GET', '/api/admin/shops', client: client);
    return _list(data['shops'], AdminShop.fromJson);
  }

  /// Sets a shop to `approved` or `rejected`.
  static Future<void> setApproval(
    String shopId,
    String status, {
    http.Client? client,
  }) => _send(
    'PATCH',
    '/api/admin/shops/$shopId/approval',
    body: {'status': status},
    client: client,
  );

  /// The latest orders across all shops, optionally only one [status].
  static Future<List<AdminOrder>> orders({
    String? status,
    http.Client? client,
  }) async {
    final query = status == null ? '' : '?status=$status';
    final data = await _send('GET', '/api/admin/orders$query', client: client);
    return _list(data['orders'], AdminOrder.fromJson);
  }

  static const _unexpected =
      'The server returned an unexpected response. Please try again.';

  static List<T> _list<T>(
    Object? rows,
    T Function(Map<String, dynamic>) parse,
  ) {
    if (rows is! List) throw const AdminException(_unexpected);
    return rows.whereType<Map<String, dynamic>>().map(parse).toList();
  }

  static Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    http.Client? client,
  }) async {
    final bearer = AuthService.token;
    if (bearer == null) {
      throw const AdminException('Please sign in as an administrator.');
    }
    final base = AuthService.apiBaseUrl.replaceFirst(RegExp(r'/+$'), '');
    if (base.isEmpty) {
      throw const AdminException('The server address has not been configured.');
    }
    final transport = client ?? http.Client();
    try {
      final uri = Uri.parse('$base$path');
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $bearer',
      };
      final response =
          await (method == 'PATCH'
                  ? transport.patch(
                      uri,
                      headers: headers,
                      body: jsonEncode(body),
                    )
                  : transport.get(uri, headers: headers))
              .timeout(const Duration(seconds: 20));
      if (response.statusCode == 401) {
        AuthService.logout();
        throw const AdminException(
          'Your session has expired. Please sign in again.',
        );
      }
      if (response.statusCode == 403) {
        throw const AdminException(
          'This account does not have administrator access.',
        );
      }
      if (response.statusCode >= 500) {
        throw const AdminException(
          'The server is unavailable. Please try again later.',
        );
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) throw const FormatException();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AdminException(
          data['message'] is String
              ? data['message'] as String
              : 'Unable to complete the request. Please try again.',
        );
      }
      return data;
    } on TimeoutException {
      throw const AdminException(
        'The server took too long to respond. Please try again.',
      );
    } on http.ClientException {
      throw const AdminException(
        'Could not connect to the server. Check your connection and try again.',
      );
    } on FormatException {
      throw const AdminException(_unexpected);
    } finally {
      if (client == null) transport.close();
    }
  }
}

class AdminException implements Exception {
  const AdminException(this.message);
  final String message;

  @override
  String toString() => message;
}
