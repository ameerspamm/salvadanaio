import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SalvadanaioApp());
}

class SalvadanaioApp extends StatelessWidget {
  const SalvadanaioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Salvadanaio',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.chiaro,
      darkTheme: AppTheme.scuro,
      themeMode: ThemeMode.system,
      home: const HomeScreen(),
    );
  }
}
