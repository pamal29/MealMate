import 'package:flutter/material.dart';

import '../admin/admin_dashboard_screen.dart';
import '../home/home_screen.dart';
import '../owner/owner_dashboard_screen.dart';
import 'auth_service.dart';
import 'login_screen.dart';

/// The first screen for whoever is signed in, or the login screen.
Widget startScreen() => AuthService.token == null
    ? const LoginScreen()
    : switch (AuthService.user?['role']) {
        'shop_owner' => const OwnerDashboardScreen(),
        'admin' => const AdminDashboardScreen(),
        _ => const HomeScreen(),
      };
