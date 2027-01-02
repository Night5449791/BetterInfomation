import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_miuix/miuix.dart';

import 'src/bridge.dart';
import 'src/shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BetterInfoApp());
}

class BetterInfoApp extends StatelessWidget {
  const BetterInfoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MiuixThemeController(
      colorSchemeMode: MiuixColorSchemeMode.monetSystem,
      child: Builder(
        builder: (context) {
          final theme = MiuixTheme.of(context);
          return MaterialApp(
            title: 'Better Information',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              useMaterial3: true,
              brightness: theme.brightness,
              colorScheme: ColorScheme.fromSeed(
                seedColor: theme.colors.primary,
                brightness: theme.brightness,
              ),
              scaffoldBackgroundColor: theme.colors.background,
            ),
            locale: const Locale('zh', 'CN'),
            supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => Material(
              type: MaterialType.transparency,
              child: child ?? const SizedBox.shrink(),
            ),
            home: HomeShell(bridge: Bridge()),
          );
        },
      ),
    );
  }
}
