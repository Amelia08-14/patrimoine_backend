import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../core/state.dart';
import '../core/theme.dart';
import '../data/catalog.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import '../widgets/property_card.dart';
import 'shell.dart';

class SearchFilters {
  String? transaction; // SALE | RENTAL
  String? category;
  String? type;
  String? wilaya;
  double? minPrice;
  double? maxPrice;
  double? minArea;
  String sort = 'recent';

  int get count => [transaction, category, type, wilaya, minPrice, maxPrice, minArea].where((e) => e != null).length;

  SearchFilters copy() => SearchFilters()
    ..transaction = transaction
    ..category = category
    ..type = type
    ..wilaya = wilaya
    ..minPrice = minPrice
    ..maxPrice = maxPrice
    ..minArea = minArea
    ..sort = sort;
}

String _norm(String s) {
  const from = 'àâäáãéèêëîïíìôöóòõùûüúçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  final lower = s.toLowerCase();
  final b = StringBuffer();
  for (final ch in lower.split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString();
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => SearchScreenState();
}

class SearchScreenState extends State<SearchScreen> {
  final _query = TextEditingController();
  SearchFilters filters = SearchFilters();

  void applyPreset({String? category, String? transaction, String? query}) {
    setState(() {
      filters = SearchFilters()
        ..category = category
        ..transaction = transaction;
      _query.text = query ?? '';
    });
  }

  List<Announce> _results(List<Announce> all) {
    final q = _norm(_query.text.trim());
    final words = q.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final out = all.where((a) {
      if (filters.transaction != null) {
        if (filters.transaction == 'RENTAL' ? a.isSale : !a.isSale) return false;
      }
      if (filters.category != null) {
        final c = a.propertyType?.categoryId;
        final cat = filters.category;
        final matches = c == cat || (cat == 'HOTELIER' && c == 'HEBERGEMENT');
        if (!matches) return false;
      }
      if (filters.type != null && a.propertyTypeId != filters.type) return false;
      if (filters.wilaya != null && _norm(a.wilaya) != _norm(filters.wilaya!)) return false;
      if (filters.minPrice != null && a.price < filters.minPrice!) return false;
      if (filters.maxPrice != null && a.price > filters.maxPrice!) return false;
      if (filters.minArea != null && (a.area ?? a.landArea ?? 0) < filters.minArea!) return false;
      if (words.isNotEmpty) {
        final hay = _norm('${a.title} ${a.typeLabel} ${a.location} ${a.street} ${a.reference} ${a.transactionLabel}');
        if (!words.every(hay.contains)) return false;
      }
      return true;
    }).toList();
    switch (filters.sort) {
      case 'price_asc':
        out.sort((a, b) => a.price.compareTo(b.price));
        break;
      case 'price_desc':
        out.sort((a, b) => b.price.compareTo(a.price));
        break;
    }
    return out;
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<SearchFilters>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FiltersSheet(initial: filters.copy()),
    );
    if (result != null) setState(() => filters = result);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AnnouncesState>();
    final results = _results(state.all);
    final top = MediaQuery.of(context).padding.top;

    return Column(
      children: [
        Container(
          padding: EdgeInsets.fromLTRB(20, top + 12, 20, 12),
          color: AppColors.background,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Rechercher',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.secondary)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _query,
                      onChanged: (_) => setState(() {}),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Wilaya, commune, type, référence…',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () => setState(_query.clear),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: _openFilters,
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const Icon(Icons.tune_rounded, color: Colors.white),
                          if (filters.count > 0)
                            Positioned(
                              right: 6,
                              top: 6,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(color: AppColors.secondary, shape: BoxShape.circle),
                                child: Text('${filters.count}',
                                    style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  children: [
                    for (final t in [null, 'SALE', 'RENTAL'])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoicePill(
                          label: t == null ? 'Tout' : transactionLabels[t]!,
                          selected: filters.transaction == t,
                          onTap: () => setState(() => filters.transaction = t),
                        ),
                      ),
                    Container(width: 1, margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 8), color: AppColors.border),
                    for (final c in categories)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoicePill(
                          label: c.label,
                          icon: c.icon,
                          color: c.color,
                          selected: filters.category == c.id,
                          onTap: () => setState(() {
                            filters.category = filters.category == c.id ? null : c.id;
                            filters.type = null;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 12, 2),
          child: Row(
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: Text(
                  state.loading && state.all.isEmpty ? 'Chargement…' : '${results.length} annonce${results.length > 1 ? 's' : ''}',
                  key: ValueKey(results.length),
                  style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textMuted),
                ),
              ),
              const Spacer(),
              PopupMenuButton<String>(
                initialValue: filters.sort,
                onSelected: (v) => setState(() => filters.sort = v),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'recent', child: Text('Plus récentes')),
                  PopupMenuItem(value: 'price_asc', child: Text('Prix croissant')),
                  PopupMenuItem(value: 'price_desc', child: Text('Prix décroissant')),
                ],
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Row(
                    children: [
                      Icon(Icons.swap_vert_rounded, size: 18, color: AppColors.secondary),
                      SizedBox(width: 4),
                      Text('Trier', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.secondary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => state.load(force: true),
            child: state.loading && state.all.isEmpty
                ? ListView.builder(
                    itemCount: 4,
                    itemBuilder: (_, __) => const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 7),
                      child: SkeletonBox(height: 132, radius: 22),
                    ),
                  )
                : results.isEmpty
                    ? ListView(children: [
                        const SizedBox(height: 40),
                        EmptyState(
                          icon: Icons.search_off_rounded,
                          title: state.error ?? 'Aucune annonce trouvée',
                          message: state.error != null ? null : 'Essayez d\'élargir vos critères de recherche.',
                          action: TextButton(
                            onPressed: () => state.error != null
                                ? state.load(force: true)
                                : setState(() {
                                    filters = SearchFilters();
                                    _query.clear();
                                  }),
                            child: Text(state.error != null ? 'Réessayer' : 'Réinitialiser les filtres'),
                          ),
                        ),
                      ])
                    : ListView.builder(
                        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                        padding: EdgeInsets.only(top: 4, bottom: navBarSpace(context)),
                        itemCount: results.length,
                        itemBuilder: (context, i) => ListCard(announce: results[i], heroPrefix: 'search')
                            .animate()
                            .fadeIn(delay: (40 * (i % 8)).ms, duration: 350.ms)
                            .slideX(begin: 0.08, curve: Curves.easeOut),
                      ),
          ),
        ),
      ],
    );
  }
}

class FiltersSheet extends StatefulWidget {
  final SearchFilters initial;
  const FiltersSheet({super.key, required this.initial});
  @override
  State<FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<FiltersSheet> {
  late SearchFilters f = widget.initial;
  late final _min = TextEditingController(text: f.minPrice?.toStringAsFixed(0) ?? '');
  late final _max = TextEditingController(text: f.maxPrice?.toStringAsFixed(0) ?? '');
  late final _area = TextEditingController(text: f.minArea?.toStringAsFixed(0) ?? '');

  Widget _label(String s) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Text(s, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.secondary, fontSize: 15)),
      );

  @override
  Widget build(BuildContext context) {
    final types = propertyTypes
        .where((t) => f.category == null || t.categoryId == f.category)
        .where((t) => t.categoryId != 'EVENEMENTIEL' && t.categoryId != 'HEBERGEMENT')
        .toList();
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (context, scroll) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(width: 44, height: 5, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(4))),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
              child: Row(
                children: [
                  const Text('Filtres', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.secondary)),
                  const Spacer(),
                  TextButton(
                    onPressed: () => setState(() {
                      f = SearchFilters()..sort = f.sort;
                      _min.clear();
                      _max.clear();
                      _area.clear();
                    }),
                    child: const Text('Réinitialiser'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                children: [
                  _label('Transaction'),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final t in [null, 'SALE', 'RENTAL'])
                      ChoicePill(
                        label: t == null ? 'Tout' : transactionLabels[t]!,
                        selected: f.transaction == t,
                        onTap: () => setState(() => f.transaction = t),
                      ),
                  ]),
                  _label('Catégorie'),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final c in categories)
                      ChoicePill(
                        label: c.label,
                        icon: c.icon,
                        color: c.color,
                        selected: f.category == c.id,
                        onTap: () => setState(() {
                          f.category = f.category == c.id ? null : c.id;
                          f.type = null;
                        }),
                      ),
                  ]),
                  _label('Type de bien'),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final t in types)
                      ChoicePill(
                        label: t.label,
                        selected: f.type == t.id,
                        color: categoryById(t.categoryId)?.color ?? AppColors.primary,
                        onTap: () => setState(() => f.type = f.type == t.id ? null : t.id),
                      ),
                  ]),
                  _label('Wilaya'),
                  DropdownButtonFormField<String?>(
                    initialValue: f.wilaya,
                    isExpanded: true,
                    borderRadius: BorderRadius.circular(16),
                    menuMaxHeight: 400,
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.location_on_outlined)),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Toutes les wilayas')),
                      for (final w in Geo.wilayas) DropdownMenuItem(value: w.name, child: Text('${w.code} - ${w.name}')),
                    ],
                    onChanged: (v) => setState(() => f.wilaya = v),
                  ),
                  _label('Prix (DA)'),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _min,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: 'Minimum'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _max,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: 'Maximum'),
                      ),
                    ),
                  ]),
                  _label('Surface minimum (m²)'),
                  TextField(
                    controller: _area,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(hintText: 'Ex : 100'),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: GradientButton(
                  label: 'Afficher les résultats',
                  onPressed: () {
                    double? p(String s) => double.tryParse(s.replaceAll(RegExp(r'\s'), ''));
                    f.minPrice = p(_min.text);
                    f.maxPrice = p(_max.text);
                    f.minArea = p(_area.text);
                    Navigator.pop(context, f);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
