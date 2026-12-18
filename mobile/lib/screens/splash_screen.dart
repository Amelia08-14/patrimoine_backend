import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/state.dart';
import '../data/deposit_schema.dart';
import '../core/theme.dart';
import 'onboarding_screen.dart';
import 'shell.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final auth = context.read<AuthState>();
    final favs = context.read<FavoritesState>();
    final announces = context.read<AnnouncesState>();
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      Geo.load(),
      Opts.load(),
      auth.restore(),
      Future.delayed(const Duration(milliseconds: 1600)),
    ]);
    announces.load();
    if (auth.isLoggedIn) favs.load();
    if (!mounted) return;
    final seen = prefs.getBool('onboarding_seen') ?? false;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 600),
      pageBuilder: (_, __, ___) => seen ? const Shell() : const OnboardingScreen(),
      transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.darkGradient),
        alignment: Alignment.center,
        child: Image.asset('assets/images/logo_light.png', width: 190)
            .animate()
            .fadeIn(duration: 700.ms)
            .scale(begin: const Offset(0.8, 0.8), curve: Curves.easeOutBack, duration: 900.ms)
            .then(delay: 200.ms)
            .shimmer(duration: 1100.ms, color: AppColors.primary.withValues(alpha: 0.6)),
      ),
    );
  }
}
