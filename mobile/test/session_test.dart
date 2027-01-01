import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mealmate/features/admin/admin_dashboard_screen.dart';
import 'package:mealmate/features/auth/auth_service.dart';
import 'package:mealmate/features/auth/login_screen.dart';
import 'package:mealmate/features/auth/start_screen.dart';
import 'package:mealmate/features/home/home_screen.dart';
import 'package:mealmate/features/owner/owner_dashboard_screen.dart';

class _MemoryStore implements SessionStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String? session) async => value = session;
}

const _user = {'id': 'u1', 'name': 'Nimal', 'role': 'student'};
final _saved = jsonEncode({'token': 'saved-token', 'user': _user});

MockClient _replies(int status, Object body) =>
    MockClient((_) async => http.Response(jsonEncode(body), status));

void main() {
  late _MemoryStore store;
  setUp(() => AuthService.store = store = _MemoryStore());
  tearDown(() {
    AuthService.store = null;
    AuthService.logout();
  });

  test('signing in is remembered and signing out forgets it', () async {
    await AuthService.login(
      'a@b.test',
      'secret1',
      client: _replies(200, {'token': 'new-token', 'user': _user}),
    );
    await pumpEventQueue();
    expect(jsonDecode(store.value!), {'token': 'new-token', 'user': _user});

    AuthService.signOut();
    await pumpEventQueue();
    expect(store.value, isNull);
  });

  test('a saved session is restored with the latest profile', () async {
    store.value = _saved;
    await AuthService.restore(
      client: _replies(200, {
        'user': {..._user, 'name': 'Nimal Perera'},
      }),
    );
    expect(AuthService.token, 'saved-token');
    expect(AuthService.user!['name'], 'Nimal Perera');
  });

  test('an expired or deactivated session is cleared', () async {
    store.value = _saved;
    await AuthService.restore(client: _replies(401, {'message': 'no'}));
    await pumpEventQueue();
    expect(AuthService.token, isNull);
    expect(store.value, isNull);
  });

  test('without a connection the session is kept', () async {
    store.value = _saved;
    await AuthService.restore(
      client: MockClient((_) async => throw http.ClientException('offline')),
    );
    expect(AuthService.token, 'saved-token');
    expect(store.value, _saved);
  });

  test('a damaged session is ignored', () async {
    store.value = '{"token": 5}';
    await AuthService.restore(client: _replies(200, {'user': _user}));
    expect(AuthService.token, isNull);
  });

  test('each role starts on its own screen', () {
    expect(startScreen(), isA<LoginScreen>());
    AuthService.token = 'token';
    AuthService.user = {'role': 'student'};
    expect(startScreen(), isA<HomeScreen>());
    AuthService.user = {'role': 'shop_owner'};
    expect(startScreen(), isA<OwnerDashboardScreen>());
    AuthService.user = {'role': 'admin'};
    expect(startScreen(), isA<AdminDashboardScreen>());
  });
}
