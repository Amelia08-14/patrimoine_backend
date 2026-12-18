import 'dart:io';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/config.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../data/catalog.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import 'login_screen.dart';
import 'shell.dart';

/// Dépôt d'annonce simplifié en 5 étapes. L'annonce est envoyée au même backend que le site
/// (POST /announces) et passe en « attente de validation » comme depuis le site.
class DepositScreen extends StatefulWidget {
  const DepositScreen({super.key});
  @override
  State<DepositScreen> createState() => _DepositScreenState();
}

class _ContactInput {
  final phone = TextEditingController();
  bool whatsapp = true;
  bool viber = false;
}

class _DepositScreenState extends State<DepositScreen> {
  final _pages = PageController();
  int step = 0;
  static const steps = ['Le bien', 'Adresse', 'Détails', 'Prix', 'Photos'];

  // Étape 1
  String transaction = 'SALE';
  String? category;
  String? type;
  // Étape 2
  Wilaya? wilaya;
  String? commune;
  final address = TextEditingController();
  final maps = TextEditingController();
  // Étape 3
  final area = TextEditingController();
  final land = TextEditingController();
  String? typology;
  int rooms = 0;
  int baths = 0;
  int floors = 0;
  String? state;
  final Map<String, Set<String>> equipments = {};
  // Étape 4
  final price = TextEditingController();
  String priceUnit = 'DA';
  bool negotiable = false;
  final title = TextEditingController();
  final description = TextEditingController();
  // Étape 5
  final List<XFile> photos = [];
  int mainPhoto = 0;
  final List<_ContactInput> contacts = [_ContactInput()];

  bool sending = false;
  double progress = 0;
  bool done = false;

  bool get isLand => category == 'TERRAIN_FONCIER';
  bool get isResidential => category == 'RESIDENTIEL';

  @override
  void initState() {
    super.initState();
    final phone = context.read<AuthState>().user?.raw['phone']?.toString();
    if (phone != null) contacts.first.phone.text = phone;
  }

