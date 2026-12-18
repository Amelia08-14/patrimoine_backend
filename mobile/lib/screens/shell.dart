import 'package:material_ui/material_ui.dart';

import '../widgets/liquid_nav_bar.dart';
import 'deposit_screen.dart';
import 'favorites_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'search_screen.dart';

/// Écran principal : 5 onglets et la barre de navigation liquide.
class Shell extends StatefulWidget {
  final int initialIndex;
  const Shell({super.key, this.initialIndex = 0});

  static ShellState? of(BuildContext context) => context.findAncestorStateOfType<ShellState>();

  @override
  State<Shell> createState() => ShellState();
}

class ShellState extends State<Shell> {
  late int index = widget.initialIndex;
  final searchKey = GlobalKey<SearchScreenState>();

  void goTo(int i) => setState(() => index = i);

  /// Ouvre l'onglet Recherche avec un filtre déjà appliqué (catégorie, transaction, texte).
  void openSearch({String? category, String? transaction, String? query}) {
    setState(() => index = 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      searchKey.currentState?.applyPreset(category: category, transaction: transaction, query: query);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      const HomeScreen(),
      SearchScreen(key: searchKey),
      const DepositScreen(),
      const FavoritesScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: List.generate(pages.length, (i) {
          final active = i == index;
          return IgnorePointer(
            ignoring: !active,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 300),
              opacity: active ? 1 : 0,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
                offset: active ? Offset.zero : const Offset(0, 0.03),
                child: TickerMode(enabled: active, child: pages[i]),
              ),
            ),
          );
        }),
      ),
      bottomNavigationBar: LiquidNavBar(
        index: index,
        onTap: goTo,
        items: const [
          LiquidNavItem(Icons.home_outlined, Icons.home_rounded, 'Accueil'),
          LiquidNavItem(Icons.search_rounded, Icons.search_rounded, 'Rechercher'),
          LiquidNavItem(Icons.add_circle_outline_rounded, Icons.add_rounded, 'Déposer'),
          LiquidNavItem(Icons.favorite_border_rounded, Icons.favorite_rounded, 'Favoris'),
          LiquidNavItem(Icons.person_outline_rounded, Icons.person_rounded, 'Compte'),
        ],
      ),
    );
  }
}

/// Espace à laisser en bas des listes pour ne pas passer sous la barre de navigation.
double navBarSpace(BuildContext context) => 110 + MediaQuery.of(context).padding.bottom;
