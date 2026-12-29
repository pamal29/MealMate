import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import 'notifications_service.dart';

/// Phone alerts through Firebase, on Android only.
///
/// Needs `android/app/google-services.json` from the Firebase project. Without
/// it the app works as before, with no alerts.
class PushService {
  /// Shows alerts that arrive while the app is open, which Android does not.
  static final messenger = GlobalKey<ScaffoldMessengerState>();

  static Future<void> _last = Future.value();

  static Future<void> start() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Firebase.initializeApp();
    } catch (e) {
      debugPrint('Push notifications are off: $e');
      return;
    }
    final messaging = FirebaseMessaging.instance;

    // Fires after every register(), and whenever Firebase changes the ID.
    messaging.onRegistered.listen((installationId) {
      if (AuthService.token == null) return;
      _run(() => NotificationsService.registerDevice(installationId));
    }, onError: (Object e) => debugPrint('Push notifications: $e'));

    AuthService.onSignIn = () => _run(() async {
      await messaging.requestPermission();
      await messaging.register();
    });
    // Stops this phone's alerts, so the next person does not get them.
    AuthService.onSignOut = () => _run(messaging.unregister);
    FirebaseMessaging.onMessage.listen((message) {
      final alert = message.notification;
      // The owner dashboard already announces new orders itself.
      if (alert == null || message.data['type'] == 'new_order') return;
      messenger.currentState?.showSnackBar(
        SnackBar(content: Text('${alert.title}: ${alert.body}')),
      );
    });

    if (AuthService.token != null) AuthService.onSignIn!();
  }

  /// Runs one step at a time, so a quick sign-out and sign-in stay in order.
  /// Alerts are an extra: a failure is logged and never interrupts the user.
  static void _run(Future<void> Function() step) {
    _last = _last.then((_) => step()).catchError((Object e) {
      debugPrint('Push notifications: $e');
    });
  }
}
