import 'dart:io';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../data/catalog.dart';
import '../data/deposit_schema.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import '../widgets/form_kit.dart';
import 'login_screen.dart';
import 'shell.dart';

/// Dépôt d'annonce en 5 étapes, avec la fiche détaillée de chaque type de bien (mêmes champs que
/// le formulaire du site). L'annonce est envoyée au même backend (POST /announces) et passe en
/// « attente de validation » comme depuis le site.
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

  final v = DepositValues();
  String? category;
  final Map<String, TextEditingController> _ctrl = {};
  // Étape 2
  Wilaya? wilaya;
  String? commune;
  final address = TextEditingController();
  final maps = TextEditingController();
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

  static const minPhotos = 3;

  @override
  void initState() {
    super.initState();
    final phone = context.read<AuthState>().user?.raw['phone']?.toString();
    if (phone != null) contacts.first.phone.text = phone;
  }

  TextEditingController _c(String key) => _ctrl.putIfAbsent(key, () {
        final c = TextEditingController(text: v[key]?.toString() ?? '');
        c.addListener(() => v.m[key] = c.text);
        return c;
      });

  String? _validate(int s) {
    switch (s) {
      case 0:
        if (v.type == null) return 'Choisissez le type de bien.';
        break;
      case 1:
        if (wilaya == null) return 'Choisissez la wilaya.';
        if (commune == null) return 'Choisissez la commune.';
        if (address.text.trim().length < 5) return 'Indiquez le quartier ou l\'adresse (5 caractères min.).';
        break;
      case 2:
        return missingRequired(v, conditions: false);
      case 3:
        final p = double.tryParse(price.text.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.'));
        if (p == null || p <= 0) return 'Indiquez le prix.';
        if (title.text.trim().length < 5) return 'Donnez un titre à votre annonce (5 caractères min.).';
        if (description.text.trim().length < 20) return 'Ajoutez une description (20 caractères min.).';
        return missingRequired(v, conditions: true);
      case 4:
        if (photos.length < minPhotos) return 'Ajoutez au moins $minPhotos photos.';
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
    FocusScope.of(context).unfocus();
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
      final form = FormData.fromMap({
        'transactionType': v.transaction,
        'propertyType': v.type,
        'city': wilaya!.name,
        'commune': commune,
        'address': address.text.trim(),
        if (maps.text.trim().isNotEmpty) 'mapsLink': maps.text.trim(),
        'title': title.text.trim(),
        'shortDescription': description.text.trim(),
        ...buildPayload(v),
        if (v.rental) 'rentalUsage': jsonEncode(v.isOn('acceptsCrossUsage')
            ? ['HABITATION', 'COMMERCIAL']
            : [category == 'BUREAUX_COMMERCES' ? 'COMMERCIAL' : 'HABITATION']),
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

  void _clearDetails() {
    v.m.clear();
    for (final c in _ctrl.values) {
      c.dispose();
    }
    _ctrl.clear();
  }

  void _reset() {
    setState(() {
      step = 0;
      done = false;
      v.type = null;
      category = null;
      _clearDetails();
      wilaya = null;
      commune = null;
      for (final c in [address, maps, price, title, description]) {
        c.clear();
      }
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

    final bottomBar = navBarSpace(context) - 60; // la barre d'actions se pose juste au-dessus de la barre de navigation
    return Stack(
      children: [
        Column(
          children: [
            _header(top),
            Expanded(
              child: PageView(
                controller: _pages,
                physics: const NeverScrollableScrollPhysics(),
                children: [_stepType(), _stepAddress(), _stepDetails(), _stepPrice(), _stepPhotos()]
                    .map((w) => ListView(
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: EdgeInsets.fromLTRB(16, 6, 16, bottomBar + 96),
                          children: [w],
                        ))
                    .toList(),
              ),
            ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: IgnorePointer(
            ignoring: false,
            child: Container(
              padding: EdgeInsets.fromLTRB(20, 26, 20, bottomBar),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppColors.background.withValues(alpha: 0), AppColors.background, AppColors.background],
                  stops: const [0, 0.35, 1],
                ),
              ),
              child: sending
                  ? Column(mainAxisSize: MainAxisSize.min, children: [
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
                          style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.secondary)),
                    ])
                  : GradientButton(
                      label: step == steps.length - 1 ? 'Publier l\'annonce' : 'Continuer',
                      icon: step == steps.length - 1 ? Icons.check_rounded : Icons.arrow_forward_rounded,
                      onPressed: _next,
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _header(double top) => Padding(
        padding: EdgeInsets.fromLTRB(16, top + 10, 20, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: step > 0
                  ? IconButton(
                      key: const ValueKey('back'),
                      onPressed: _back,
                      icon: Icon(Icons.arrow_back_rounded, color: AppColors.secondary),
                    )
                  : const SizedBox(key: ValueKey('nb'), width: 4, height: 48),
            ),
            Expanded(
              child: Text('Déposer une annonce',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: AppColors.secondary)),
            ),
            Text('${step + 1}/${steps.length}', style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Row(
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
          ),
        ]),
      );

  // ---------- Étape 1 : le bien ----------

  Widget _stepType() {
    final cat = categoryById(category);
    final types = depositTypesByCategory[category] ?? const [];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FormSection(title: 'Vous souhaitez', icon: Icons.swap_horiz_rounded, children: [
        Row(children: [
          for (final t in const [('SALE', 'Vendre', Icons.sell_rounded), ('RENTAL', 'Louer', Icons.key_rounded)])
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => v.transaction = t.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: EdgeInsets.only(right: t.$1 == 'SALE' ? 10 : 0),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    gradient: v.transaction == t.$1 ? AppColors.primaryGradient : null,
                    color: v.transaction == t.$1 ? null : AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(children: [
                    Icon(t.$3, color: v.transaction == t.$1 ? Colors.white : AppColors.primary, size: 26),
                    const SizedBox(height: 6),
                    Text(t.$2,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: v.transaction == t.$1 ? Colors.white : AppColors.secondary)),
                  ]),
                ),
              ),
            ),
        ]),
      ]),
      FormSection(title: 'Catégorie', icon: Icons.category_outlined, children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.5,
          children: [
            for (final c in categories)
              _CategoryTile(
                category: c,
                selected: category == c.id,
                locked: lockedCategories.contains(c.id),
                onTap: () {
                  if (lockedCategories.contains(c.id)) {
                    showToast(context, '${c.label} : bientôt disponible, comme sur le site.');
                    return;
                  }
                  setState(() {
                    category = c.id;
                    v.type = null;
                    _clearDetails();
                  });
                },
              ),
          ],
        ),
      ]),
      AnimatedSize(
        duration: const Duration(milliseconds: 300),
        alignment: Alignment.topCenter,
        child: category == null
            ? const SizedBox(width: double.infinity)
            : FormSection(title: 'Type de bien', icon: Icons.home_work_outlined, children: [
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final id in types)
                    Opacity(
                      opacity: lockedTypes.contains(id) ? 0.45 : 1,
                      child: ChoicePill(
                        label: lockedTypes.contains(id)
                            ? '${propertyTypeById(id)?.label ?? id} · bientôt'
                            : propertyTypeById(id)?.label ?? id,
                        icon: lockedTypes.contains(id) ? Icons.lock_outline_rounded : iconForType(id),
                        color: cat?.color ?? AppColors.primary,
                        selected: v.type == id,
                        onTap: () {
                          if (lockedTypes.contains(id)) {
                            showToast(context, 'Ce type de bien sera bientôt disponible, comme sur le site.');
                            return;
                          }
                          setState(() {
                            if (v.type != id) _clearDetails();
                            v.type = id;
                          });
                        },
                      ),
                    ),
                ]),
              ]),
      ),
    ]);
  }

  // ---------- Étape 2 : adresse ----------

  Widget _stepAddress() {
    final communes = wilaya == null ? <String>[] : (Geo.communes[wilaya!.code] ?? []);
    return FormSection(title: 'Où se trouve le bien ?', icon: Icons.place_outlined, children: [
      LabeledField(
        label: 'Wilaya',
        required: true,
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
        required: true,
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
        label: 'Quartier / adresse',
        required: true,
        child: TextField(
          controller: address,
          decoration: const InputDecoration(hintText: 'Ex : Cité des Annassers, rue…', prefixIcon: Icon(Icons.signpost_outlined)),
        ),
      ),
      LabeledField(
        label: 'Lien Google Maps',
        hint: 'Facultatif',
        last: true,
        child: TextField(
          controller: maps,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(hintText: 'https://maps.google.com/…', prefixIcon: Icon(Icons.link_rounded)),
        ),
      ),
    ]);
  }

  // ---------- Étape 3 : fiche détaillée du type ----------

  Widget _field(FieldDef f, {bool last = false}) {
    final color = categoryById(category)?.color ?? AppColors.primary;
    switch (f.kind) {
      case FK.counter:
        return CounterField(
          label: f.label,
          required: f.required,
          value: (v[f.key] as int?) ?? 0,
          onChanged: (x) => setState(() => v.m[f.key] = x),
        );
      case FK.toggle:
        return ToggleField(
          label: f.label,
          hint: f.hint,
          value: v.isOn(f.key),
          onChanged: (x) => setState(() => v.m[f.key] = x),
        );
      case FK.number:
      case FK.text:
        return LabeledField(
          label: f.label,
          required: f.required,
          last: last,
          child: TextField(
            controller: _c(f.key),
            keyboardType: f.kind == FK.number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: f.hint ?? (f.kind == FK.number ? '0' : ''), suffixText: f.unit),
          ),
        );
      case FK.single:
        return LabeledField(
          label: f.label,
          required: f.required,
          last: last,
          child: PillChoices(
            color: color,
            options: optionsFor(f, v),
            isSelected: (id) => v[f.key] == id,
            onTap: (id) => setState(() => v.m[f.key] = v[f.key] == id ? null : id),
          ),
        );
      case FK.multi:
        final set = (v[f.key] as Set<String>?) ?? <String>{};
        return LabeledField(
          label: f.label,
          required: f.required,
          hint: 'Plusieurs choix possibles',
          last: last,
          child: PillChoices(
            color: color,
            options: f.options,
            isSelected: set.contains,
            onTap: (id) => setState(() {
              final s = v.m.putIfAbsent(f.key, () => <String>{}) as Set<String>;
              s.contains(id) ? s.remove(id) : s.add(id);
            }),
          ),
        );
      case FK.date:
        return LabeledField(
          label: f.label,
          required: f.required,
          last: last,
          child: DateField(value: v[f.key] as DateTime?, onChanged: (d) => setState(() => v.m[f.key] = d)),
        );
    }
  }

  List<Widget> _sections({required bool conditions}) => [
        for (final s in sectionsFor(v.type))
          if (s.conditions == conditions && s.visible(v))
            FormSection(
              key: ValueKey('${v.type}-${s.title}'),
              title: s.title,
              icon: s.icon,
              children: () {
                final fields = s.fields.where((f) => f.visible(v)).toList();
                return [for (var i = 0; i < fields.length; i++) _field(fields[i], last: i == fields.length - 1)];
              }(),
            ),
      ];

  Widget _stepDetails() {
    final t = propertyTypeById(v.type);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (t != null)
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text('${t.label} · ${v.sale ? 'Vente' : 'Location'}',
              style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600)),
        ),
      ..._sections(conditions: false),
    ]);
  }

  // ---------- Étape 4 : prix, conditions et texte ----------

  Widget _stepPrice() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FormSection(title: v.rental ? 'Loyer' : 'Prix', icon: Icons.payments_outlined, children: [
        LabeledField(
          label: v.rental ? 'Loyer mensuel' : 'Prix de vente',
          required: true,
          child: TextField(
            controller: price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'Montant', prefixIcon: Icon(Icons.payments_outlined)),
          ),
        ),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final u in const [('DA', 'DA'), ('MILLION', 'Millions (centimes)'), ('MILLIARD', 'Milliards (centimes)')])
            ChoicePill(label: u.$2, selected: priceUnit == u.$1, onTap: () => setState(() => priceUnit = u.$1)),
        ]),
        Builder(builder: (_) {
          final p = double.tryParse(price.text.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.'));
          if (p == null || p <= 0) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('Soit ${formatNumber(_finalPrice())} DA',
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
          );
        }),
        const SizedBox(height: 14),
        ToggleField(label: 'Prix négociable', value: negotiable, onChanged: (x) => setState(() => negotiable = x)),
      ]),
      ..._sections(conditions: true),
      FormSection(title: 'Votre annonce', icon: Icons.edit_note_rounded, children: [
        LabeledField(
          label: 'Titre',
          required: true,
          child: TextField(
            controller: title,
            maxLength: 80,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: 'Ex : ${propertyTypeById(v.type)?.label ?? 'Appartement'} lumineux avec vue'),
          ),
        ),
        LabeledField(
          label: 'Description',
          required: true,
          last: true,
          child: TextField(
            controller: description,
            maxLines: 6,
            maxLength: 2000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Décrivez votre bien : atouts, environnement, accès…'),
          ),
        ),
      ]),
    ]);
  }

  // ---------- Étape 5 : photos et contacts ----------

  Future<void> _pick() async {
    final picked = await ImagePicker().pickMultiImage(imageQuality: 85, maxWidth: 1920, maxHeight: 1920, limit: 30);
    if (picked.isEmpty) return;
    setState(() => photos.addAll(picked.take(30 - photos.length)));
  }

  Widget _stepPhotos() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FormSection(title: 'Photos', icon: Icons.photo_library_outlined, subtitle: 'Au moins $minPhotos photos, jusqu\'à 30. Touchez une photo pour en faire la couverture.', children: [
      GridView.builder(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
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
      ]),
      FormSection(title: 'Contacts', icon: Icons.phone_outlined, subtitle: 'Numéros affichés sur l\'annonce', children: [
      for (final c in contacts)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: BorderRadius.circular(18)),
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
    ]),
    ]);
  }

}

class _CategoryTile extends StatelessWidget {
  final Category category;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;
  const _CategoryTile({required this.category, required this.selected, required this.locked, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = category;
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: locked ? 0.5 : 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? c.color.withValues(alpha: 0.14) : AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? c.color : Colors.transparent, width: 2),
          ),
          child: Row(children: [
            Icon(locked ? Icons.lock_outline_rounded : c.icon, color: c.color, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: AppColors.secondary, height: 1.15)),
                if (locked) Text('Bientôt disponible', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
