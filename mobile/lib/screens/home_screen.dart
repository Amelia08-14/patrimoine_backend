import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../data/catalog.dart';
import '../widgets/common.dart';
import '../widgets/property_card.dart';
import 'notifications_screen.dart';
import 'shell.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _page = PageController(viewportFraction: 0.78);
  double _pageValue = 0;

  @override
  void initState() {
    super.initState();
    _page.addListener(() => setState(() => _pageValue = _page.page ?? 0));
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  String _greeting() {
    final h = DateTime.now().hour;
    return h < 18 && h >= 5 ? 'Bonjour' : 'Bonsoir';
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final state = context.watch<AnnouncesState>();
    final top = MediaQuery.of(context).padding.top;
    final featured = state.featured;
    final latest = state.all.take(12).toList();

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => state.load(force: true),
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          // En-tête
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, top + 14, 20, 0),
              child: Row(
                children: [
                  Image.asset('assets/images/mark.png', height: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          auth.isLoggedIn ? '${_greeting()}, ${auth.user!.firstName.isNotEmpty ? auth.user!.firstName : auth.user!.displayName} 👋' : '${_greeting()} 👋',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.secondary),
                        ),
                        const Text('Trouvez le bien idéal en Algérie',
                            style: TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                      ],
                    ),
                  ),
                  if (auth.isLoggedIn) const _BellButton(),
                ],
              ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.2),
            ),
          ),
          // Barre de recherche
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: GestureDetector(
                onTap: () => Shell.of(context)?.openSearch(),
                child: Container(
                  height: 54,
                  padding: const EdgeInsets.only(left: 16, right: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: softShadow,
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search_rounded, color: AppColors.textMuted),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text('Wilaya, commune, type de bien…',
                            style: TextStyle(color: AppColors.textMuted, fontSize: 14)),
                      ),
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const Icon(Icons.tune_rounded, color: Colors.white, size: 21),
                      ),
                    ],
                  ),
                ),
              ).animate().fadeIn(delay: 100.ms, duration: 400.ms).slideY(begin: 0.2),
            ),
          ),
          // Acheter / Louer
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Row(
                children: [
                  Expanded(
                      child: _QuickTile(
                    label: 'Acheter',
                    icon: Icons.key_rounded,
                    gradient: AppColors.primaryGradient,
                    onTap: () => Shell.of(context)?.openSearch(transaction: 'SALE'),
                  )),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _QuickTile(
                    label: 'Louer',
                    icon: Icons.apartment_rounded,
                    gradient: AppColors.darkGradient,
                    onTap: () => Shell.of(context)?.openSearch(transaction: 'RENTAL'),
                  )),
                ],
              ).animate().fadeIn(delay: 180.ms, duration: 400.ms),
            ),
          ),
          // Catégories
          const SliverToBoxAdapter(child: SizedBox(height: 10)),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 98,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (context, i) {
                  final c = categories[i];
                  return GestureDetector(
                    onTap: () => Shell.of(context)?.openSearch(category: c.id),
                    child: SizedBox(
                      width: 76,
                      child: Column(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: c.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Icon(c.icon, color: c.color, size: 28),
                          ),
                          const SizedBox(height: 7),
                          Text(c.label,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.secondary, height: 1.15)),
                        ],
                      ),
                    ),
                  ).animate().fadeIn(delay: (220 + i * 70).ms).scale(begin: const Offset(0.7, 0.7), curve: Curves.easeOutBack);
                },
              ),
            ),
          ),
          // À la une
          SliverToBoxAdapter(
            child: SectionTitle('À la une', action: 'Tout voir', onAction: () => Shell.of(context)?.openSearch()),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 330,
              child: state.loading && state.all.isEmpty
                  ? ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      scrollDirection: Axis.horizontal,
                      itemCount: 3,
                      separatorBuilder: (_, __) => const SizedBox(width: 14),
                      itemBuilder: (_, __) => const SkeletonBox(width: 270, height: 320, radius: 24),
                    )
                  : state.error != null && state.all.isEmpty
                      ? _ErrorRetry(message: state.error!, onRetry: () => state.load(force: true))
                      : PageView.builder(
                          controller: _page,
                          padEnds: false,
                          physics: const BouncingScrollPhysics(),
                          itemCount: featured.length,
                          itemBuilder: (context, i) {
                            // Effet de profondeur : la carte centrale est plus grande.
                            final delta = (_pageValue - i).abs().clamp(0.0, 1.0);
                            final scale = 1 - delta * 0.07;
                            return Padding(
                              padding: EdgeInsets.only(left: i == 0 ? 20 : 7, right: 7, bottom: 10),
                              child: Transform.scale(
                                scale: scale,
                                child: FeaturedCard(announce: featured[i]),
                              ),
                            );
                          },
                        ),
            ),
          ),
          // Bandeau « Confiez votre recherche »
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: _ResearchBanner(),
            ),
          ),
          SliverToBoxAdapter(
            child: SectionTitle('Dernières annonces', action: 'Voir plus', onAction: () => Shell.of(context)?.openSearch()),
          ),
          if (state.loading && state.all.isEmpty)
            SliverList.builder(
              itemCount: 3,
              itemBuilder: (_, __) => const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 7),
                child: SkeletonBox(height: 132, radius: 22),
              ),
            )
          else
            SliverList.builder(
              itemCount: latest.length,
              itemBuilder: (context, i) => ListCard(announce: latest[i], heroPrefix: 'home')
                  .animate()
                  .fadeIn(delay: (60 * (i % 6)).ms, duration: 400.ms)
                  .slideY(begin: 0.15, curve: Curves.easeOut),
            ),
          SliverToBoxAdapter(child: SizedBox(height: navBarSpace(context))),
        ],
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final Gradient gradient;
  final VoidCallback onTap;
  const _QuickTile({required this.label, required this.icon, required this.gradient, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 62,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(gradient: gradient, borderRadius: BorderRadius.circular(18)),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
            const Spacer(),
            const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18),
          ],
        ),
      ),
    );
  }
}