  String? _validate(int s) {
    switch (s) {
      case 0:
        if (type == null) return 'Choisissez le type de bien.';
        break;
      case 1:
        if (wilaya == null) return 'Choisissez la wilaya.';
        if (commune == null) return 'Choisissez la commune.';
        if (address.text.trim().length < 5) return 'Indiquez le quartier ou l\'adresse (5 caractères min.).';
        break;
      case 2:
        final a = double.tryParse((isLand ? land.text : area.text).replaceAll(',', '.'));
        if (a == null || a <= 0) return 'Indiquez la surface.';
        break;
      case 3:
        final p = double.tryParse(price.text.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.'));
        if (p == null || p <= 0) return 'Indiquez le prix.';
        if (title.text.trim().length < 5) return 'Donnez un titre à votre annonce.';
        break;
      case 4:
        if (photos.isEmpty) return 'Ajoutez au moins une photo.';
        if (contacts.any((c) => c.phone.text.replaceAll(RegExp(r'\D'), '').length < 9)) {
          return 'Indiquez un numéro de téléphone valide.';
        }
        break;
    }
    return null;
  }

  void _next() {
    final err = _validate(step);
    if (err != null) {
      showToast(context, err, error: true);
      return;
    }
    FocusScope.of(context).unfocus();
    if (step == steps.length - 1) {
      _submit();
      return;
    }
    setState(() => step++);
    _pages.animateToPage(step, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
  }

  void _back() {
    if (step == 0) return;
    setState(() => step--);
    _pages.animateToPage(step, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
  }

  double _finalPrice() {
    var p = double.parse(price.text.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.'));
    // Même conversion que le site : 1 million de centimes = 10 000 DA, 1 milliard = 10 000 000 DA.
    if (priceUnit == 'MILLION') p *= 10000;
    if (priceUnit == 'MILLIARD') p *= 10000000;
    return p;
  }

  Future<void> _submit() async {
    setState(() {
      sending = true;
      progress = 0;
    });
    try {
      final files = <MultipartFile>[];
      final meta = <Map<String, dynamic>>[];
      for (var i = 0; i < photos.length; i++) {
        final x = photos[i];
        final name = 'mobile_${DateTime.now().millisecondsSinceEpoch}_$i${_ext(x.name)}';
        files.add(kIsWeb
            ? MultipartFile.fromBytes(await x.readAsBytes(), filename: name)
            : await MultipartFile.fromFile(x.path, filename: name));
        meta.add({'filename': name, 'category': 'general', 'isMain': i == mainPhoto});
      }
      final surface = (isLand ? land.text : area.text).replaceAll(',', '.');
      final form = FormData.fromMap({
        'transactionType': transaction,
        'propertyType': type,
        'city': wilaya!.name,
        'commune': commune,
        'address': address.text.trim(),
        if (maps.text.trim().isNotEmpty) 'mapsLink': maps.text.trim(),
        'title': title.text.trim(),
        'shortDescription': description.text.trim(),
        'area': surface,
        if (isLand) 'landArea': surface,
        if (!isLand && land.text.trim().isNotEmpty) 'landArea': land.text.replaceAll(',', '.'),
        'rooms': '$rooms',
        if (rooms > 0) 'bedrooms': '$rooms',
        if (baths > 0) 'nbBathrooms': '$baths',
        if (floors > 0) 'floorCount': '$floors',
        if (typology != null) 'typology': typology,
        if (state != null) 'state': state,
        for (final e in equipments.entries)
          if (e.value.isNotEmpty) e.key: jsonEncode(e.value.toList()),
        'price': _finalPrice().toStringAsFixed(0),
        'priceUnit': priceUnit,
        'priceType': negotiable ? 'NEGOTIABLE' : 'FIXED',
        'imagesMetadata': jsonEncode(meta),
        'contacts': jsonEncode(contacts
            .map((c) => {
                  'phone': c.phone.text.trim(),
                  'hasWhatsapp': c.whatsapp,
                  'hasViber': c.viber,
                  'hasTelegram': false,
                })
            .toList()),
      });
      form.files.addAll(files.map((f) => MapEntry('images', f)));
      await Api.instance.dio.post(
        '/announces',
        data: form,
        options: Options(sendTimeout: const Duration(minutes: 10), receiveTimeout: const Duration(minutes: 5)),
        onSendProgress: (sent, total) {
          if (total > 0 && mounted) setState(() => progress = sent / total);
        },
      );
      if (!mounted) return;
      context.read<AuthState>().refresh().ignore();
      setState(() => done = true);
    } catch (e) {
      if (mounted) showToast(context, Api.errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  String _ext(String name) {
    final i = name.lastIndexOf('.');
    return i >= 0 ? name.substring(i).toLowerCase() : '.jpg';
  }

  void _reset() {
    setState(() {
      step = 0;
      done = false;
      type = null;
      category = null;
      wilaya = null;
      commune = null;
      for (final c in [address, maps, area, land, price, title, description]) {
        c.clear();
      }
      typology = null;
      rooms = baths = floors = 0;
      state = null;
      equipments.clear();
      photos.clear();
      mainPhoto = 0;
    });
    _pages.jumpToPage(0);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final top = MediaQuery.of(context).padding.top;

    if (!auth.isLoggedIn) {
      return EmptyState(
        icon: Icons.add_home_work_rounded,
        title: 'Déposez votre annonce',
        message: 'Connectez-vous pour publier un bien. Il sera visible sur l\'application et sur le site.',
        action: SizedBox(
          width: 220,
          child: GradientButton(
            label: 'Se connecter',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen())),
          ),
        ),
      );
    }

    if (done) {
      return EmptyState(
        icon: Icons.celebration_rounded,
        title: 'Annonce envoyée !',
        message: 'Elle sera en ligne dès sa validation par notre équipe. Vous recevrez une notification.',
        action: Column(children: [
          SizedBox(width: 240, child: GradientButton(label: 'Déposer une autre annonce', onPressed: _reset)),
          TextButton(onPressed: () => Shell.of(context)?.goTo(0), child: const Text('Retour à l\'accueil')),
        ]),
      ).animate().fadeIn().scale(begin: const Offset(0.85, 0.85), curve: Curves.easeOutBack);
    }

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20, top + 12, 20, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: step > 0
                    ? IconButton(
                        key: const ValueKey('back'),
                        onPressed: _back,
                        icon: const Icon(Icons.arrow_back_rounded, color: AppColors.secondary),
                      )
                    : const SizedBox(key: ValueKey('nb'), width: 0),
              ),
              const Expanded(
                child: Text('Déposer une annonce',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.secondary)),
              ),
              Text('${step + 1}/${steps.length}',
                  style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 12),
            // Stepper animé
            Row(
              children: List.generate(steps.length, (i) {
                final active = i <= step;
                return Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOutCubic,
                      height: 6,
                      margin: const EdgeInsets.only(right: 5),
                      decoration: BoxDecoration(
                        gradient: active ? AppColors.primaryGradient : null,
                        color: active ? null : AppColors.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(steps[i],
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: i == step ? FontWeight.w700 : FontWeight.w500,
                          color: i == step ? AppColors.secondary : AppColors.textMuted,
                        )),
                  ]),
                );
              }),
            ),
          ]),
        ),
        Expanded(
          child: PageView(
            controller: _pages,
            physics: const NeverScrollableScrollPhysics(),
            children: [_stepType(), _stepAddress(), _stepDetails(), _stepPrice(), _stepPhotos()]
                .map((w) => ListView(
                      padding: EdgeInsets.fromLTRB(20, 10, 20, navBarSpace(context) + 70),
                      children: [w],
                    ))
                .toList(),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, navBarSpace(context) - 20),
          child: sending
              ? Column(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 10,
                      backgroundColor: AppColors.border,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('Envoi en cours… ${(progress * 100).round()} %',
                      style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.secondary)),
                ])
              : GradientButton(
                  label: step == steps.length - 1 ? 'Publier l\'annonce' : 'Continuer',
                  icon: step == steps.length - 1 ? Icons.check_rounded : Icons.arrow_forward_rounded,
                  onPressed: _next,
                ),
        ),
      ],
    );
  }

  Widget _h(String s, {String? hint}) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.secondary, fontSize: 15)),
          if (hint != null) Text(hint, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ]),
      );

  Widget _stepType() {
    final types = mobileDepositTypes.map(propertyTypeById).whereType<PropertyType>().where((t) => t.categoryId == category).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _h('Vous souhaitez'),
      Row(children: [
        for (final t in const [('SALE', 'Vendre', Icons.sell_rounded), ('RENTAL', 'Louer', Icons.key_rounded)])
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => transaction = t.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: EdgeInsets.only(right: t.$1 == 'SALE' ? 10 : 0),
                padding: const EdgeInsets.symmetric(vertical: 18),
                decoration: BoxDecoration(
                  gradient: transaction == t.$1 ? AppColors.primaryGradient : null,
                  color: transaction == t.$1 ? null : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: transaction == t.$1 ? Colors.transparent : AppColors.border),
                ),
                child: Column(children: [
                  Icon(t.$3, color: transaction == t.$1 ? Colors.white : AppColors.primary, size: 28),
                  const SizedBox(height: 6),
                  Text(t.$2,
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: transaction == t.$1 ? Colors.white : AppColors.secondary)),
                ]),
              ),
            ),
          ),
      ]),
      _h('Catégorie'),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.4,
        children: [
          for (final c in categories.where((c) => c.id != 'HOTELIER'))
            GestureDetector(
              onTap: () => setState(() {
                category = c.id;
                type = null;
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: category == c.id ? c.color.withValues(alpha: 0.12) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: category == c.id ? c.color : AppColors.border, width: category == c.id ? 2 : 1),
                ),
                child: Row(children: [
                  Icon(c.icon, color: c.color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(c.label,
                        maxLines: 2,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: AppColors.secondary)),
                  ),
                ]),
              ),
            ),
        ],
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 300),
        child: category == null
            ? const SizedBox(width: double.infinity)
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _h('Type de bien'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final t in types)
                    ChoicePill(
                      label: t.label,
                      icon: iconForType(t.id),
                      color: categoryById(category)?.color ?? AppColors.primary,
                      selected: type == t.id,
                      onTap: () => setState(() => type = t.id),
                    ),
                ]),
              ]),
      ),
      const SizedBox(height: 16),
      _SiteHint(),
    ]);
  }

  Widget _stepAddress() {
    final communes = wilaya == null ? <String>[] : (Geo.communes[wilaya!.code] ?? []);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _h('Wilaya'),
      DropdownButtonFormField<Wilaya>(
        initialValue: wilaya,
        isExpanded: true,
        menuMaxHeight: 420,
        borderRadius: BorderRadius.circular(16),
        decoration: const InputDecoration(hintText: 'Choisir', prefixIcon: Icon(Icons.map_outlined)),
        items: [for (final w in Geo.wilayas) DropdownMenuItem(value: w, child: Text('${w.code} - ${w.name}'))],
        onChanged: (v) => setState(() {
          wilaya = v;
          commune = null;
        }),
      ),
      _h('Commune'),
      DropdownButtonFormField<String>(
        key: ValueKey(wilaya?.code),
        initialValue: commune,
        isExpanded: true,
        menuMaxHeight: 420,
        borderRadius: BorderRadius.circular(16),
        decoration: const InputDecoration(hintText: 'Choisir', prefixIcon: Icon(Icons.location_city_outlined)),
        items: [for (final c in communes) DropdownMenuItem(value: c, child: Text(c))],
        onChanged: wilaya == null ? null : (v) => setState(() => commune = v),
      ),
      _h('Quartier / adresse'),
      TextField(
        controller: address,
        decoration: const InputDecoration(hintText: 'Ex : Cité des Annassers, rue…', prefixIcon: Icon(Icons.signpost_outlined)),
      ),
      _h('Lien Google Maps', hint: 'Facultatif'),
      TextField(
        controller: maps,
        keyboardType: TextInputType.url,
        decoration: const InputDecoration(hintText: 'https://maps.google.com/…', prefixIcon: Icon(Icons.link_rounded)),
      ),
    ]);
  }

  Widget _counter(String label, int value, ValueChanged<int> onChanged) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.secondary))),
          IconButton(
            onPressed: value > 0 ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove_circle_outline_rounded),
            color: AppColors.primary,
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: SizedBox(
              key: ValueKey(value),
              width: 28,
              child: Text('$value', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
          ),
          IconButton(
            onPressed: () => onChanged(value + 1),
            icon: const Icon(Icons.add_circle_outline_rounded),
            color: AppColors.primary,
          ),
        ]),
      );

  Widget _stepDetails() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _h(isLand ? 'Surface du terrain (m²)' : 'Surface (m²)'),
      TextField(
        controller: isLand ? land : area,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(hintText: 'Ex : 120', prefixIcon: Icon(Icons.square_foot_rounded)),
      ),
      if (!isLand) ...[
        if (type == 'VILLA' || type == 'VILLA_COMMERCIALE') ...[
          _h('Surface du terrain (m²)', hint: 'Facultatif'),
          TextField(
            controller: land,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(hintText: 'Ex : 400', prefixIcon: Icon(Icons.landscape_outlined)),
          ),
        ],
        if (isResidential) ...[
          _h('Typologie'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in ['F1', 'F2', 'F3', 'F4', 'F5', 'F6', 'F7+'])
              ChoicePill(label: t, selected: typology == t, onTap: () => setState(() => typology = typology == t ? null : t)),
          ]),
        ],
        _h('Composition'),
        if (isResidential) _counter('Chambres', rooms, (v) => setState(() => rooms = v)),
        if (isResidential) _counter('Salles de bain', baths, (v) => setState(() => baths = v)),
        _counter(type == 'VILLA' || type == 'DUPLEX' || type == 'TRIPLEX' ? 'Nombre d\'étages' : 'Étage', floors,
            (v) => setState(() => floors = v)),
        _h('État du bien'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in const [('NEUF', 'Neuf'), ('RENOVE', 'Rénové'), ('BON_ETAT', 'Bon état')])
            ChoicePill(label: s.$2, selected: state == s.$1, onTap: () => setState(() => state = state == s.$1 ? null : s.$1)),
        ]),
        _h('Équipements', hint: 'Touchez pour sélectionner'),
        for (final group in depositEquipments.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in group.value)
                ChoicePill(
                  label: e.$2,
                  icon: e.$3,
                  selected: equipments[group.key]?.contains(e.$1) ?? false,
                  onTap: () => setState(() {
                    final set = equipments.putIfAbsent(group.key, () => {});
                    set.contains(e.$1) ? set.remove(e.$1) : set.add(e.$1);
                  }),
                ),
            ]),
          ),
      ],
    ]);
  }

  Widget _stepPrice() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _h(transaction == 'RENTAL' ? 'Loyer mensuel' : 'Prix de vente'),
      TextField(
        controller: price,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(hintText: 'Montant', prefixIcon: Icon(Icons.payments_outlined)),
      ),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final u in const [('DA', 'DA'), ('MILLION', 'Millions (centimes)'), ('MILLIARD', 'Milliards (centimes)')])
          ChoicePill(label: u.$2, selected: priceUnit == u.$1, onTap: () => setState(() => priceUnit = u.$1)),
      ]),
      Builder(builder: (_) {
        final p = double.tryParse(price.text.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.'));
        if (p == null || p <= 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text('Soit ${formatNumber(_finalPrice())} DA',
              style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
        );
      }),
      const SizedBox(height: 8),
      SwitchListTile(
        value: negotiable,
        onChanged: (v) => setState(() => negotiable = v),
        contentPadding: EdgeInsets.zero,
        activeThumbColor: AppColors.primary,
        title: const Text('Prix négociable', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.secondary)),
      ),
      _h('Titre de l\'annonce'),
      TextField(
        controller: title,
        maxLength: 80,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: 'Ex : ${propertyTypeById(type)?.label ?? 'Appartement'} lumineux avec vue'),
      ),
      _h('Description'),
      TextField(
        controller: description,
        maxLines: 6,
        maxLength: 2000,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Décrivez votre bien : atouts, environnement, accès…'),
      ),
    ]);
  }

  Future<void> _pick() async {
    final picked = await ImagePicker().pickMultiImage(imageQuality: 85, maxWidth: 1920, maxHeight: 1920, limit: 30);
    if (picked.isEmpty) return;
    setState(() => photos.addAll(picked.take(30 - photos.length)));
  }

  Widget _stepPhotos() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _h('Photos', hint: 'Jusqu\'à 30 photos. Touchez une photo pour en faire la couverture.'),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8),
        itemCount: photos.length + 1,
        itemBuilder: (_, i) {
          if (i == photos.length) {
            return GestureDetector(
              onTap: _pick,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.5), width: 1.5),
                ),
                child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.add_a_photo_outlined, color: AppColors.primary),
                  SizedBox(height: 4),
                  Text('Ajouter', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 12)),
                ]),
              ),
            );
          }
          final isMain = i == mainPhoto;
          return GestureDetector(
            onTap: () => setState(() => mainPhoto = i),
            child: Stack(fit: StackFit.expand, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: kIsWeb ? Image.network(photos[i].path, fit: BoxFit.cover) : Image.file(File(photos[i].path), fit: BoxFit.cover),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isMain ? AppColors.primary : Colors.transparent, width: 3),
                ),
              ),
              if (isMain)
                Positioned(
                  left: 6,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(10)),
                    child: const Text('Couverture', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                  ),
                ),
              Positioned(
                right: 4,
                top: 4,
                child: GestureDetector(
                  onTap: () => setState(() {
                    photos.removeAt(i);
                    if (mainPhoto >= photos.length) mainPhoto = 0;
                  }),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                    child: const Icon(Icons.close_rounded, color: Colors.white, size: 15),
                  ),
                ),
              ),
            ]),
          ).animate().fadeIn().scale(begin: const Offset(0.8, 0.8));
        },
      ),
      _h('Contacts', hint: 'Numéros affichés sur l\'annonce'),
      for (final c in contacts)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.border)),
          child: Column(children: [
            Row(children: [
              Expanded(
                child: TextField(
                  controller: c.phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(hintText: '05 / 06 / 07 …', prefixIcon: Icon(Icons.phone_outlined)),
                ),
              ),
              if (contacts.length > 1)
                IconButton(
                  onPressed: () => setState(() => contacts.remove(c)),
                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              ChoicePill(
                label: 'WhatsApp',
                icon: Icons.chat_rounded,
                color: const Color(0xFF25D366),
                selected: c.whatsapp,
                onTap: () => setState(() => c.whatsapp = !c.whatsapp),
              ),
              const SizedBox(width: 8),
              ChoicePill(
                label: 'Viber',
                icon: Icons.phone_in_talk_rounded,
                color: const Color(0xFF7360F2),
                selected: c.viber,
                onTap: () => setState(() => c.viber = !c.viber),
              ),
            ]),
          ]),
        ),
      if (contacts.length < 3)
        TextButton.icon(
          onPressed: () => setState(() => contacts.add(_ContactInput())),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Ajouter un numéro'),
        ),
    ]);
  }
}

class _SiteHint extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => launchUrl(Uri.parse('${AppConfig.siteUrl}/deposit'), mode: LaunchMode.externalApplication),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.secondary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(children: [
            Icon(Icons.info_outline_rounded, color: AppColors.secondary),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Hôtel, usine, chambre froide, immeuble… : ces fiches détaillées se déposent sur le site. Touchez ici pour l\'ouvrir.',
                style: TextStyle(fontSize: 12.5, color: AppColors.secondary, height: 1.35),
              ),
            ),
          ]),
        ),
      );
}
