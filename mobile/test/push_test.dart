import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mealmate/features/auth/auth_service.dart';
import 'package:mealmate/features/notifications/notifications_service.dart';

void main() {
  tearDown(() {
    AuthService.onSignIn = null;
    AuthService.onSignOut = null;
    AuthService.logout();
  });

  test('alerts follow sign-in and sign-out, not an expired session', () async {
    final events = <String>[];
    AuthService.onSignIn = () => events.add('in ${AuthService.token}');
    AuthService.onSignOut = () => events.add('out');
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'token': 't1',
          'user': {'id': 'u1', 'role': 'student'},
        }),
        200,
      ),
    );

    await AuthService.login('a@b.lk', 'secret12', client: client);
    AuthService.logout();
    expect(events, ['in t1']);
    AuthService.signOut();
    expect(events, ['in t1', 'out']);
  });

  test('registers the phone for the signed-in user', () async {
    AuthService.token = 'student-token';
    late http.Request sent;
    await NotificationsService.registerDevice(
      'phone-id',
      client: MockClient((request) async {
        sent = request;
        return http.Response('{"message":"Device registered"}', 201);
      }),
    );
    expect(sent.method, 'POST');
    expect(sent.url.path, '/api/notifications/devices');
    expect(sent.headers['Authorization'], 'Bearer student-token');
    expect(jsonDecode(sent.body), {'installation_id': 'phone-id'});
  });
}
