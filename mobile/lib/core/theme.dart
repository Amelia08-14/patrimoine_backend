import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Charte graphique reprise du site (globals.css + categoryColors.ts).
/// Les couleurs « neutres » (fond, cartes, textes, bordures) suivent le mode clair / sombre.
class AppColors {
  static bool isDark = false;

  static const primary = Color(0xFF00BFA6); // turquoise Patrimoine
  static const navy = Color(0xFF022229); // bande sombre / footer
  static const petrol = Color(0xFF003B4A); // bleu pétrole (fixe)
  static const brandBlue = Color(0xFF0094BD);
  static const logoTeal = Color(0xFF1EC3C3);
  static const danger = Color(0xFFEF4444);

  /// Titres et textes forts : bleu pétrole en clair, blanc cassé en sombre.
  static Color get secondary => isDark ? const Color(0xFFE3F1F0) : petrol;
  static Color get background => isDark ? const Color(0xFF01161B) : const Color(0xFFF5F8F9);
  static Color get surface => isDark ? const Color(0xFF0A2A32) : Colors.white;
  static Color get surfaceAlt => isDark ? const Color(0xFF103640) : const Color(0xFFF1F5F6);
  static Color get text => isDark ? const Color(0xFFE6EEF0) : const Color(0xFF171717);
  static Color get textMuted => isDark ? const Color(0xFF8FA6AC) : const Color(0xFF6B7280);
  static Color get border => isDark ? const Color(0xFF1C4651) : const Color(0xFFE5E7EB);

  static const primaryGradient = LinearGradient(
    colors: [Color(0xFF00BFA6), Color(0xFF0094BD)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const darkGradient = LinearGradient(
    colors: [Color(0xFF003B4A), Color(0xFF022229)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Choix du thème (clair, sombre ou celui du téléphone), mémorisé sur l'appareil.
class ThemeState extends ChangeNotifier {
  ThemeMode mode = ThemeMode.system;

  Future<void> restore() async {
    final p = await SharedPreferences.getInstance();
    mode = switch (p.getString('theme_mode')) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    notifyListeners();
  }

  Future<void> set(ThemeMode m) async {
    mode = m;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('theme_mode', m.name);
  }
}

/// Reconstruit tout l'arbre (en gardant l'état) quand on passe du clair au sombre.
void rebuildAll(BuildContext context) {
  void rebuild(Element el) {
    el.markNeedsBuild();
    el.visitChildren(rebuild);
  }

  (context as Element).visitChildren(rebuild);
}

class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final bg = dark ? const Color(0xFF01161B) : const Color(0xFFF5F8F9);
    final surface = dark ? const Color(0xFF0A2A32) : Colors.white;
    final titles = dark ? const Color(0xFFE3F1F0) : AppColors.petrol;
    final text = dark ? const Color(0xFFE6EEF0) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8FA6AC) : const Color(0xFF6B7280);
    final border = dark ? const Color(0xFF1C4651) : const Color(0xFFE5E7EB);
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        secondary: titles,
        surface: surface,
        onSurface: text,
        brightness: b,
      ),
      scaffoldBackgroundColor: bg,
      canvasColor: surface,
      dividerColor: border,
    );
    final textTheme = GoogleFonts.montserratTextTheme(base.textTheme).apply(
      bodyColor: text,
      displayColor: titles,
    );
    final overlay = dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: titles,
        centerTitle: false,
        systemOverlayStyle: overlay,
        titleTextStyle: GoogleFonts.montserrat(fontSize: 18, fontWeight: FontWeight.w700, color: titles),
      ),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: surface, surfaceTintColor: Colors.transparent),
      dialogTheme: DialogThemeData(backgroundColor: surface, surfaceTintColor: Colors.transparent),
      popupMenuTheme: PopupMenuThemeData(color: surface, surfaceTintColor: Colors.transparent),
      datePickerTheme: DatePickerThemeData(backgroundColor: surface, surfaceTintColor: Colors.transparent),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: border)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        hintStyle: TextStyle(color: muted, fontSize: 14),
        suffixStyle: TextStyle(color: muted, fontWeight: FontWeight.w600),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: GoogleFonts.montserrat(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.petrol,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : null),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.primary : null),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
    );
  }
}

/// Ombre douce utilisée par les cartes (plus discrète en mode sombre).
List<BoxShadow> get softShadow => AppColors.isDark
    ? const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8))]
    : const [BoxShadow(color: Color(0x14003B4A), blurRadius: 24, offset: Offset(0, 10))];
