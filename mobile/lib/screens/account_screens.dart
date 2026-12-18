import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import '../widgets/form_kit.dart';

// ======================================================================
// Mes informations : PUT /users/profile (même route que /profile/info du site)
// ======================================================================

class ProfileInfoScreen extends StatefulWidget {
  const ProfileInfoScreen({super.key});
  @override
  State<ProfileInfoScreen> createState() => _ProfileInfoScreenState();
}

class _ProfileInfoScreenState extends State<ProfileInfoScreen> {
  late final AppUser u;
  String? civility;
  final first = TextEditingController();
  final last = TextEditingController();
  final phone = TextEditingController();
  final landline = TextEditingController();
  final address = TextEditingController();
  Wilaya? wilaya;
  String? commune;
  final company = TextEditingController();
  final rc = TextEditingController();
  final nif = TextEditingController();
  final nis = TextEditingController();
  String? position;
  XFile? logo;
  final currentPwd = TextEditingController();
  final newPwd = TextEditingController();
  final confirmPwd = TextEditingController();
  bool showPwd = false;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    u = context.read<AuthState>().user!;
    final r = u.raw;
    String s(String k) => (r[k] ?? '').toString();
    civility = r['civility']?.toString();
    first.text = s('firstName');
    last.text = s('lastName');
    phone.text = s('phone');
    landline.text = s('landline');
    address.text = s('address');
    company.text = s('companyName');
    rc.text = s('commercialRegister');
    nif.text = s('nif');
    nis.text = s('nis');
    position = r['position']?.toString();
    final town = r['town'];
    if (town is Map) {
      commune = town['nameFr']?.toString();
      final city = town['city'];
      final code = city is Map ? city['code']?.toString().padLeft(2, '0') : null;
      for (final w in Geo.wilayas) {
        if (w.code == code) wilaya = w;
      }
      if (wilaya != null && !(Geo.communes[wilaya!.code] ?? const []).contains(commune)) commune = null;
    }
  }

  Future<void> _save() async {
    if (first.text.trim().isEmpty || last.text.trim().isEmpty) {
      showToast(context, 'Indiquez vos nom et prénom.', error: true);
      return;
    }
    if (newPwd.text.isNotEmpty) {
      if (currentPwd.text.isEmpty) return showToast(context, 'Saisissez votre mot de passe actuel.', error: true);
      if (newPwd.text.length < 8) return showToast(context, 'Le nouveau mot de passe doit faire 8 caractères minimum.', error: true);
      if (newPwd.text != confirmPwd.text) return showToast(context, 'Les deux mots de passe ne correspondent pas.', error: true);
    }
    FocusScope.of(context).unfocus();
    setState(() => saving = true);
    try {
      final form = FormData.fromMap({
        if (civility != null) 'civility': civility,
        'firstName': first.text.trim(),
        'lastName': last.text.trim(),
        'phone': phone.text.trim(),
        'landline': landline.text.trim(),
        'address': address.text.trim(),
        if (wilaya != null && commune != null) ...{'wilaya': int.parse(wilaya!.code).toString(), 'commune': commune},
        if (u.isPro) ...{
          'companyName': company.text.trim(),
          'commercialRegister': rc.text.trim(),
          'nif': nif.text.trim(),
          'nis': nis.text.trim(),
          if (position != null) 'position': position,
        },
        if (newPwd.text.isNotEmpty) ...{'currentPassword': currentPwd.text, 'newPassword': newPwd.text},
      });
      if (logo != null) {
        form.files.add(MapEntry(
          'agencyLogo',
          kIsWeb
              ? MultipartFile.fromBytes(await logo!.readAsBytes(), filename: logo!.name)
              : await MultipartFile.fromFile(logo!.path, filename: logo!.name),
        ));
      }
      final res = await Api.instance.dio.put('/users/profile', data: form);
      if (!mounted) return;
      await context.read<AuthState>().refresh();
      if (!mounted) return;
      final pending = res.data is Map && res.data['pendingRevalidation'] == true;
      showToast(
          context,
          pending
              ? 'Profil enregistré. Il repasse en validation : vous pourrez publier à nouveau une fois revalidé.'
              : 'Profil enregistré');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showToast(context, Api.errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final communes = wilaya == null ? <String>[] : (Geo.communes[wilaya!.code] ?? []);
    final bottom = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      appBar: AppBar(title: const Text('Mes informations')),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + bottom),
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: FormGap.section),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline_rounded, color: Color(0xFFF59E0B)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Comme sur le site, toute modification de votre profil est relue par notre équipe. '
                  'En attendant, vous ne pouvez plus publier d\'annonce ni confier de recherche.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.text, height: 1.4),
                ),
              ),
            ]),
          ),
          FormSection(title: 'Identité', icon: Icons.badge_outlined, children: [
            LabeledField(
              label: 'Civilité',
              child: PillChoices(
                options: const [('M', 'Monsieur'), ('MME', 'Madame')],
                isSelected: (id) => civility == id,
                onTap: (id) => setState(() => civility = id),
              ),
            ),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: LabeledField(label: 'Prénom', required: true, child: TextField(controller: first))),
              const SizedBox(width: 10),
              Expanded(child: LabeledField(label: 'Nom', required: true, child: TextField(controller: last))),
            ]),
            LabeledField(
              label: 'E-mail',
              hint: 'Pour changer d\'adresse, contactez-nous.',
              last: true,
              child: TextField(
                controller: TextEditingController(text: u.email),
                enabled: false,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.alternate_email_rounded)),
              ),
            ),
          ]),
          FormSection(title: 'Coordonnées', icon: Icons.contact_phone_outlined, children: [
            LabeledField(
              label: 'Téléphone mobile',
              child: TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.phone_iphone_rounded)),
              ),
            ),
            LabeledField(
              label: 'Téléphone fixe',
              hint: 'Facultatif',
              child: TextField(
                controller: landline,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.phone_outlined)),
              ),
            ),
            LabeledField(
              label: 'Wilaya',
              child: DropdownButtonFormField<Wilaya>(
                initialValue: wilaya,
                isExpanded: true,
                menuMaxHeight: 420,
                borderRadius: BorderRadius.circular(16),
                decoration: const InputDecoration(hintText: 'Choisir', prefixIcon: Icon(Icons.map_outlined)),
                items: [for (final w in Geo.wilayas) DropdownMenuItem(value: w, child: Text('${w.code} - ${w.name}'))],
                onChanged: (x) => setState(() {
                  wilaya = x;
                  commune = null;
                }),
              ),
            ),
            LabeledField(
              label: 'Commune',
              child: DropdownButtonFormField<String>(
                key: ValueKey(wilaya?.code),
                initialValue: commune,
                isExpanded: true,
                menuMaxHeight: 420,
                borderRadius: BorderRadius.circular(16),
                decoration: const InputDecoration(hintText: 'Choisir', prefixIcon: Icon(Icons.location_city_outlined)),
                items: [for (final c in communes) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: wilaya == null ? null : (x) => setState(() => commune = x),
              ),
            ),
            LabeledField(
              label: 'Adresse',
              last: true,
              child: TextField(controller: address, decoration: const InputDecoration(prefixIcon: Icon(Icons.home_outlined))),
            ),
          ]),
          if (u.isPro)
            FormSection(title: 'Société', icon: Icons.business_rounded, children: [
              Row(children: [
                GestureDetector(
                  onTap: () async {
                    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 90);
                    if (x != null) setState(() => logo = x);
                  },
                  child: Container(
                    width: 74,
                    height: 74,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: logo != null
                        ? FutureBuilder(
                            future: logo!.readAsBytes(),
                            builder: (_, s) => s.hasData ? Image.memory(s.data!, fit: BoxFit.cover) : const SizedBox())
                        : u.avatar != null
                            ? NetImage(u.avatar!, fit: BoxFit.cover)
                            : const Icon(Icons.add_photo_alternate_outlined, color: AppColors.primary),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Logo de l\'agence\nTouchez pour le changer',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.4)),
                ),
              ]),
              const SizedBox(height: FormGap.field),
              LabeledField(label: 'Raison sociale', child: TextField(controller: company)),
              LabeledField(
                label: 'Votre fonction',
                child: PillChoices(
                  options: const [('GERANT', 'Gérant'), ('SERVICE_COMMERCIAL', 'Service commercial')],
                  isSelected: (id) => position == id,
                  onTap: (id) => setState(() => position = id),
                ),
              ),
              LabeledField(label: 'Registre du commerce', child: TextField(controller: rc)),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: LabeledField(label: 'NIF', last: true, child: TextField(controller: nif))),
                const SizedBox(width: 10),
                Expanded(child: LabeledField(label: 'NIS', last: true, child: TextField(controller: nis))),
              ]),
            ]),
          FormSection(
            title: 'Mot de passe',
            icon: Icons.lock_outline_rounded,
            subtitle: 'Laissez vide pour le garder',
            children: [
              LabeledField(
                label: 'Mot de passe actuel',
                child: TextField(controller: currentPwd, obscureText: !showPwd),
              ),
              LabeledField(
                label: 'Nouveau mot de passe',
                child: TextField(
                  controller: newPwd,
                  obscureText: !showPwd,
                  decoration: InputDecoration(
                    hintText: '8 caractères minimum',
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => showPwd = !showPwd),
                      icon: Icon(showPwd ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                    ),
                  ),
                ),
              ),
              LabeledField(
                label: 'Confirmer',
                last: true,
                child: TextField(controller: confirmPwd, obscureText: !showPwd),
              ),
            ],
          ),
          const SizedBox(height: 6),
          GradientButton(label: 'Enregistrer', icon: Icons.check_rounded, loading: saving, onPressed: _save),
        ],
      ),
    );
  }
}

