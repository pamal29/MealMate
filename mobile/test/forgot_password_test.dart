import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mealmate/features/auth/forgot_password_screen.dart';

void main() {
  testWidgets('sends a code, then changes the password', (tester) async {
    final requests = <String, Map<String, dynamic>>{};
    var codeAccepted = false;
    final client = MockClient((request) async {
      requests[request.url.pathSegments.last] =
          jsonDecode(request.body) as Map<String, dynamic>;
      final rejected =
          request.url.path.endsWith('reset-password') && !codeAccepted;
      return http.Response(
        jsonEncode({'message': rejected ? 'That code is wrong' : 'ok'}),
        rejected ? 400 : 200,
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ForgotPasswordScreen(
                    email: 'Me@Example.com',
                    client: client,
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    expect(requests['forgot-password'], {'email': 'me@example.com'});

    // Nothing is sent until the code and password look right.
    await tester.tap(find.text('Change password'));
    await tester.pumpAndSettle();
    expect(find.text('Use at least 6 characters.'), findsOneWidget);
    expect(requests.containsKey('reset-password'), isFalse);

    await tester.enterText(find.byKey(const ValueKey('code')), '12345678');
    await tester.enterText(find.byKey(const ValueKey('password')), 'secret12');
    await tester.tap(find.text('Change password'));
    await tester.pumpAndSettle();
    expect(find.text('That code is wrong'), findsOneWidget);

    codeAccepted = true;
    await tester.tap(find.text('Change password'));
    await tester.pumpAndSettle();
    expect(requests['reset-password'], {
      'email': 'me@example.com',
      'code': '12345678',
      'password': 'secret12',
    });
    expect(find.text('open'), findsOneWidget);
    expect(find.text('Password changed. You can sign in now.'), findsOneWidget);
  });
}
