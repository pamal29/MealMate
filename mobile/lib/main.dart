import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'features/auth/auth_service.dart';
import 'features/auth/secure_session.dart';
import 'features/auth/start_screen.dart';
import 'features/notifications/push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AuthService.store = SecureSession();
  await AuthService.restore();
  runApp(const MealMateApp());
  PushService.start();
}

class MealMateApp extends StatelessWidget {
  const MealMateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MealMate',
      scaffoldMessengerKey: PushService.messenger,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: startScreen(),
    );
  }
}