// ======================================================================
// Mes points : solde, packs, commandes, historique (mêmes routes que le site)
// ======================================================================

class PointsScreen extends StatefulWidget {
  const PointsScreen({super.key});
  @override
  State<PointsScreen> createState() => _PointsScreenState();
}

class _PointsScreenState extends State<PointsScreen> {
  Map<String, dynamic>? balance;
  List<Map<String, dynamic>> packs = [];
  List<Map<String, dynamic>> purchases = [];
  List<Map<String, dynamic>> history = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<Map<String, dynamic>> _list(dynamic d) => [for (final e in (d as List? ?? const [])) (e as Map).cast<String, dynamic>()];

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        Api.instance.dio.get('/points/balance'),
        Api.instance.dio.get('/offer-packs'),
        Api.instance.dio.get('/points/purchases'),
        Api.instance.dio.get('/points/history'),
      ]);
      balance = (r[0].data as Map).cast<String, dynamic>();
      packs = _list(r[1].data).where((p) => p['kind'] == 'POINTS').toList();
      purchases = _list(r[2].data);
      history = _list(r[3].data);
    } catch (e) {
      if (mounted) showToast(context, Api.errorMessage(e), error: true);
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _buy(Map<String, dynamic> pack) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _PurchaseSheet(pack: pack),
    );
    if (ok == true) {
      setState(() => loading = true);
      _load();
    }
  }

  Future<void> _addReceipt(Map<String, dynamic> p) async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1920, imageQuality: 85);
    if (x == null) return;
    try {
      final form = FormData()
        ..files.add(MapEntry(
          'receipt',
          kIsWeb
              ? MultipartFile.fromBytes(await x.readAsBytes(), filename: x.name)
              : await MultipartFile.fromFile(x.path, filename: x.name),
        ));
      await Api.instance.dio.put('/points/purchases/${p['id']}/receipt', data: form);
      if (!mounted) return;
      showToast(context, 'Reçu envoyé');
      _load();
    } catch (e) {
      if (mounted) showToast(context, Api.errorMessage(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pts = (balance?['points'] as num?)?.toInt() ?? 0;
    final exp = DateTime.tryParse((balance?['expirationDate'] ?? '').toString());
    return Scaffold(
      appBar: AppBar(title: const Text('Mes points')),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 30 + MediaQuery.of(context).padding.bottom),
                children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(gradient: AppColors.darkGradient, borderRadius: BorderRadius.circular(26)),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Solde', style: TextStyle(color: Colors.white.withValues(alpha: 0.7))),
                          const SizedBox(height: 4),
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: pts.toDouble()),
                            duration: const Duration(milliseconds: 900),
                            curve: Curves.easeOutCubic,
                            builder: (_, v, _) => Text('${v.round()} points',
                                style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
                          ),
                          if (exp != null)
                            Text(
                              balance?['expired'] == true
                                  ? 'Expirés le ${DateFormat('d MMM yyyy', 'fr').format(exp)}'
                                  : 'Valables jusqu\'au ${DateFormat('d MMM yyyy', 'fr').format(exp)}',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12.5),
                            ),
                        ]),
                      ),
                      const Icon(Icons.stars_rounded, color: AppColors.primary, size: 54),
                    ]),
                  ).animate().fadeIn().scale(begin: const Offset(0.96, 0.96)),
                  const SizedBox(height: 10),
                  Text(
                    '1 point = remonter une annonce ou une recherche en tête · 2 points / jour = annonce à la une.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                  ),
                  const SizedBox(height: 18),
                  const SectionTitle('Acheter des points'),
                  const SizedBox(height: 8),
                  for (final p in packs)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        leading: CircleAvatar(
                          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                          child: Text('${p['points']}',
                              style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800, fontSize: 13)),
                        ),
                        title: Text((p['title'] ?? p['key']).toString(),
                            style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.secondary)),
                        subtitle: Text('${p['points']} points · ${formatNumber((p['price'] as num?) ?? 0)} DA'),
                        trailing: FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                          onPressed: () => _buy(p),
                          child: const Text('Acheter'),
                        ),
                      ),
                    ),
                  if (purchases.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const SectionTitle('Mes commandes'),
                    const SizedBox(height: 8),
                    for (final p in purchases) _purchase(p),
                  ],
                  if (history.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const SectionTitle('Utilisation'),
                    const SizedBox(height: 8),
                    for (final h in history) _usage(h),
                  ],
                ],
              ),
            ),
    );
  }

  static const _purchaseStatus = {
    'PENDING': ('En attente', Color(0xFFF59E0B)),
    'VALIDATED': ('Validée', Color(0xFF22C55E)),
    'REJECTED': ('Refusée', Color(0xFFEF4444)),
  };

  Widget _purchase(Map<String, dynamic> p) {
    final st = _purchaseStatus[p['status']] ?? ((p['status'] ?? '').toString(), AppColors.textMuted);
    final d = DateTime.tryParse((p['createdAt'] ?? '').toString());
    final hasReceipt = (p['receiptUrl'] ?? '').toString().isNotEmpty;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${p['points']} points · ${formatNumber((p['price'] as num?) ?? 0)} DA',
                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.secondary)),
            Text(
              [if (d != null) DateFormat('d MMM yyyy', 'fr').format(d), _payLabel(p['paymentMethod']?.toString())]
                  .whereType<String>()
                  .join(' · '),
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            if (p['status'] == 'PENDING' && !hasReceipt)
              TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                onPressed: () => _addReceipt(p),
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: const Text('Ajouter le reçu'),
              ),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: st.$2.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
          child: Text(st.$1, style: TextStyle(color: st.$2, fontWeight: FontWeight.w700, fontSize: 11.5)),
        ),
      ]),
    );
  }

  Widget _usage(Map<String, dynamic> h) {
    final d = DateTime.tryParse((h['usageDate'] ?? h['createdAt'] ?? '').toString());
    final a = h['announce'];
    final label = switch (h['action']) {
      'FEATURE' => 'Mise à la une',
      'BOOST' || 'REFRESH' => 'Remontée en tête',
      _ => (h['action'] ?? 'Utilisation').toString(),
    };
    final what = a is Map ? (a['title'] ?? a['reference'] ?? '').toString() : (h['research'] != null ? 'Recherche confiée' : '');
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(h['action'] == 'FEATURE' ? Icons.star_rounded : Icons.rocket_launch_outlined, color: AppColors.primary),
      title: Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.secondary)),
      subtitle: Text([what, if (d != null) DateFormat('d MMM yyyy', 'fr').format(d)].where((e) => e.isNotEmpty).join(' · '),
          maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Text('-${h['pointsUsed']}', style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w800)),
    );
  }
}

