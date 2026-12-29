import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'features/auth/login_screen.dart';
import 'features/notifications/push_service.dart';

void main() {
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
      home: const LoginScreen(),
    );
  }
}
