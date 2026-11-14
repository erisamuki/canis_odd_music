import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/admin_login_screen.dart';
import 'screens/home_screen.dart';

/// Root widget for Canis Odd Music.
///
/// Applies the shared light theme, opens [HomeScreen] initially, and registers
/// `/admin` to display [AdminLoginScreen].
class CanisOddMusicApp extends StatelessWidget {
  const CanisOddMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CANIS ODD MUSIC',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const HomeScreen(),
      routes: {
        '/admin': (_) => const AdminLoginScreen(),
      },
    );
  }
}