const _payMethods = [
  ('CCP', 'CCP', Icons.account_balance_wallet_outlined),
  ('VIREMENT', 'Virement bancaire', Icons.account_balance_outlined),
  ('BARIDIMOB', 'BaridiMob', Icons.phone_android_rounded),
  ('SUR_PLACE', 'Sur place (agence)', Icons.storefront_outlined),
];

String? _payLabel(String? id) {
  for (final m in _payMethods) {
    if (m.$1 == id) return m.$2;
  }
  return null;
}

class _PurchaseSheet extends StatefulWidget {
  final Map<String, dynamic> pack;
  const _PurchaseSheet({required this.pack});
  @override
  State<_PurchaseSheet> createState() => _PurchaseSheetState();
}

class _PurchaseSheetState extends State<_PurchaseSheet> {
  String method = 'CCP';
  XFile? receipt;
  bool sending = false;

  Future<void> _send() async {
    setState(() => sending = true);
    try {
      final form = FormData.fromMap({'pack': widget.pack['key'], 'paymentMethod': method});
      if (receipt != null) {
        form.files.add(MapEntry(
          'receipt',
          kIsWeb
              ? MultipartFile.fromBytes(await receipt!.readAsBytes(), filename: receipt!.name)
              : await MultipartFile.fromFile(receipt!.path, filename: receipt!.name),
        ));
      }
      await Api.instance.dio.post('/points/purchase', data: form);
      if (!mounted) return;
      showToast(context, 'Commande envoyée : vos points seront crédités après vérification du paiement.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showToast(context, Api.errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pack;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 16 + MediaQuery.of(context).padding.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Acheter ${p['points']} points', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.secondary)),
        const SizedBox(height: 4),
        Text('Montant à régler : ${formatNumber((p['price'] as num?) ?? 0)} DA',
            style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
        const SizedBox(height: 18),
        LabeledField(
          label: 'Moyen de paiement',
          child: Column(children: [
            for (final m in _payMethods)
              GestureDetector(
                onTap: () => setState(() => method = m.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: method == m.$1 ? AppColors.primary.withValues(alpha: 0.1) : AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: method == m.$1 ? AppColors.primary : Colors.transparent, width: 1.5),
                  ),
                  child: Row(children: [
                    Icon(m.$3, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(child: Text(m.$2, style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.secondary))),
                    if (method == m.$1) const Icon(Icons.check_circle_rounded, color: AppColors.primary),
                  ]),
                ),
              ),
          ]),
        ),
        LabeledField(
          label: 'Reçu de paiement',
          hint: 'Facultatif : vous pourrez l\'ajouter plus tard',
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () async {
              final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1920, imageQuality: 85);
              if (x != null) setState(() => receipt = x);
            },
            icon: Icon(receipt == null ? Icons.upload_file_rounded : Icons.check_circle_rounded),
            label: Text(receipt == null ? 'Joindre une photo du reçu' : receipt!.name, overflow: TextOverflow.ellipsis),
          ),
        ),
        GradientButton(label: 'Confirmer la commande', icon: Icons.check_rounded, loading: sending, onPressed: _send),
      ]),
    );
  }
}

