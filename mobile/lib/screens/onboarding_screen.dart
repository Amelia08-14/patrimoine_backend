import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme.dart';
import '../widgets/common.dart';
import 'shell.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  Future<void> _go(BuildContext context, {int tab = 0}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_seen', true);
    if (!context.mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 600),
      pageBuilder: (_, __, ___) => Shell(initialIndex: tab),
      transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.of(context).padding;
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/onboarding.jpg', fit: BoxFit.cover)
              .animate()
              .scale(begin: const Offset(1.15, 1.15), end: const Offset(1, 1), duration: 2400.ms, curve: Curves.easeOut),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.35, 0.62, 1],
                colors: [Color(0xEE022229), Color(0x55022229), Color(0xCC022229), Color(0xFF022229)],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(28, pad.top + 24, 28, pad.bottom + 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Image.asset('assets/images/logo_light.png', height: 64)
                    .animate()
                    .fadeIn(duration: 600.ms)
                    .slideY(begin: -0.3),
                const SizedBox(height: 28),
                Text.rich(
                  const TextSpan(children: [
                    TextSpan(text: 'Trouvez le bien\n'),
                    TextSpan(text: 'qui vous ressemble', style: TextStyle(color: AppColors.primary)),
                  ]),
                  style: const TextStyle(
                      color: Colors.white, fontSize: 32, fontWeight: FontWeight.w700, height: 1.2),
                ).animate().fadeIn(delay: 300.ms, duration: 700.ms).slideX(begin: -0.1),
                const SizedBox(height: 14),
                Text(
                  'Achetez, louez ou vendez partout en Algérie : résidentiel, commerces, terrains, industriel et hébergement.',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 14.5, height: 1.5),
                ).animate().fadeIn(delay: 500.ms, duration: 700.ms),
                const Spacer(),
                ...[
                  (Icons.search_rounded, 'Recherchez', 'Des milliers de critères, comme sur le site'),
                  (Icons.add_home_work_rounded, 'Déposez', 'Publiez votre annonce en quelques minutes'),
                  (Icons.sync_rounded, 'Synchronisé', 'Le même compte sur le site et l\'application'),
                ].asMap().entries.map((e) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                            ),
                            child: Icon(e.value.$1, color: AppColors.primary),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(e.value.$2,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                                Text(e.value.$3,
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12.5)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(delay: (700 + e.key * 150).ms).slideY(begin: 0.4)),
                const SizedBox(height: 18),
                GradientButton(
                  label: 'Commencer',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () => _go(context),
                ).animate().fadeIn(delay: 1200.ms).slideY(begin: 0.5),
                const SizedBox(height: 10),
                Center(
                  child: TextButton.icon(
                    onPressed: () => _go(context, tab: 4),
                    icon: const Icon(Icons.person_outline_rounded, color: Colors.white),
                    label: const Text('J\'ai déjà un compte',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  ),
                ).animate().fadeIn(delay: 1400.ms),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
