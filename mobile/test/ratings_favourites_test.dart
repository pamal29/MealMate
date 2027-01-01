import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mealmate/features/auth/auth_service.dart';
import 'package:mealmate/features/home/favourites.dart';
import 'package:mealmate/features/home/home_screen.dart';
import 'package:mealmate/features/ordering/live_orders.dart';
import 'package:mealmate/features/ordering/order_pages.dart';
import 'package:mealmate/features/ordering/student_api.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

void main() {
  late List<http.Request> requests;
  late DateTime pickup;
  var status = 200;

  setUp(() {
    requests = [];
    status = 200;
    pickup = DateTime.now().subtract(const Duration(minutes: 5));
    AuthService.token = 'token';
    StudentApi.client = MockClient((request) async {
      requests.add(request);
      if (request.method != 'GET') return _json({'message': 'No'}, status);
      return switch (request.url.path) {
        '/api/shops' => _json([
          {'id': 's1', 'name': 'Rated', 'rating': '4.5', 'rating_count': 3},
          {'id': 's2', 'name': 'New', 'rating': '0.0', 'rating_count': 0},
        ]),
        '/api/favourites' => _json({
          'shop_ids': ['s2'],
        }),
        '/api/orders/mine' => _json({
          'orders': [
            {
              'id': 'o1',
              'status': 'accepted',
              'total': '100',
              'pickup_time': pickup.toUtc().toIso8601String(),
            },
          ],
        }),
        _ => _json({'items': []}),
      };
    });
  });
  tearDown(() async {
    StudentApi.client = null;
    AuthService.logout();
    await Favourites.instance.load(live: false);
  });

  Future<void> openOrder(WidgetTester tester) async {
    await LiveOrders.instance.load();
    await tester.pumpWidget(
      MaterialApp(
        home: OrderDetailsScreen(order: LiveOrders.instance.orders.single),
      ),
    );
    await tester.pump();
  }

  testWidgets('a collected order can be rated', (tester) async {
    await openOrder(tester);
    await tester.tap(find.byTooltip('4 stars'));
    await tester.pumpAndSettle();
    expect(requests.last.url.path, '/api/orders/o1/rating');
    expect(jsonDecode(requests.last.body), {'rating': 4});
    expect(find.byIcon(Icons.star), findsNWidgets(4));
    expect(find.text('Your rating'), findsOneWidget);
  });

  testWidgets('a refused rating is not shown as saved', (tester) async {
    status = 404;
    await openOrder(tester);
    await tester.tap(find.byTooltip('4 stars'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star), findsNothing);
    expect(find.text('No'), findsOneWidget);
  });

  testWidgets('an order cannot be rated before pickup', (tester) async {
    pickup = DateTime.now().add(const Duration(minutes: 5));
    await openOrder(tester);
    expect(find.text('How was your order?'), findsNothing);
  });

  testWidgets('favourites are saved and can be filtered', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View').first);
    await tester.pumpAndSettle();
    expect(find.text('4.5 (3)'), findsOneWidget);
    await tester.tap(find.byTooltip('Add to favourites'));
    await tester.pumpAndSettle();
    expect(requests.last.method, 'PUT');
    expect(requests.last.url.path, '/api/favourites/s1');

    // Removing it again fails, so it stays a favourite.
    status = 400;
    await tester.tap(find.byTooltip('Remove from favourites'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove from favourites'), findsOneWidget);

    await Favourites.instance.load(live: true);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Favourites'),
      100,
      scrollable: find.byType(Scrollable).at(2),
    );
    await tester.tap(find.text('Favourites'));
    await tester.pumpAndSettle();
    expect(find.text('New'), findsOneWidget);
    expect(find.text('Rated'), findsNothing);
  });
}