class _ResearchBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        height: 150,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset('assets/images/research.jpg', fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [Color(0xF2003B4A), Color(0x66003B4A)]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Vous ne trouvez pas ?',
                      style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 12.5)),
                  const SizedBox(height: 4),
                  const Text('Confiez-nous votre recherche',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => launchUrl(Uri.parse('${AppConfig.siteUrl}/research'),
                        mode: LaunchMode.externalApplication),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Démarrer',
                              style: TextStyle(color: AppColors.secondary, fontWeight: FontWeight.w700, fontSize: 13)),
                          SizedBox(width: 6),
                          Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.secondary),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 500.ms);
  }
}

class _BellButton extends StatefulWidget {
  const _BellButton();
  @override
  State<_BellButton> createState() => _BellButtonState();
}

class _BellButtonState extends State<_BellButton> {
  int unread = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final n = await NotificationsScreen.unreadCount();
    if (mounted) setState(() => unread = n);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
        _load();
      },
      child: Container(
        width: 46,
        height: 46,
        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: softShadow),
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Icon(Icons.notifications_none_rounded, color: AppColors.secondary),
            if (unread > 0)
              Positioned(
                right: 11,
                top: 11,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: AppColors.danger,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                ).animate(onPlay: (c) => c.repeat(reverse: true)).scale(
                    begin: const Offset(0.8, 0.8), end: const Offset(1.15, 1.15), duration: 900.ms),
              ),
          ],
        ),
      ),
    );
  }
}

class _ErrorRetry extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorRetry({required this.message, required this.onRetry});
  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.wifi_off_rounded,
        title: 'Oups',
        message: message,
        action: TextButton(onPressed: onRetry, child: const Text('Réessayer')),
      );
}