// ======================================================================
// Statistiques : GET /users/me/stats (mêmes compteurs que /profile/stats)
// ======================================================================

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});
  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  Map<String, dynamic>? s;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.instance.dio.get('/users/me/stats');
      s = (r.data as Map).cast<String, dynamic>();
      error = null;
    } catch (e) {
      error = Api.errorMessage(e);
    }
    if (mounted) setState(() {});
  }

  int _n(dynamic v) => (v as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) {
    final calls = (s?['calls'] as Map?) ?? const {};
    final by = {...((calls['byChannel'] as Map?) ?? const {}), 'EMAIL': s?['emails']};
    final tiles = [
      ('Vues de vos annonces', _n(s?['announceClicks']), Icons.visibility_outlined, AppColors.primary),
      ('Contacts reçus', _n(calls['total']), Icons.call_outlined, AppColors.brandBlue),
      ('E-mails', _n(s?['emails']), Icons.mail_outline_rounded, const Color(0xFF8B5CF6)),
      ('Messages', _n(s?['internalMessages']), Icons.chat_bubble_outline_rounded, const Color(0xFFF59E0B)),
      if (s?['boutiqueFollowers'] != null)
        ('Abonnés boutique', _n(s?['boutiqueFollowers']), Icons.storefront_outlined, const Color(0xFF22C55E)),
      if (s?['reports'] != null) ('Signalements', _n(s?['reports']), Icons.flag_outlined, AppColors.danger),
    ];
    const channels = [
      ('CALL', 'Appels', Icons.call_rounded, Color(0xFF0094BD)),
      ('WHATSAPP', 'WhatsApp', Icons.chat_rounded, Color(0xFF25D366)),
      ('VIBER', 'Viber', Icons.phone_in_talk_rounded, Color(0xFF7360F2)),
      ('TELEGRAM', 'Telegram', Icons.send_rounded, Color(0xFF229ED9)),
      ('EMAIL', 'E-mail', Icons.mail_rounded, Color(0xFF8B5CF6)),
    ];
    final maxCh = channels.map((c) => _n(by[c.$1])).fold<int>(1, (a, b) => b > a ? b : a);
    return Scaffold(
      appBar: AppBar(title: const Text('Statistiques')),
      body: s == null && error == null
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : error != null
              ? EmptyState(
                  icon: Icons.bar_chart_rounded,
                  title: 'Statistiques indisponibles',
                  message: error,
                  action: TextButton(onPressed: _load, child: const Text('Réessayer')),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.35,
                      children: [
                        for (var i = 0; i < tiles.length; i++)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Icon(tiles[i].$3, color: tiles[i].$4),
                              const Spacer(),
                              TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: tiles[i].$2.toDouble()),
                                duration: const Duration(milliseconds: 900),
                                curve: Curves.easeOutCubic,
                                builder: (_, v, _) => Text(formatNumber(v.round()),
                                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.secondary)),
                              ),
                              Text(tiles[i].$1, style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                            ]),
                          ).animate().fadeIn(delay: (60 * i).ms).slideY(begin: 0.1),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const SectionTitle('Contacts par canal'),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(22)),
                      child: Column(children: [
                        for (final c in channels)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(children: [
                              Icon(c.$3, color: c.$4, size: 20),
                              const SizedBox(width: 10),
                              SizedBox(width: 78, child: Text(c.$2, style: TextStyle(color: AppColors.text, fontSize: 13))),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween(begin: 0, end: _n(by[c.$1]) / maxCh),
                                    duration: const Duration(milliseconds: 900),
                                    curve: Curves.easeOutCubic,
                                    builder: (_, v, _) => LinearProgressIndicator(
                                      value: v,
                                      minHeight: 10,
                                      color: c.$4,
                                      backgroundColor: AppColors.surfaceAlt,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: 34,
                                child: Text('${_n(by[c.$1])}',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.secondary)),
                              ),
                            ]),
                          ),
                      ]),
                    ),
                  ]),
                ),
    );
  }
}
