import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/config.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import '../widgets/property_card.dart';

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
                                    Text('${a.views} vues', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                                  ]),
                                ),
                                ListCard(
                                  announce: a,
                                  heroPrefix: 'mine',
                                  trailing: PopupMenuButton<String>(
                                    icon: const Icon(Icons.more_horiz_rounded, color: AppColors.secondary),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    onSelected: (v) {
                                      if (v == 'delete') _delete(a);
                                      if (v == 'edit') {
                                        launchUrl(Uri.parse('${AppConfig.siteUrl}/profile/announces'),
                                            mode: LaunchMode.externalApplication);
                                      }
                                      if (v == 'view') openAnnounce(context, a, heroPrefix: 'mine');
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(value: 'view', child: Text('Voir')),
                                      PopupMenuItem(value: 'edit', child: Text('Modifier sur le site')),
                                      PopupMenuItem(value: 'delete', child: Text('Supprimer', style: TextStyle(color: AppColors.danger))),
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
