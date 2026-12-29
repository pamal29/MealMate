import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'auth_service.dart';

/// Signs in with the phone's Google account.
///
/// Build with `--dart-define=GOOGLE_CLIENT_ID=...`, the same *web* client ID
/// the backend uses. The browser version needs Google's own button, so this
/// only covers phones.
class GoogleAuth {
  static const _clientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
  static Future<void>? _ready;

  /// Returns false if the user closed the account picker.
  static Future<bool> signIn() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw const AuthException(
        'Google sign-in only works in the Android app. Please use your email and password.',
      );
    }
    if (_clientId.isEmpty) {
      throw const AuthException(
        'Google sign-in is not set up yet. Please use your email and password.',
      );
    }
    try {
      final google = GoogleSignIn.instance;
      await (_ready ??= google.initialize(serverClientId: _clientId));
      // Forget the last account, so the picker always offers a choice.
      await google.signOut();
      final idToken = (await google.authenticate()).authentication.idToken;
      if (idToken == null) {
        throw const AuthException('Google sign-in failed. Please try again.');
      }
      await AuthService.loginWithGoogle(idToken);
      return true;
    } on GoogleSignInException catch (e) {
      // Android also reports some setup mistakes as cancelled, so log them all.
      debugPrint('Google sign-in: $e');
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      throw const AuthException('Google sign-in failed. Please try again.');
    }
  }
}
