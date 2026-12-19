import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/home_screen.dart';
import 'services/birthday_repository.dart';
import 'services/calendar_service.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final preferenze = await SharedPreferences.getInstance();
  runApp(
    CompleanniApp(repository: BirthdayRepository(preferenze)),
  );
}

class CompleanniApp extends StatelessWidget {
  const CompleanniApp({
    super.key,
    required this.repository,
    this.calendarService,
    this.notificationService,
  });

  final BirthdayRepository repository;
  final CalendarService? calendarService;
  final NotificationService? notificationService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Compleanni',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.chiaro,
      darkTheme: AppTheme.scuro,
      themeMode: ThemeMode.system,
      locale: const Locale('it'),
      supportedLocales: const <Locale>[Locale('it')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: HomeScreen(
        repository: repository,
        calendarService: calendarService ?? CalendarService(),
        notificationService: notificationService ?? NotificationService(),
      ),
    );
  }
}
