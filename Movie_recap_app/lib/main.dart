import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'core/l10n/generated/app_localizations.dart';
import 'core/theme/app_theme.dart';
import 'data/services/app_state.dart';
import 'features/onboarding/get_started_page.dart';
import 'features/recent/recent_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppState.init();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState()..load(),
      child: const RecapApp(),
    ),
  );
}

class RecapApp extends StatelessWidget {
  const RecapApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return MaterialApp(
      title: 'Movie Recap',
      debugShowCheckedModeBanner: false,
      theme: state.dark ? AppTheme.dark : AppTheme.light,
      locale: Locale(state.lang),
      supportedLocales: const [
        Locale('en'),
        Locale('my'),
        Locale('zh'),
      ],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: state.onboarded ? const RecentPage() : const GetStartedPage(),
    );
  }
}