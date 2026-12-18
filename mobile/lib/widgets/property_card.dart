import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/state.dart';
import '../core/theme.dart';
import '../data/catalog.dart';
import '../data/models.dart';
import '../screens/detail_screen.dart';
import '../screens/login_screen.dart';
import 'common.dart';

void openAnnounce(BuildContext context, Announce a, {String heroPrefix = ''}) {
  Navigator.of(context).push(PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 450),
    reverseTransitionDuration: const Duration(milliseconds: 350),
    pageBuilder: (_, __, ___) => DetailScreen(announce: a, heroTag: '$heroPrefix${a.id}'),
    transitionsBuilder: (_, anim, __, child) => FadeTransition(
      opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
      child: child,
    ),
  ));
}

Future<void> toggleFavorite(BuildContext context, Announce a) async {
  final auth = context.read<AuthState>();
  if (!auth.isLoggedIn) {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const LoginScreen()));
    if (ok != true || !context.mounted) return;
  }
  try {
    await context.read<FavoritesState>().toggle(a);
  } catch (_) {
    if (context.mounted) showToast(context, "Impossible de modifier vos favoris.", error: true);
  }
}

class FavoriteButton extends StatelessWidget {
  final Announce announce;
  final double size;
  const FavoriteButton({super.key, required this.announce, this.size = 38});

  @override
  Widget build(BuildContext context) {
    final fav = context.select<FavoritesState, bool>((f) => f.isFav(announce.id));
    return GestureDetector(
      onTap: () => toggleFavorite(context, announce),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.95), shape: BoxShape.circle),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.elasticOut), child: c),
          child: Icon(
            fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            key: ValueKey(fav),
            size: size * 0.5,
            color: fav ? AppColors.danger : AppColors.secondary,
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;
  const _Badge(this.text, this.color);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
        child: Text(text,
            style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.3)),
      );
}

/// Grande carte (carrousel « À la une »).
class FeaturedCard extends StatelessWidget {
  final Announce announce;
  final double width;
  const FeaturedCard({super.key, required this.announce, this.width = 270});

  @override
  Widget build(BuildContext context) {
    final a = announce;
    final cat = a.category;
    return GestureDetector(
      onTap: () => openAnnounce(context, a, heroPrefix: 'feat'),
      child: Container(
        width: width,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: softShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Hero(
                      tag: 'feat${a.id}',
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                        child: NetImage(a.cover),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: _Badge(a.transactionLabel, a.isSale ? AppColors.primary : AppColors.secondary),
                  ),
                  Positioned(right: 10, top: 10, child: FavoriteButton(announce: a)),
                  if (a.keySpecs.isNotEmpty)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 22, 12, 10),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xCC022229)],
                          ),
                        ),
                        child: Text(
                          a.keySpecs.join('  •  '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(cat?.icon ?? Icons.home_work_rounded, size: 14, color: cat?.color ?? defaultCategoryColor),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(a.typeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: cat?.color ?? defaultCategoryColor)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(a.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.location_on_rounded, size: 14, color: AppColors.primary),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(a.location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(formatPrice(a),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.secondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Carte horizontale (listes).
class ListCard extends StatelessWidget {
  final Announce announce;
  final String heroPrefix;
  final Widget? trailing;
  const ListCard({super.key, required this.announce, this.heroPrefix = 'list', this.trailing});

  @override
  Widget build(BuildContext context) {
    final a = announce;
    final cat = a.category;
    return GestureDetector(
      onTap: () => openAnnounce(context, a, heroPrefix: heroPrefix),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: softShadow,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 112,
              height: 112,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Hero(
                      tag: '$heroPrefix${a.id}',
                      child: ClipRRect(borderRadius: BorderRadius.circular(16), child: NetImage(a.cover)),
                    ),
                  ),
                  Positioned(
                    left: 6,
                    top: 6,
                    child: _Badge(a.transactionLabel, a.isSale ? AppColors.primary : AppColors.secondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          a.typeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.w700, color: cat?.color ?? defaultCategoryColor),
                        ),
                      ),
                      trailing ?? FavoriteButton(announce: a, size: 32),
                    ],
                  ),
                  Text(a.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.25)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.location_on_rounded, size: 13, color: AppColors.primary),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(a.location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                      ),
                    ],
                  ),
                  if (a.keySpecs.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(a.keySpecs.join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, color: AppColors.secondary, fontWeight: FontWeight.w500)),
                  ],
                  const SizedBox(height: 6),
                  Text(formatPrice(a),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.secondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
