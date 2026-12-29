import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mealmate/features/admin/admin_dashboard_screen.dart';
import 'package:mealmate/features/auth/auth_service.dart';
import 'package:mealmate/features/auth/login_screen.dart';

const _adminId = 'a0000000-0000-4000-8000-000000000001';
const _studentId = 'b0000000-0000-4000-8000-000000000002';

/// Fake backend for `/api/admin`.
class _FakeAdminApi {
  _FakeAdminApi({this.failUsers = false, this.failPatch = false});

  final bool failUsers, failPatch;
  final requests = <http.Request>[];

  http.Response _json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status);

  late final client = MockClient((request) async {
    requests.add(request);
    final path = request.url.path;
    if (request.method == 'GET' && path == '/api/admin/users') {
      if (failUsers) return _json({'message': 'x'}, 500);
      return _json({
        'users': [
          {
            'id': _studentId,
            'name': 'Nimal Perera',
            'email': 'nimal@example.com',
            'role': 'student',
            'is_active': true,
          },
          {
            'id': _adminId,
            'name': 'Head Admin',
            'email': 'admin@example.com',
            'role': 'admin',
            'is_active': true,
          },
        ],
      });
    }
    if (request.method == 'GET' && path == '/api/admin/shops') {
      return _json({
        'shops': [
          {
            'id': 's1',
            'name': 'Campus Kitchen',
            'location': 'Main canteen',
            'is_open': false,
            'owner_name': 'Kamal',
            'order_count': 5,
            'approval_status': 'approved',
          },
          {
            'id': 's2',
            'name': 'Juice Corner',
            'is_open': true,
            'order_count': 0,
            'approval_status': 'pending',
          },
        ],
      });
    }
    if (request.method == 'GET' && path == '/api/admin/orders') {
      return _json({
        'orders': [
          {
            'id': 'c0ffee00-0000-4000-8000-000000000003',
            'status': 'pending',
            'total': '480.50',
            'created_at': DateTime.now().toUtc().toIso8601String(),
            'shop_name': 'Campus Kitchen',
            'student_name': 'Nimal Perera',
          },
          {
            'id': 'c0ffee01-0000-4000-8000-000000000004',
            'status': 'cancelled',
            'total': '200.00',
            'created_at': DateTime.now().toUtc().toIso8601String(),
            'shop_name': 'Campus Kitchen',
            'student_name': 'Nimal Perera',
          },
        ],
      });
    }
    if (request.method == 'PATCH' && path == '/api/admin/shops/s2/approval') {
      return _json({'shop': jsonDecode(request.body)});
    }
    if (request.method == 'PATCH' &&
        path == '/api/admin/users/$_studentId/status') {
      if (failPatch) return _json({'message': 'User not found'}, 404);
      return _json({
        'user': {'id': _studentId, 'is_active': false},
      });
    }
    return _json({'message': 'Not found'}, 404);
  });

  Iterable<http.Request> sent(String method, String path) =>
      requests.where((r) => r.method == method && r.url.path == path);
}

