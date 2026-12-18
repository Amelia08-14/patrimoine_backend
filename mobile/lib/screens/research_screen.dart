import 'dart:convert';

import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../data/catalog.dart';
import '../data/deposit_schema.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import '../widgets/form_kit.dart';
import 'my_researches_screen.dart';

/// Wilayas et communes telles qu'enregistrées en base (identifiants attendus par /entrusted-research).
class DbCity {
  final int id;
  final String code;
  final String name;
  DbCity(this.id, this.code, this.name);
}

class DbPlaces {
  static List<DbCity> cities = [];
  static final Map<int, List<(int, String)>> _towns = {};

  static Future<List<DbCity>> loadCities() async {
    if (cities.isNotEmpty) return cities;
    final res = await Api.instance.dio.get('/cities');
    cities = [
      for (final c in res.data as List)
        DbCity((c['id'] as num).toInt(), (c['code'] ?? '').toString(), (c['nameFr'] ?? c['name'] ?? '').toString()),
    ]..sort((a, b) => (int.tryParse(a.code) ?? 0).compareTo(int.tryParse(b.code) ?? 0));
    return cities;
  }

  static Future<List<(int, String)>> towns(int cityId) async {
    if (_towns.containsKey(cityId)) return _towns[cityId]!;
    final res = await Api.instance.dio.get('/cities/$cityId/towns');
    return _towns[cityId] = [
      for (final t in res.data as List) ((t['id'] as num).toInt(), (t['nameFr'] ?? '').toString()),
    ];
  }
}

const _interlocutors = <String, List<(String, String)>>{
  'RESIDENTIEL': [
    ('PROMOTEUR_IMMOBILIER', 'Promoteur immobilier'),
    ('AGENCE_IMMOBILIERE', 'Agence immobilière'),
    ('PARTICULIER', 'Propriétaire particulier'),
  ],
  'INDUSTRIEL': [
    ('PARTICULIER', 'Particulier'),
    ('AGENCE_IMMOBILIERE', 'Agence immobilière'),
    ('PROFESSIONNEL_INDUSTRIE_LOGISTIQUE', 'Professionnel de l\'industrie / logistique'),
  ],
  'BUREAUX_COMMERCES': [
    ('PARTICULIER', 'Particulier'),
    ('AGENCE_IMMOBILIERE', 'Agence immobilière'),
    ('PROFESSIONNEL_IMMOBILIER_ENTREPRISE', 'Professionnel de l\'immobilier d\'entreprise'),
  ],
  'TERRAIN_FONCIER': [
    ('PARTICULIER', 'Particulier'),
    ('AGENCE_IMMOBILIERE', 'Agence immobilière'),
    ('PROMOTEUR_AMENAGEUR_FONCIER', 'Promoteur / aménageur foncier'),
  ],
};

/// « Confier votre recherche » : même formulaire que le site, envoyé à POST /entrusted-research.
/// La demande part en attente de validation, puis apparaît dans « Demandes » sur le site et l'app.
class ResearchScreen extends StatefulWidget {
  const ResearchScreen({super.key});
  @override
  State<ResearchScreen> createState() => _ResearchScreenState();
}

class _ResearchScreenState extends State<ResearchScreen> {
  String transaction = 'SALE';
  String? category;
  final Set<String> types = {};
  final Set<String> interlocutors = {};
  DbCity? city;
  List<(int, String)> towns = [];
  final Set<int> selectedTowns = {};
  bool loadingCities = true;
  String? citiesError;

  final minBudget = TextEditingController();
  final maxBudget = TextEditingController();
  String budgetUnit = 'DA';
  final minSurface = TextEditingController();
  final maxSurface = TextEditingController();
  int pieces = 0;
  int rooms = 0;
  int floors = 0;
  DateTime? installation;
  final Map<String, Set<String>> equipments = {};
  final title = TextEditingController();
  final comment = TextEditingController();

  final firstName = TextEditingController();
  final lastName = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();
  final company = TextEditingController();

  bool sending = false;
  bool done = false;

  bool get residential => category == 'RESIDENTIEL';
  bool get built => category == 'RESIDENTIEL' || category == 'BUREAUX_COMMERCES';

  @override
  void initState() {
    super.initState();
    final u = context.read<AuthState>().user;
    if (u != null) {
      firstName.text = u.firstName;
      lastName.text = u.lastName;
      email.text = u.email;
      phone.text = (u.raw['phone'] ?? '').toString();
      company.text = (u.raw['companyName'] ?? '').toString();
    }
    _loadCities();
  }

