import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../core/state.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/property_card.dart';
import 'login_screen.dart';
import 'shell.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final favs = context.watch<FavoritesState>();
    final top = MediaQuery.of(context).padding.top;

    Widget content;
    if (!auth.isLoggedIn) {
      content = EmptyState(
        icon: Icons.favorite_rounded,
        title: 'Retrouvez vos coups de cœur',
        message: 'Connectez-vous pour enregistrer des annonces. Vos favoris sont partagés avec le site.',
        action: SizedBox(
          width: 220,
          child: GradientButton(
            label: 'Se connecter',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen())),
          ),
        ),
      );
    } else if (favs.loading && favs.items.isEmpty) {
      content = const Center(child: CircularProgressIndicator(color: AppColors.primary));
    } else if (favs.items.isEmpty) {
      content = EmptyState(
        icon: Icons.favorite_border_rounded,
        title: 'Aucun favori pour l\'instant',
        message: 'Touchez le cœur d\'une annonce pour la retrouver ici.',
        action: TextButton(onPressed: () => Shell.of(context)?.goTo(1), child: const Text('Parcourir les annonces')),
      );
    } else {
      content = RefreshIndicator(
        color: AppColors.primary,
        onRefresh: favs.load,
        child: ListView.builder(
          padding: EdgeInsets.only(bottom: navBarSpace(context)),
          itemCount: favs.items.length,
          itemBuilder: (context, i) {
            final a = favs.items[i];
            return Dismissible(
              key: ValueKey(a.id),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
                padding: const EdgeInsets.only(right: 24),
                decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(22)),
                child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
              ),
              onDismissed: (_) => toggleFavorite(context, a),
              child: ListCard(announce: a, heroPrefix: 'fav')
                  .animate()
                  .fadeIn(delay: (50 * (i % 8)).ms)
                  .slideY(begin: 0.1),
            );
          },
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20, top + 12, 20, 8),
          child: Row(children: [
            const Text('Mes favoris', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.secondary)),
            const SizedBox(width: 10),
            if (favs.items.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)),
                child: Text('${favs.items.length}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
          ]),
        ),
        Expanded(child: content),
      ],
    );
  }
}
