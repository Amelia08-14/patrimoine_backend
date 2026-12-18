import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'core/state.dart';
import 'core/theme.dart';
import 'screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr');
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final theme = ThemeState();
  await theme.restore();
  runApp(PatrimoineApp(theme: theme));
}

class PatrimoineApp extends StatelessWidget {
  final ThemeState theme;
  const PatrimoineApp({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: theme),
        ChangeNotifierProvider(create: (_) => AuthState()),
        ChangeNotifierProvider(create: (_) => FavoritesState()),
        ChangeNotifierProvider(create: (_) => AnnouncesState()),
      ],
      child: Consumer<ThemeState>(
        builder: (_, t, _) => MaterialApp(
          title: 'Patrimoine Immobilier',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: t.mode,
          themeAnimationDuration: Duration.zero,
          locale: const Locale('fr'),
          supportedLocales: const [Locale('fr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => _ThemeSync(child: child!),
          home: const SplashScreen(),
        ),
      ),
    );
  }
}

/// Garde [AppColors.isDark] aligné sur le thème affiché et met à jour les barres système.
class _ThemeSync extends StatefulWidget {
  final Widget child;
  const _ThemeSync({required this.child});
  @override
  State<_ThemeSync> createState() => _ThemeSyncState();
}

class _ThemeSyncState extends State<_ThemeSync> {
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark != AppColors.isDark) {
      AppColors.isDark = dark;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) rebuildAll(context);
      });
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.surface,
        systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      ),
      child: widget.child,
    );
  }
}