  Future<void> _loadCities() async {
    setState(() {
      loadingCities = true;
      citiesError = null;
    });
    try {
      await DbPlaces.loadCities();
    } catch (e) {
      citiesError = Api.errorMessage(e);
    }
    if (mounted) setState(() => loadingCities = false);
  }

  Future<void> _pickCity(DbCity? c) async {
    setState(() {
      city = c;
      towns = [];
      selectedTowns.clear();
    });
    if (c == null) return;
    try {
      final t = await DbPlaces.towns(c.id);
      if (mounted && city?.id == c.id) setState(() => towns = t);
    } catch (_) {}
  }

  double? _money(TextEditingController c) {
    final v = double.tryParse(c.text.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.'));
    if (v == null) return null;
    return budgetUnit == 'MILLION' ? v * 10000 : (budgetUnit == 'MILLIARD' ? v * 10000000 : v);
  }

  String? _validate() {
    if (category == null) return 'Choisissez la catégorie du bien recherché.';
    if (types.isEmpty) return 'Choisissez au moins un type de bien.';
    if (city == null) return 'Choisissez la wilaya.';
    final max = _money(maxBudget);
    if (max == null || max <= 0) return 'Indiquez votre budget maximum.';
    final min = _money(minBudget) ?? 0;
    if (min > max) return 'Le budget minimum dépasse le budget maximum.';
    if (installation == null) return 'Indiquez la date d\'installation souhaitée.';
    if (comment.text.trim().length < 10) return 'Décrivez votre recherche en quelques mots (10 caractères min.).';
    if (firstName.text.trim().isEmpty || lastName.text.trim().isEmpty) return 'Indiquez vos nom et prénom.';
    if (!email.text.contains('@')) return 'Indiquez une adresse e-mail valide.';
    if (phone.text.replaceAll(RegExp(r'\D'), '').length < 9) return 'Indiquez un numéro de téléphone valide.';
    return null;
  }

  Future<void> _submit() async {
    final err = _validate();
    if (err != null) {
      showToast(context, err, error: true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => sending = true);
    final user = context.read<AuthState>().user;
    num? n(TextEditingController c) => num.tryParse(c.text.replaceAll(' ', '').replaceAll(',', '.'));
    final amenities = <String, dynamic>{
      'interlocutors': interlocutors.toList(),
      'currency': 'DA',
      'source': 'mobile',
      if (residential) 'residentiel': {'searchScope': 'GROUPEE'},
      if (built && equipments.values.any((s) => s.isNotEmpty))
        'equipments': {for (final e in equipments.entries) e.key: e.value.toList()},
      if (floors > 0) 'floorsMin': floors,
    };
    try {
      await Api.instance.dio.post('/entrusted-research', data: {
        'transaction': transaction,
        if (title.text.trim().isNotEmpty) 'title': title.text.trim(),
        if (n(minSurface) != null) 'minSurface': n(minSurface),
        if (n(maxSurface) != null) 'maxSurface': n(maxSurface),
        if (pieces > 0) 'nbPieces': pieces,
        if (rooms > 0) 'nbRooms': rooms,
        if (floors > 0) 'nbFloors': floors,
        'minBudget': _money(minBudget) ?? 0,
        'maxBudget': _money(maxBudget),
        'installationDate': DateFormat('yyyy-MM-dd').format(installation!),
        'cityId': city!.id,
        'towns': jsonEncode(selectedTowns.map((e) => '$e').toList()),
        'comment': comment.text.trim(),
        'firstName': firstName.text.trim(),
        'lastName': lastName.text.trim(),
        'email': email.text.trim(),
        'phone': phone.text.trim(),
        if (company.text.trim().isNotEmpty) 'companyName': company.text.trim(),
        if (user != null) 'userId': user.id,
        'realEstateType': category,
        'propertyType': types.join(','),
        'amenities': jsonEncode(amenities),
      });
      if (mounted) setState(() => done = true);
    } catch (e) {
      if (!mounted) return;
      final pending = Api.errorMessage(e).toLowerCase().contains('valid');
      showToast(
          context,
          pending
              ? 'Votre compte est en attente de validation : vous pourrez confier une recherche dès qu\'il sera validé.'
              : Api.errorMessage(e),
          error: true);
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = context.watch<AuthState>().isLoggedIn;
    if (done) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.travel_explore_rounded,
          title: 'Recherche envoyée !',
          message: 'Notre équipe la valide puis la publie dans les demandes. Les propriétaires et agences qui ont '
              'le bien qu\'il vous faut pourront vous contacter.',
          action: Column(children: [
            if (loggedIn)
              SizedBox(
                width: 240,
                child: GradientButton(
                  label: 'Voir mes recherches',
                  onPressed: () => Navigator.of(context)
                      .pushReplacement(MaterialPageRoute(builder: (_) => const MyResearchesScreen())),
                ),
              ),
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Retour')),
          ]),
        ).animate().fadeIn().scale(begin: const Offset(0.85, 0.85), curve: Curves.easeOutBack),
      );
    }

    final bottom = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      body: Stack(children: [
        CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 190,
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
              title: const Text('Confier votre recherche', style: TextStyle(color: Colors.white)),
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(fit: StackFit.expand, children: [
                  Image.asset('assets/images/research.jpg', fit: BoxFit.cover),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x99022229), Color(0xEE022229)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 18,
                    child: Text(
                      'Décrivez le bien idéal : les propriétaires et agences qui l\'ont vous contactent.',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13.5, height: 1.4),
                    ),
                  ),
                ]),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 110 + bottom),
              sliver: SliverList.list(children: [
                _project(),
                _location(),
                _criteria(),
                if (built) _equipmentsSection(),
                _message(),
                _contact(),
              ]),
            ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(20, 24, 20, 14 + bottom),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.background.withValues(alpha: 0), AppColors.background, AppColors.background],
                stops: const [0, 0.35, 1],
              ),
            ),
            child: GradientButton(
              label: 'Confier ma recherche',
              icon: Icons.send_rounded,
              loading: sending,
              onPressed: _submit,
            ),
          ),
        ),
      ]),
    );
  }

  Widget _project() {
    final cat = categoryById(category);
    return FormSection(title: 'Votre projet', icon: Icons.flag_outlined, children: [
      LabeledField(
        label: 'Vous souhaitez',
        child: Row(children: [
          for (final t in const [('SALE', 'Acheter', Icons.shopping_bag_outlined), ('RENTAL', 'Louer', Icons.key_rounded)])
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => transaction = t.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: EdgeInsets.only(right: t.$1 == 'SALE' ? 10 : 0),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    gradient: transaction == t.$1 ? AppColors.primaryGradient : null,
                    color: transaction == t.$1 ? null : AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(t.$3, size: 20, color: transaction == t.$1 ? Colors.white : AppColors.primary),
                    const SizedBox(width: 8),
                    Text(t.$2,
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: transaction == t.$1 ? Colors.white : AppColors.secondary)),
                  ]),
                ),
              ),
            ),
        ]),
      ),
      LabeledField(
        label: 'Catégorie',
        required: true,
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final c in categories)
            Opacity(
              opacity: lockedCategories.contains(c.id) ? 0.45 : 1,
              child: ChoicePill(
                label: lockedCategories.contains(c.id) ? '${c.label} · bientôt' : c.label,
                icon: lockedCategories.contains(c.id) ? Icons.lock_outline_rounded : c.icon,
                color: c.color,
                selected: category == c.id,
                onTap: () {
                  if (lockedCategories.contains(c.id)) {
                    showToast(context, '${c.label} : bientôt disponible, comme sur le site.');
                    return;
                  }
                  setState(() {
                    category = c.id;
                    types.clear();
                    interlocutors.clear();
                    equipments.clear();
                  });
                },
              ),
            ),
        ]),
      ),
      if (category != null) ...[
        LabeledField(
          label: 'Type de bien',
          required: true,
          hint: 'Plusieurs choix possibles',
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final id in (depositTypesByCategory[category] ?? const <String>[]).where((t) => !lockedTypes.contains(t)))
              ChoicePill(
                label: propertyTypeById(id)?.label ?? id,
                icon: iconForType(id),
                color: cat?.color ?? AppColors.primary,
                selected: types.contains(id),
                onTap: () => setState(() => types.contains(id) ? types.remove(id) : types.add(id)),
              ),
          ]),
        ),
        LabeledField(
          label: 'Qui peut vous répondre ?',
          hint: 'Facultatif',
          last: true,
          child: PillChoices(
            color: cat?.color,
            options: _interlocutors[category] ?? const [],
            isSelected: interlocutors.contains,
            onTap: (id) => setState(() => interlocutors.contains(id) ? interlocutors.remove(id) : interlocutors.add(id)),
          ),
        ),
      ],
    ]);
  }

  Widget _location() {
    return FormSection(title: 'Localisation', icon: Icons.place_outlined, children: [
      LabeledField(
        label: 'Wilaya',
        required: true,
        child: loadingCities
            ? const SkeletonBox(height: 52, radius: 14)
            : citiesError != null
                ? OutlinedButton.icon(
                    onPressed: _loadCities, icon: const Icon(Icons.refresh_rounded), label: const Text('Réessayer'))
                : DropdownButtonFormField<DbCity>(
                    initialValue: city,
                    isExpanded: true,
                    menuMaxHeight: 420,
                    borderRadius: BorderRadius.circular(16),
                    decoration: const InputDecoration(hintText: 'Choisir', prefixIcon: Icon(Icons.map_outlined)),
                    items: [
                      for (final c in DbPlaces.cities)
                        DropdownMenuItem(value: c, child: Text(c.code.isEmpty ? c.name : '${c.code} - ${c.name}')),
                    ],
                    onChanged: _pickCity,
                  ),
      ),
      LabeledField(
        label: 'Communes',
        hint: 'Facultatif : laissez vide pour toute la wilaya',
        last: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: city == null || towns.isEmpty ? null : _pickTowns,
          child: InputDecorator(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.location_city_outlined), suffixIcon: Icon(Icons.expand_more_rounded)),
            child: Text(
              selectedTowns.isEmpty
                  ? (city == null ? 'Choisissez d\'abord la wilaya' : 'Toute la wilaya')
                  : towns.where((t) => selectedTowns.contains(t.$1)).map((t) => t.$2).join(', '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: selectedTowns.isEmpty ? AppColors.textMuted : AppColors.text, fontSize: 14.5),
            ),
          ),
        ),
      ),
    ]);
  }

  Future<void> _pickTowns() async {
    final picked = Set<int>.from(selectedTowns);
    var query = '';
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        final list = towns.where((t) => t.$2.toLowerCase().contains(query.toLowerCase())).toList();
        return SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.75,
          child: Column(children: [
            const SizedBox(height: 10),
            Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2))),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Row(children: [
                Expanded(
                  child: Text('Communes · ${city?.name ?? ''}',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: AppColors.secondary)),
                ),
                if (picked.isNotEmpty) TextButton(onPressed: () => set(picked.clear), child: const Text('Effacer')),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                decoration: const InputDecoration(hintText: 'Rechercher', prefixIcon: Icon(Icons.search_rounded)),
                onChanged: (q) => set(() => query = q),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) => CheckboxListTile(
                  value: picked.contains(list[i].$1),
                  activeColor: AppColors.primary,
                  title: Text(list[i].$2),
                  onChanged: (on) => set(() => on == true ? picked.add(list[i].$1) : picked.remove(list[i].$1)),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 12 + MediaQuery.of(ctx).padding.bottom),
              child: GradientButton(
                label: picked.isEmpty ? 'Toute la wilaya' : 'Valider (${picked.length})',
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ]),
        );
      }),
    );
    setState(() {
      selectedTowns
        ..clear()
        ..addAll(picked);
    });
  }

  Widget _range(String label, TextEditingController a, TextEditingController b, {String? unit, bool required = false}) =>
      LabeledField(
        label: label,
        required: required,
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: a,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(hintText: 'Min.', suffixText: unit),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Icon(Icons.arrow_forward_rounded, size: 18, color: AppColors.textMuted),
          ),
          Expanded(
            child: TextField(
              controller: b,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(hintText: 'Max.', suffixText: unit),
            ),
          ),
        ]),
      );

  Widget _criteria() {
    return FormSection(title: 'Budget & critères', icon: Icons.tune_rounded, children: [
      _range(transaction == 'RENTAL' ? 'Loyer mensuel' : 'Budget', minBudget, maxBudget, required: true),
      Padding(
        padding: const EdgeInsets.only(bottom: FormGap.field),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final u in const [('DA', 'DA'), ('MILLION', 'Millions (centimes)'), ('MILLIARD', 'Milliards (centimes)')])
            ChoicePill(label: u.$2, selected: budgetUnit == u.$1, onTap: () => setState(() => budgetUnit = u.$1)),
        ]),
      ),
      _range(category == 'TERRAIN_FONCIER' ? 'Surface du terrain' : 'Surface', minSurface, maxSurface, unit: 'm²'),
      if (built) ...[
        CounterField(label: 'Pièces (minimum)', value: pieces, onChanged: (x) => setState(() => pieces = x)),
        if (residential) CounterField(label: 'Chambres (minimum)', value: rooms, onChanged: (x) => setState(() => rooms = x)),
        if (types.any((t) => t.startsWith('IMMEUBLE') || t == 'BLOC_ADMINISTRATIF'))
          CounterField(label: 'Étages (minimum)', value: floors, onChanged: (x) => setState(() => floors = x)),
        const SizedBox(height: 8),
      ],
      LabeledField(
        label: 'Date d\'installation souhaitée',
        required: true,
        last: true,
        child: DateField(value: installation, onChanged: (d) => setState(() => installation = d)),
      ),
    ]);
  }

  Widget _equipmentsSection() {
    const groups = [
      ('exterior', 'Extérieur', 'VILLA_EQUIPMENTS_EXTERIOR'),
      ('security', 'Sécurité', 'VILLA_EQUIPMENTS_SECURITY'),
      ('connectivity', 'Connectivité', 'VILLA_EQUIPMENTS_CONNECTIVITY'),
      ('utilities', 'Utilitaires', 'VILLA_EQUIPMENTS_UTILITIES'),
    ];
    return FormSection(title: 'Équipements souhaités', icon: Icons.checklist_rounded, subtitle: 'Facultatif', children: [
      for (var i = 0; i < groups.length; i++)
        LabeledField(
          label: groups[i].$2,
          last: i == groups.length - 1,
          child: PillChoices(
            options: Opts.of(groups[i].$3),
            isSelected: (id) => equipments[groups[i].$1]?.contains(id) ?? false,
            onTap: (id) => setState(() {
              final s = equipments.putIfAbsent(groups[i].$1, () => {});
              s.contains(id) ? s.remove(id) : s.add(id);
            }),
          ),
        ),
    ]);
  }

  Widget _message() => FormSection(title: 'Votre message', icon: Icons.edit_note_rounded, children: [
        LabeledField(
          label: 'Titre',
          hint: 'Facultatif',
          child: TextField(
            controller: title,
            maxLength: 80,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Ex : F4 proche des écoles à Hydra'),
          ),
        ),
        LabeledField(
          label: 'Décrivez votre recherche',
          required: true,
          last: true,
          child: TextField(
            controller: comment,
            maxLines: 5,
            maxLength: 2000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Quartier, étage, exposition, proximité, délais…'),
          ),
        ),
      ]);

  Widget _contact() {
    final pro = context.read<AuthState>().user?.isPro ?? false;
    return FormSection(
      title: 'Vos coordonnées',
      icon: Icons.contact_phone_outlined,
      subtitle: 'Transmises uniquement aux annonceurs qui vous répondent',
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: LabeledField(
              label: 'Prénom',
              required: true,
              child: TextField(controller: firstName, textCapitalization: TextCapitalization.words),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: LabeledField(
              label: 'Nom',
              required: true,
              child: TextField(controller: lastName, textCapitalization: TextCapitalization.words),
            ),
          ),
        ]),
        if (pro)
          LabeledField(label: 'Société', child: TextField(controller: company)),
        LabeledField(
          label: 'E-mail',
          required: true,
          child: TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.alternate_email_rounded)),
          ),
        ),
        LabeledField(
          label: 'Téléphone',
          required: true,
          last: true,
          child: TextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.phone_outlined)),
          ),
        ),
      ],
    );
  }
}

/// Libellé lisible d'une recherche confiée (pour les listes).
String researchTypesLabel(Map<String, dynamic> r) {
  final t = (r['propertyType'] ?? '').toString();
  if (t.isEmpty) return categoryById(r['realEstateType']?.toString())?.label ?? 'Recherche';
  return t.split(',').map((e) => propertyTypeById(e.trim())?.label ?? e).join(', ');
}

String researchBudgetLabel(Map<String, dynamic> r) {
  final min = (r['minBudget'] as num?) ?? 0;
  final max = (r['maxBudget'] as num?) ?? 0;
  if (min > 0 && max > 0) return '${formatAmountShort(min)} – ${formatAmountShort(max)}';
  if (max > 0) return 'Jusqu\'à ${formatAmountShort(max)}';
  return 'Budget non précisé';
}
