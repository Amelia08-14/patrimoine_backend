import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../data/catalog.dart';
import '../widgets/common.dart';
import 'research_screen.dart';

const researchStatus = {
  'VALIDATED': ('En ligne', Color(0xFF22C55E)),
  'PENDING': ('En attente de validation', Color(0xFFF59E0B)),
  'REJECTED': ('Refusée', Color(0xFFEF4444)),
};

/// « Mes recherches » : les recherches confiées depuis l'app ou le site (GET /entrusted-research/mine).
class MyResearchesScreen extends StatefulWidget {
  const MyResearchesScreen({super.key});
  @override
  State<MyResearchesScreen> createState() => _MyResearchesScreenState();
}

class _MyResearchesScreenState extends State<MyResearchesScreen> {
  List<Map<String, dynamic>> items = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await Api.instance.dio.get('/entrusted-research/mine');
      items = [for (final e in res.data as List) (e as Map).cast<String, dynamic>()];
    } catch (e) {
      if (mounted) showToast(context, Api.errorMessage(e), error: true);
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _boost(Map<String, dynamic> r) async {
    final ok = await confirmPoints(context,
        title: 'Remonter la recherche ?', message: 'Elle repassera en tête des demandes, sur l\'app et sur le site.', cost: 1);
    if (!ok || !mounted) return;
    try {
      await Api.instance.dio.put('/points/researches/${r['id']}/boost');
      if (!mounted) return;
      context.read<AuthState>().refresh().ignore();
      showToast(context, 'Recherche remontée en tête');
      _load();
    } catch (e) {
      if (mounted) showToast(context, Api.errorMessage(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mes recherches')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ResearchScreen()));
          _load();
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nouvelle recherche', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : items.isEmpty
              ? const EmptyState(
                  icon: Icons.travel_explore_rounded,
                  title: 'Aucune recherche',
                  message: 'Confiez-nous votre recherche : les propriétaires et agences qui ont le bien vous contactent.',
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                    itemCount: items.length,
                    itemBuilder: (_, i) => _card(items[i]).animate().fadeIn(delay: (50 * (i % 8)).ms).slideY(begin: 0.08),
                  ),
                ),
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final st = researchStatus[r['status']] ?? ((r['status'] ?? '').toString(), AppColors.textMuted);
    final cat = categoryById(r['realEstateType']?.toString());
    final created = DateTime.tryParse((r['createdAt'] ?? '').toString());
    final place = [r['cityName'], ...((r['townNames'] as List?) ?? const [])].whereType<String>().join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: st.$2.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
            child: Text(st.$1, style: TextStyle(color: st.$2, fontWeight: FontWeight.w700, fontSize: 11.5)),
          ),
          const SizedBox(width: 8),
          Text(r['transaction'] == 'RENTAL' ? 'Location' : 'Achat',
              style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600, fontSize: 12)),
          const Spacer(),
          if (created != null)
            Text(DateFormat('d MMM yyyy', 'fr').format(created), style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ]),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(cat?.icon ?? Icons.travel_explore_rounded, color: cat?.color ?? AppColors.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              (r['title'] ?? '').toString().isNotEmpty ? r['title'].toString() : researchTypesLabel(r),
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: AppColors.secondary),
            ),
          ),
        ]),
        if ((r['title'] ?? '').toString().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 28),
            child: Text(researchTypesLabel(r), style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
          ),
        const SizedBox(height: 10),
        Wrap(spacing: 14, runSpacing: 6, children: [
          _info(Icons.payments_outlined, researchBudgetLabel(r)),
          if (place.isNotEmpty) _info(Icons.place_outlined, place),
          if (r['minSurface'] != null || r['maxSurface'] != null)
            _info(Icons.square_foot_rounded,
                '${r['minSurface'] ?? '–'} à ${r['maxSurface'] ?? '–'} m²'),
        ]),
        if (r['status'] == 'REJECTED' && (r['statusReason'] ?? '').toString().isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.danger.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
            child: Text('Motif : ${r['statusReason']}', style: const TextStyle(color: AppColors.danger, fontSize: 12.5)),
          ),
        if (r['status'] == 'VALIDATED') ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () => _boost(r),
              icon: const Icon(Icons.rocket_launch_outlined, size: 18),
              label: const Text('Remonter en tête · 1 point', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _info(IconData icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: AppColors.primary),
        const SizedBox(width: 4),
        Flexible(child: Text(text, style: TextStyle(fontSize: 12.5, color: AppColors.text))),
      ]);
}

/// Confirmation avant de dépenser des points (même règle que le site).
Future<bool> confirmPoints(BuildContext context, {required String title, required String message, required int cost}) async {
  final balance = context.read<AuthState>().user?.points ?? 0;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(title),
      content: Text('$message\n\nCoût : $cost point${cost > 1 ? 's' : ''} · solde actuel : $balance point${balance > 1 ? 's' : ''}.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Confirmer'),
        ),
      ],
    ),
  );
  return ok == true;
}
