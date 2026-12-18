import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import '../widgets/form_kit.dart';
import '../widgets/property_card.dart';
import 'my_researches_screen.dart' show confirmPoints;

const statusLabels = {
  'VALIDATED': ('En ligne', Color(0xFF22C55E)),
  'WAITING_VALIDATION': ('En attente de validation', Color(0xFFF59E0B)),
  'REJECTED': ('Refusée', Color(0xFFEF4444)),
  'ARCHIVED': ('Archivée', Color(0xFF6B7280)),
  'DRAFT': ('Brouillon', Color(0xFF6B7280)),
};

class MyAnnouncesScreen extends StatefulWidget {
  const MyAnnouncesScreen({super.key});
  @override
  State<MyAnnouncesScreen> createState() => _MyAnnouncesScreenState();
}

class _MyAnnouncesScreenState extends State<MyAnnouncesScreen> {
  List<Announce> items = [];
  bool loading = true;
  String? filter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await Api.instance.dio.get('/announces/user/my-announces');
      items = (res.data as List).map((e) => Announce((e as Map).cast<String, dynamic>())).toList();
    } catch (e) {
      if (mounted) showToast(context, Api.errorMessage(e), error: true);
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _delete(Announce a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Supprimer l\'annonce ?'),
        content: Text('« ${a.title} » sera supprimée définitivement, sur l\'application et sur le site.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.instance.dio.delete('/announces/${a.id}');
      setState(() => items.removeWhere((e) => e.id == a.id));
      if (mounted) showToast(context, 'Annonce supprimée');
    } catch (e) {
      if (mounted) showToast(context, Api.errorMessage(e), error: true);
    }
  }

  Future<void> _boost(Announce a) async {
    final ok = await confirmPoints(context,
        title: 'Remonter l\'annonce ?', message: 'Elle repassera en tête des résultats, sur l\'app et sur le site.', cost: 1);
    if (!ok || !mounted) return;
    try {
      await Api.instance.dio.put('/points/announces/${a.id}/boost');
      if (!mounted) return;
      context.read<AuthState>().refresh().ignore();
      showToast(context, 'Annonce remontée en tête');
      _load();
    } catch (e) {
      if (mounted) showToast(context, Api.errorMessage(e), error: true);
    }
  }

  Future<void> _feature(Announce a) async {
    var days = 7;
    final go = await showModalBottomSheet<bool>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 16 + MediaQuery.of(ctx).padding.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Mettre à la une', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.secondary)),
            const SizedBox(height: 6),
            Text('L\'annonce apparaît dans « À la une » sur l\'accueil de l\'app et du site. 2 points par jour.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
            const SizedBox(height: 16),
            CounterField(label: 'Durée (jours)', value: days, onChanged: (x) => set(() => days = x.clamp(1, 30))),
            Text('Coût : ${days * 2} points', style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            GradientButton(label: 'Mettre à la une', icon: Icons.star_rounded, onPressed: () => Navigator.pop(ctx, true)),
          ]),
        ),
      ),
    );
    if (go != true || !mounted) return;
    try {
      await Api.instance.dio.post('/points/announces/${a.id}/feature', data: {
        'days': days,
        'startDate': DateTime.now().toIso8601String(),
      });
      if (!mounted) return;
      context.read<AuthState>().refresh().ignore();
      showToast(context, 'Annonce mise à la une pour $days jours');
      _load();
    } catch (e) {
      if (mounted) showToast(context, Api.errorMessage(e), error: true);
    }
  }

  /// Modification rapide (titre, description, prix) : PATCH /announces/:id, comme le site.
  /// L'annonce repasse en attente de validation.
  Future<void> _edit(Announce a) async {
    final t = TextEditingController(text: a.title);
    final d = TextEditingController(text: (a.raw['shortDescription'] ?? '').toString());
    final p = TextEditingController(text: a.price > 0 ? a.price.toStringAsFixed(0) : '');
    var negotiable = a.raw['priceType'] == 'NEGOTIABLE';
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 16 + MediaQuery.of(ctx).padding.bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Modifier l\'annonce', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.secondary)),
              const SizedBox(height: 6),
              Text('Après modification, l\'annonce repasse en validation avant d\'être remise en ligne.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
              const SizedBox(height: 16),
              LabeledField(label: 'Titre', child: TextField(controller: t, maxLength: 80)),
              LabeledField(
                label: a.type == 'RENTAL' ? 'Loyer mensuel' : 'Prix',
                child: TextField(
                  controller: p,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(suffixText: (a.priceUnit ?? '').contains('M2') ? 'DA/m²' : 'DA'),
                ),
              ),
              ToggleField(label: 'Prix négociable', value: negotiable, onChanged: (x) => set(() => negotiable = x)),
              const SizedBox(height: 8),
              LabeledField(
                label: 'Description',
                child: TextField(controller: d, maxLines: 6, maxLength: 2000),
              ),
              GradientButton(label: 'Enregistrer', icon: Icons.check_rounded, onPressed: () => Navigator.pop(ctx, true)),
            ]),
          ),
        ),
      ),
    );
    if (saved != true || !mounted) return;
    try {
      await Api.instance.dio.patch('/announces/${a.id}', data: {
        'title': t.text.trim(),
        'shortDescription': d.text.trim(),
        if (double.tryParse(p.text.replaceAll(' ', '')) != null) 'price': double.parse(p.text.replaceAll(' ', '')),
        'priceUnit': (a.priceUnit ?? 'DA').contains('M2') ? 'DA_M2' : 'DA',
        'priceType': negotiable ? 'NEGOTIABLE' : 'FIXED',
      });
      if (!mounted) return;
      showToast(context, 'Modifications envoyées : l\'annonce repasse en validation');
      _load();
    } catch (e) {
      if (mounted) showToast(context, Api.errorMessage(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = filter == null ? items : items.where((a) => a.status == filter).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Mes annonces')),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : Column(children: [
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoicePill(
                          label: 'Toutes (${items.length})', selected: filter == null, onTap: () => setState(() => filter = null)),
                    ),
                    for (final s in ['VALIDATED', 'WAITING_VALIDATION', 'REJECTED', 'ARCHIVED'])
                      if (items.any((a) => a.status == s))
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoicePill(
                            label: '${statusLabels[s]!.$1} (${items.where((a) => a.status == s).length})',
                            color: statusLabels[s]!.$2,
                            selected: filter == s,
                            onTap: () => setState(() => filter = s),
                          ),
                        ),
                  ],
                ),
              ),
              Expanded(
                child: shown.isEmpty
                    ? const EmptyState(
                        icon: Icons.home_work_outlined,
                        title: 'Aucune annonce',
                        message: 'Déposez votre première annonce depuis l\'onglet « Déposer ».',
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.builder(
                          padding: const EdgeInsets.only(top: 6, bottom: 30),
                          itemCount: shown.length,
                          itemBuilder: (context, i) {
                            final a = shown[i];
                            final st = statusLabels[a.status] ?? (a.status, AppColors.textMuted);
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                                  child: Row(children: [
                                    Container(width: 8, height: 8, decoration: BoxDecoration(color: st.$2, shape: BoxShape.circle)),
                                    const SizedBox(width: 6),
                                    Text(st.$1, style: TextStyle(color: st.$2, fontWeight: FontWeight.w700, fontSize: 12)),
                                    const Spacer(),
                                    Icon(Icons.visibility_outlined, size: 14, color: AppColors.textMuted),
                                    const SizedBox(width: 4),
                                    Text('${a.views} vues', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                                  ]),
                                ),
                                ListCard(
                                  announce: a,
                                  heroPrefix: 'mine',
                                  trailing: PopupMenuButton<String>(
                                    icon: Icon(Icons.more_horiz_rounded, color: AppColors.secondary),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    onSelected: (v) {
                                      if (v == 'delete') _delete(a);
                                      if (v == 'edit') _edit(a);
                                      if (v == 'boost') _boost(a);
                                      if (v == 'feature') _feature(a);
                                      if (v == 'view') openAnnounce(context, a, heroPrefix: 'mine');
                                    },
                                    itemBuilder: (_) => [
                                      const PopupMenuItem(value: 'view', child: Text('Voir')),
                                      const PopupMenuItem(value: 'edit', child: Text('Modifier')),
                                      if (a.status == 'VALIDATED') ...[
                                        const PopupMenuItem(value: 'boost', child: Text('Remonter en tête · 1 point')),
                                        const PopupMenuItem(value: 'feature', child: Text('Mettre à la une')),
                                      ],
                                      const PopupMenuItem(
                                          value: 'delete', child: Text('Supprimer', style: TextStyle(color: AppColors.danger))),
                                    ],
                                  ),
                                ),
                              ],
                            ).animate().fadeIn(delay: (40 * (i % 8)).ms);
                          },
                        ),
                      ),
              ),
            ]),
    );
  }
}
