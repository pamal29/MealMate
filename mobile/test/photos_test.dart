import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mealmate/features/auth/auth_service.dart';
import 'package:mealmate/features/home/widgets/photo.dart';
import 'package:mealmate/features/ordering/student_api.dart';
import 'package:mealmate/features/owner/menu_management_screen.dart';
import 'package:mealmate/features/owner/owner_shop_service.dart';
import 'package:mealmate/features/owner/shop_profile_screen.dart';

// A real 1x1 PNG, because the app checks that the photo can be opened.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);
Future<XFile?> _pick() async => XFile.fromData(_png, name: 'food.png');

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

/// Taps [button] and gives the photo time to be opened for real.
Future<void> _choosePhoto(WidgetTester tester, String button) async {
  await tester.ensureVisible(find.text(button));
  await tester.runAsync(() async {
    await tester.tap(find.text(button));
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => AuthService.token = 'token');
  tearDown(() {
    AuthService.logout();
    StudentApi.client = null;
  });

  /// Adds an item with a photo; the photo upload replies with [photoStatus].
  Future<List<http.Request>> addItem(
    WidgetTester tester,
    int photoStatus,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.method == 'GET') return _json([]);
      if (request.method == 'POST') return _json({'id': 'item-1'}, 201);
      return _json({
        'message': 'Photo uploads are not set up yet',
      }, photoStatus);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MenuManagementScreen(
            isPreview: false,
            client: client,
            pickImage: _pick,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ New Item'));
    await tester.pumpAndSettle();
    await _choosePhoto(tester, 'Upload image');
    expect(find.text('Change image'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'Fish Bun');
    await tester.enterText(find.byType(TextFormField).at(2), '175');
    await tester.tap(find.text('Save item'));
    await tester.pumpAndSettle();
    return requests;
  }

  testWidgets('a new item is saved and then its photo', (tester) async {
    final requests = await addItem(tester, 200);
    final upload = requests.singleWhere((r) => r.method == 'PUT');
    expect(upload.url.path, '/api/menu/item-1/photo');
    expect(upload.headers['Authorization'], 'Bearer token');
    expect(upload.headers['content-type'], startsWith('multipart/form-data'));
    expect(latin1.decode(upload.bodyBytes), contains('image/png'));
    expect(find.text('Fish Bun added.'), findsOneWidget);
  });

  testWidgets('a failed photo does not add the item twice', (tester) async {
    final requests = await addItem(tester, 400);
    expect(requests.where((r) => r.method == 'POST'), hasLength(1));
    // The editor closes and says what happened.
    expect(find.text('Save item'), findsNothing);
    expect(
      find.text(
        'Fish Bun added, but its photo was not: Photo uploads are not set up yet',
      ),
      findsOneWidget,
    );
  });

  testWidgets('owners can add a shop photo', (tester) async {
    OwnerShop? changed;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShopProfileScreen(
            isPreview: false,
            onManageMenu: () {},
            onAccount: () {},
            shop: OwnerShop(
              id: 's1',
              name: 'Royal Box',
              category: 'Rice',
              location: 'Canteen',
              isOpen: true,
            ),
            onShopChanged: (shop) => changed = shop,
            pickImage: _pick,
            client: MockClient((request) async {
              expect(request.url.path, '/api/shops/mine/photo');
              return _json({'id': 's1', 'photo_url': 'https://x.test/s.png'});
            }),
          ),
        ),
      ),
    );
    await _choosePhoto(tester, 'Add shop photo');
    expect(changed!.photoUrl, 'https://x.test/s.png');
    expect(find.text('Shop photo saved.'), findsOneWidget);
  });

  test('students get the photos of shops and food', () async {
    StudentApi.client = MockClient(
      (request) async => request.url.path == '/api/shops'
          ? _json([
              {'id': 's1', 'photo_url': 'https://x.test/s.png'},
              {'id': 's2', 'photo_url': null},
            ])
          : _json({
              'items': [
                {'id': 'i1', 'price': '1', 'photo_url': 'https://x.test/i.png'},
              ],
            }),
    );
    final shops = await StudentApi.shops();
    expect(shops.map((s) => s.imageAsset), ['https://x.test/s.png', '']);
    expect((await StudentApi.menu('s1')).single.image, 'https://x.test/i.png');
  });

  testWidgets('an icon replaces a photo that does not load', (tester) async {
    // Every web request fails in widget tests.
    await tester.pumpWidget(
      const MaterialApp(home: Photo('https://x.test/gone.png', width: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.restaurant_outlined), findsOneWidget);
  });
}