Future<void> _pump(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(390, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    AuthService.token = 'admin-token';
    AuthService.user = {'id': _adminId, 'role': 'admin'};
  });
  tearDown(AuthService.logout);

  testWidgets('loads users, shops and orders from the API', (tester) async {
    final api = _FakeAdminApi();
    await _pump(tester, AdminDashboardScreen(client: api.client));

    expect(
      api.sent('GET', '/api/admin/users').single.headers['Authorization'],
      'Bearer admin-token',
    );
    expect(find.text('Nimal Perera'), findsOneWidget);
    expect(find.text('Preview · Sample data'), findsNothing);

    await tester.tap(find.widgetWithText(Tab, 'Shops (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Campus Kitchen'), findsOneWidget);
    expect(find.text('Closed'), findsOneWidget);
    expect(find.text('5 orders'), findsOneWidget);

    await tester.tap(find.widgetWithText(Tab, 'Orders'));
    await tester.pumpAndSettle();
    expect(find.text('LKR 480.50'), findsOneWidget);
    expect(find.text('• Cancelled'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Pending'));
    await tester.pumpAndSettle();
    expect(find.text('LKR 480.50'), findsOneWidget);
    expect(find.text('• Cancelled'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('approves a shop, and asks before rejecting one', (tester) async {
    final api = _FakeAdminApi();
    await _pump(tester, AdminDashboardScreen(client: api.client));
    await tester.tap(find.text('Shops (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Pending'));
    await tester.pumpAndSettle();
    expect(find.text('Campus Kitchen'), findsNothing);

    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(api.sent('PATCH', '/api/admin/shops/s2/approval'), isEmpty);

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    final patch = api.sent('PATCH', '/api/admin/shops/s2/approval').single;
    expect(jsonDecode(patch.body), {'status': 'approved'});
    expect(find.widgetWithText(Tab, 'Shops'), findsOneWidget);
    expect(find.text('No shops to show.'), findsOneWidget);
  });

  testWidgets('deactivating a user asks first, then saves', (tester) async {
    final api = _FakeAdminApi();
    await _pump(tester, AdminDashboardScreen(client: api.client));

    final switches = find.byType(Switch);
    // The signed-in admin cannot switch off their own account.
    expect(tester.widget<Switch>(switches.at(1)).onChanged, isNull);

    await tester.tap(switches.first);
    await tester.pumpAndSettle();
    expect(find.text('Deactivate Nimal Perera?'), findsOneWidget);
    await tester.tap(find.text('Keep active'));
    await tester.pumpAndSettle();
    expect(api.sent('PATCH', '/api/admin/users/$_studentId/status'), isEmpty);

    await tester.tap(switches.first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Deactivate'));
    await tester.pumpAndSettle();

    final patch = api.sent('PATCH', '/api/admin/users/$_studentId/status');
    expect(jsonDecode(patch.single.body), {'is_active': false});
    expect(find.text('Student · Deactivated'), findsOneWidget);
    expect(tester.widget<Switch>(switches.first).value, isFalse);
  });

  testWidgets('a failed change keeps the user active and says why', (
    tester,
  ) async {
    final api = _FakeAdminApi(failPatch: true);
    await _pump(tester, AdminDashboardScreen(client: api.client));

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Deactivate'));
    await tester.pumpAndSettle();

    expect(find.text('User not found'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
  });

  testWidgets('shows a retry message when the server fails', (tester) async {
    final api = _FakeAdminApi(failUsers: true);
    await _pump(tester, AdminDashboardScreen(client: api.client));

    expect(
      find.text('The server is unavailable. Please try again later.'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('preview shows sample data and changes nothing on the server', (
    tester,
  ) async {
    AuthService.logout();
    await _pump(tester, const LoginScreen());
    await tester.ensureVisible(find.text('Preview admin dashboard'));
    await tester.tap(find.text('Preview admin dashboard'));
    await tester.pumpAndSettle();

    expect(find.byType(AdminDashboardScreen), findsOneWidget);
    expect(find.text('Preview · Sample data'), findsOneWidget);
    expect(find.text('Kasun Silva'), findsOneWidget);
    expect(find.text('Student · Deactivated'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Owners'));
    await tester.pumpAndSettle();
    expect(find.text('Nimal Perera'), findsNothing);
    expect(find.text('Eat Art'), findsOneWidget);

    await tester.tap(find.byTooltip('Exit preview'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admins are sent to the admin dashboard after login', (
    tester,
  ) async {
    AuthService.logout();
    await _pump(
      tester,
      LoginScreen(
        onLogin: (email, password) async {
          // No token, so the dashboard reports "sign in" instead of
          // contacting a server.
          AuthService.user = {'id': _adminId, 'role': 'admin'};
        },
      ),
    );
    await tester.enterText(find.byType(TextFormField).first, 'a@b.lk');
    await tester.enterText(find.byType(TextFormField).last, 'secret123');
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.byType(AdminDashboardScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });
}
