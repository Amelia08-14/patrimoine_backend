import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'login_screen.dart';
import 'my_announces_screen.dart';
import 'notifications_screen.dart';
import 'shell.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _site(String path) =>
      launchUrl(Uri.parse('${AppConfig.siteUrl}$path'), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final favs = context.watch<FavoritesState>();
    if (!auth.isLoggedIn) return const LoginScreen(embedded: true);
    final u = auth.user!;
    final top = MediaQuery.of(context).padding.top;
    final announces = (u.raw['announces'] as List?) ?? [];

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: auth.refresh,
      child: ListView(
        padding: EdgeInsets.only(bottom: navBarSpace(context)),
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(20, top + 18, 20, 26),
            decoration: const BoxDecoration(
              gradient: AppColors.darkGradient,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
            ),
            child: Column(children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(gradient: AppColors.primaryGradient, shape: BoxShape.circle),
                  child: CircleAvatar(
                    radius: 34,
                    backgroundColor: AppColors.secondary,
                    backgroundImage: u.avatar != null ? NetworkImage(u.avatar!) : null,
                    child: u.avatar == null
                        ? Text(u.displayName.substring(0, 1).toUpperCase(),
                            style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700))
                        : null,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(u.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(u.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12.5)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(u.isPro ? Icons.verified_rounded : Icons.person_rounded, size: 14, color: AppColors.primary),
                        const SizedBox(width: 5),
                        Text(u.isPro ? 'Compte professionnel' : 'Compte particulier',
                            style: const TextStyle(color: AppColors.primary, fontSize: 11.5, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ]),
                ),
              ]),
              const SizedBox(height: 22),
              Row(children: [
                _Stat('${announces.length}', 'Annonces'),
                _Stat('${favs.ids.length}', 'Favoris'),
                _Stat('${u.points}', 'Points'),
              ]),
            ]),
          ).animate().fadeIn(duration: 400.ms),
          const SizedBox(height: 18),
          _Group(children: [
            _Item(Icons.home_work_outlined, 'Mes annonces', 'Suivez et gérez vos annonces',
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyAnnouncesScreen()))),
            _Item(Icons.add_home_outlined, 'Déposer une annonce', 'Publiez un nouveau bien', () => Shell.of(context)?.goTo(2)),
            _Item(Icons.notifications_none_rounded, 'Notifications', 'Validations, messages, alertes',
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()))),
          ]),
          _Group(children: [
            _Item(Icons.manage_accounts_outlined, 'Mon profil', 'Informations et documents (sur le site)', () => _site('/profile/info')),
            _Item(Icons.stars_outlined, 'Mes points', 'Boostez vos annonces (sur le site)', () => _site('/profile/points')),
            _Item(Icons.bar_chart_rounded, 'Statistiques', 'Vues, appels, contacts (sur le site)', () => _site('/profile/stats')),
            _Item(Icons.travel_explore_rounded, 'Confier une recherche', 'Nous cherchons pour vous', () => _site('/research')),
          ]),
          _Group(children: [
            _Item(Icons.help_outline_rounded, 'Aide et FAQ', null, () => _site('/faq')),
            _Item(Icons.mail_outline_rounded, 'Nous contacter', null, () => _site('/contact')),
            _Item(Icons.description_outlined, 'Conditions d\'utilisation', null, () => _site('/cgu')),
            _Item(Icons.shield_outlined, 'Confidentialité', null, () => _site('/confidentialite')),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                foregroundColor: AppColors.danger,
                side: BorderSide(color: AppColors.danger.withValues(alpha: 0.4)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () async {
                await auth.logout();
                favs.clear();
                if (context.mounted) showToast(context, 'Vous êtes déconnecté(e).');
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Se déconnecter', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 16),
          const Center(
            child: Text('Patrimoine Immobilier • v1.0.0', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  const _Stat(this.value, this.label);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Column(children: [
            Text(value, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
            Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11.5)),
          ]),
        ),
      );
}

class _Group extends StatelessWidget {
  final List<Widget> children;
  const _Group({required this.children});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 64, color: AppColors.border),
            children[i],
          ],
        ]),
      ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.1);
}

class _Item extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  const _Item(this.icon, this.title, this.subtitle, this.onTap);
  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.primary, size: 21),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.secondary, fontSize: 14.5)),
        subtitle: subtitle == null ? null : Text(subtitle!, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
      );
}
