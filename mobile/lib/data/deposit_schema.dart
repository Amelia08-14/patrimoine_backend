import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

/// Listes de choix du formulaire de dépôt du site (messages/fr.json « DepositOptions » + constantes
/// de deposit/page.tsx), exportées dans assets/data/options.json : mêmes identifiants qu'en base.
class Opts {
  static Map<String, List<(String, String)>> groups = {};

  static Future<void> load() async {
    if (groups.isNotEmpty) return;
    final d = jsonDecode(await rootBundle.loadString('assets/data/options.json')) as Map<String, dynamic>;
    groups = d.map((k, v) => MapEntry(k, [for (final e in v as List) ((e as List)[0].toString(), e[1].toString())]));
  }

  static List<(String, String)> of(String g) => groups[g] ?? const [];

  static String label(String? group, String id) {
    for (final o in of(group ?? '')) {
      if (o.$1 == id) return o.$2;
    }
    return id;
  }
}

enum FK { number, text, single, multi, toggle, counter, date }

/// Valeurs saisies dans le formulaire, avec le contexte (type de bien, transaction).
class DepositValues {
  String transaction = 'SALE';
  String? type;
  final Map<String, dynamic> m = {};

  bool get sale => transaction == 'SALE';
  bool get rental => transaction == 'RENTAL';
  dynamic operator [](String k) => m[k];
  bool isOn(String k) => m[k] == true;
  bool has(String k, String id) => (m[k] is Set && (m[k] as Set).contains(id)) || m[k] == id;
}

/// Un champ du formulaire. [key] sans préfixe = champ envoyé tel quel au backend (même nom que sur
/// le site) ; préfixé par « a: » = chemin dans le JSON `amenities` (ex. a:hangar.surfaces.covered).
class FieldDef {
  final String key;
  final String label;
  final FK kind;
  final String? group;
  final List<(String, String)>? inline;
  final String? unit;
  final String? hint;
  final bool required;
  final bool Function(DepositValues v)? when;
  final bool wide;

  const FieldDef(this.key, this.label, this.kind,
      {this.group, this.inline, this.unit, this.hint, this.required = false, this.when, this.wide = false});

  List<(String, String)> get options => inline ?? Opts.of(group ?? '');
  bool visible(DepositValues v) => when == null || when!(v);
}

class SectionDef {
  final String title;
  final IconData icon;
  final List<FieldDef> fields;
  final bool Function(DepositValues v)? when;

  /// true : section affichée à l'étape « Prix & conditions » plutôt qu'à l'étape « Détails ».
  final bool conditions;
  const SectionDef(this.title, this.icon, this.fields, {this.when, this.conditions = false});
  bool visible(DepositValues v) => (when == null || when!(v)) && fields.any((f) => f.visible(v));
}

// Raccourcis de déclaration.
FieldDef _n(String k, String l, {String? unit, bool req = false, bool Function(DepositValues)? when, String? hint}) =>
    FieldDef(k, l, FK.number, unit: unit, required: req, when: when, hint: hint);
FieldDef _t(String k, String l, {bool Function(DepositValues)? when, String? hint, bool req = false}) =>
    FieldDef(k, l, FK.text, when: when, hint: hint, required: req);
FieldDef _s(String k, String l, {String? g, List<(String, String)>? o, bool req = false, bool Function(DepositValues)? when}) =>
    FieldDef(k, l, FK.single, group: g, inline: o, required: req, when: when);
FieldDef _m(String k, String l, {String? g, List<(String, String)>? o, bool req = false, bool Function(DepositValues)? when}) =>
    FieldDef(k, l, FK.multi, group: g, inline: o, required: req, when: when);
FieldDef _b(String k, String l, {bool Function(DepositValues)? when, String? hint}) =>
    FieldDef(k, l, FK.toggle, when: when, hint: hint);
FieldDef _c(String k, String l, {bool req = false, bool Function(DepositValues)? when}) =>
    FieldDef(k, l, FK.counter, required: req, when: when);

const _counterOpts = [('INDIVIDUEL', 'Individuel'), ('COMMUN', 'Commun')];
const _gasOpts = [('VILLE', 'Gaz de ville'), ('INDUSTRIEL', 'Gaz industriel (haute pression)'), ('AUCUN', 'Aucun')];
const _sanitationOpts = [('RESEAU_PUBLIC', 'Réseau public'), ('FOSSE_INDUSTRIELLE', 'Fosse industrielle')];
const _bathroomOpts = [
  ('italian_shower', 'Douche italienne'),
  ('bathtub', 'Baignoire'),
  ('both', 'Les deux'),
  ('none', 'Aucune'),
];
const _cadreOpts = [
  ('RESIDENCE_FERMEE_PROMOTION', 'Résidence fermée / promotion'),
  ('QUARTIER_RESIDENTIEL_STANDING', 'Quartier résidentiel de standing'),
  ('QUARTIER_CLASSIQUE', 'Quartier classique'),
];

/// Types proposés au dépôt, comme sur le site. Les types verrouillés sont affichés grisés
/// « Bientôt disponible », exactement comme sur le formulaire du site.
const depositTypesByCategory = <String, List<String>>{
  'RESIDENTIEL': ['APPARTEMENT', 'VILLA', 'NIVEAU_VILLA', 'IMMEUBLE_RESIDENTIEL', 'DUPLEX', 'TRIPLEX', 'STUDIO'],
  'BUREAUX_COMMERCES': [
    'APPARTEMENT_COMMERCIAL',
    'VILLA_COMMERCIALE',
    'NIVEAU_VILLA_COMMERCIAL',
    'IMMEUBLE_BUREAU',
    'BLOC_ADMINISTRATIF',
    'IMMEUBLE_COMMERCIAL',
    'LOCAL_COMMERCIAL',
    'SHOWROOM',
    'CENTRE_AFFAIRES',
    'COWORKING',
    'BUREAU_FLEXIBLE',
  ],
  'INDUSTRIEL': ['HANGAR', 'USINE', 'CHAMBRE_FROIDE'],
  'TERRAIN_FONCIER': ['TERRAIN_RESIDENTIEL', 'TERRAIN_INDUSTRIEL', 'TERRAIN_AGRICOLE', 'TERRAIN_TOURISTIQUE'],
  'HOTELIER': ['HOTEL', 'COMPLEXE_TOURISTIQUE', 'BUNGALOW', 'AUTRE_HOTEL'],
};
const lockedCategories = {'HOTELIER'};
const lockedTypes = {'CENTRE_AFFAIRES', 'COWORKING', 'BUREAU_FLEXIBLE'};

const _residentialHabitable = {'APPARTEMENT', 'VILLA', 'NIVEAU_VILLA', 'DUPLEX', 'TRIPLEX', 'STUDIO'};
const _commercialHybrid = {'APPARTEMENT_COMMERCIAL', 'VILLA_COMMERCIALE', 'NIVEAU_VILLA_COMMERCIAL'};
const _buildings = {'IMMEUBLE_RESIDENTIEL', 'IMMEUBLE_BUREAU', 'IMMEUBLE_COMMERCIAL'};
const _terrains = {'TERRAIN_RESIDENTIEL', 'TERRAIN_INDUSTRIEL', 'TERRAIN_AGRICOLE', 'TERRAIN_TOURISTIQUE'};

bool isTerrainType(String? t) => _terrains.contains(t);

/// Champ qui donne la « surface » principale de l'annonce (envoyée dans `area`).
String areaKeyFor(String? type) {
  switch (type) {
    case 'HANGAR':
      return 'a:hangar.surfaces.covered';
    case 'USINE':
      return 'a:industrialFactory.surfaces.builtArea';
    case 'SHOWROOM':
      return 'a:showroom.surfaces.batie';
    case 'LOCAL_COMMERCIAL':
      return 'a:local.surfaces.total';
    case 'BLOC_ADMINISTRATIF':
      return 'a:bloc.surfaces.batie';
  }
  if (_buildings.contains(type)) return 'builtArea';
  if (_terrains.contains(type)) return 'landArea';
  return 'area';
}

/// Champ qui donne le nombre de pièces (envoyé dans `rooms`).
String roomsKeyFor(String? type) => _residentialHabitable.contains(type) ? 'bedrooms' : 'rooms';

// ---------- Blocs communs ----------

bool _villaLike(DepositValues v) => v.type == 'VILLA' || v.type == 'VILLA_COMMERCIALE';
bool _demolition(DepositValues v) => v.type == 'VILLA' && v['state'] == 'A_DEMOLIR';

List<(String, String)> _states(DepositValues v) => Opts.of('PROPERTY_STATES').where((s) {
      if (v.rental && (s.$1 == 'SUR_PLAN' || s.$1 == 'EN_COURS_REALISATION' || s.$1 == 'A_DEMOLIR')) return false;
      if (s.$1 == 'A_DEMOLIR' && !(v.type == 'VILLA' || v.type == 'IMMEUBLE_RESIDENTIEL')) return false;
      return true;
    }).toList();

class _StateField extends FieldDef {
  const _StateField({bool req = true}) : super('state', 'État du bien', FK.single, required: req);
}

/// Les options de l'état dépendent de la transaction : on les calcule à l'affichage.
List<(String, String)> optionsFor(FieldDef f, DepositValues v) => f is _StateField ? _states(v) : f.options;

const _equipments = SectionDef('Équipements', Icons.checklist_rounded, [
  FieldDef('exteriorFeatures', 'Extérieur', FK.multi, group: 'VILLA_EQUIPMENTS_EXTERIOR'),
  FieldDef('kitchenEquipment', 'Cuisine', FK.multi, group: 'VILLA_EQUIPMENTS_KITCHEN'),
  FieldDef('utilities', 'Utilitaires', FK.multi, group: 'VILLA_EQUIPMENTS_UTILITIES'),
  FieldDef('securityFeatures', 'Sécurité', FK.multi, group: 'VILLA_EQUIPMENTS_SECURITY'),
  FieldDef('connectivity', 'Connectivité', FK.multi, group: 'VILLA_EQUIPMENTS_CONNECTIVITY'),
]);

SectionDef _conditions({bool cross = false}) => SectionDef(
      'Conditions',
      Icons.gavel_rounded,
      [
        _n('depositMonths', 'Caution', unit: 'mois', req: true, when: (v) => v.rental),
        _b('chargesIncluded', 'Charges incluses dans le loyer', when: (v) => v.rental),
        FieldDef('availableDate', 'Disponible à partir du', FK.date, when: (v) => v.rental),
        if (cross)
          _b('acceptsCrossUsage', 'Usage croisé accepté',
              hint: 'Le bien peut servir à la fois d\'habitation et de local professionnel', when: (v) => v.rental),
        _s('acceptsBankCredit', 'Crédit bancaire accepté', g: 'BANK_CREDIT', req: true, when: (v) => v.sale),
        _m('legalDocuments', 'Documents légaux', g: 'LEGAL_DOCUMENTS_SALE', when: (v) => v.sale),
      ],
      conditions: true,
    );

List<SectionDef> _annexes(String p, {bool dormitory = false}) => [
      SectionDef('Annexes & sécurité', Icons.badge_outlined, [
        _b('a:$p.annexes.offices', 'Bureaux administratifs sur place'),
        if (p != 'coldRoom')
          _n('a:$p.annexes.officesArea', 'Surface des bureaux', unit: 'm²', when: (v) => v.isOn('a:$p.annexes.offices')),
        _m('a:$p.annexes.socialLocales', 'Locaux sociaux', g: 'INDUSTRIAL_SOCIAL_LOCALES'),
        _m('a:$p.annexes.hebergement', 'Hébergement', g: 'INDUSTRIAL_HEBERGEMENT'),
        if (dormitory)
          _n('a:$p.annexes.dormitoryCapacity', 'Capacité des dortoirs', unit: 'lits',
              when: (v) => v.has('a:$p.annexes.hebergement', 'DORTOIRS')),
        _m('a:$p.annexes.security', 'Sécurité', g: 'INDUSTRIAL_SECURITY'),
      ]),
    ];

List<SectionDef> _energyFire(String p, {bool tank = false}) => [
      SectionDef('Énergie & réseaux', Icons.bolt_rounded, [
        _n('a:$p.energy.transformerKva', 'Transformateur', unit: 'kVA'),
        _b('a:$p.energy.forceMotrice380', 'Force motrice 380 V'),
        _m('a:$p.energy.gas', 'Gaz', o: _gasOpts),
        _m('a:$p.energy.waterSources', 'Alimentation en eau', g: 'INDUSTRIAL_WATER_SOURCES'),
        if (tank)
          _n('a:$p.energy.waterTankCapacityLiters', 'Capacité de la bâche à eau', unit: 'L',
              when: (v) => v.has('a:$p.energy.waterSources', 'BACHE_EAU')),
        _m('a:$p.energy.sanitation', 'Assainissement', o: _sanitationOpts),
      ]),
      SectionDef('Sécurité incendie', Icons.local_fire_department_outlined, [
        _m('a:$p.fireSafety.network', 'Réseau', g: 'INDUSTRIAL_FIRE_NETWORK'),
        _m('a:$p.fireSafety.equipment', 'Équipements', g: 'INDUSTRIAL_FIRE_EQUIPMENT'),
        _n('a:$p.fireSafety.waterReserveLiters', 'Réserve d\'eau incendie', unit: 'L'),
      ]),
    ];

// ---------- Fiches par type ----------

List<SectionDef> _habitable(String? type) {
  final residential = _residentialHabitable.contains(type);
  return [
    SectionDef('Surfaces', Icons.square_foot_rounded, [
      _n('area', residential ? 'Surface habitable' : 'Surface', unit: 'm²', req: true),
      _n('landArea', 'Surface du terrain', unit: 'm²', req: true, when: _villaLike),
      _n('builtArea', 'Surface bâtie', unit: 'm²', when: _villaLike),
    ]),
    SectionDef('Caractéristiques', Icons.home_work_outlined, [
      const _StateField(),
      if (residential) _s('typology', 'Typologie', g: 'TYPOLOGY', when: (v) => v.type != 'STUDIO' && !_demolition(v)),
      _c('floorCount', type == 'VILLA' || type == 'VILLA_COMMERCIALE' || type == 'DUPLEX' || type == 'TRIPLEX'
          ? 'Nombre de niveaux'
          : 'Étage'),
      _c('facadesCount', 'Nombre de façades', when: (v) => _villaLike(v) || v.type!.startsWith('NIVEAU_VILLA')),
      _s('usageType', 'Usage', g: 'USAGE_TYPES', when: (v) => _villaLike(v) && !_demolition(v)),
      _s('usageType', 'Accès', g: 'ENTRY_ACCESS_TYPES', when: (v) => v.type!.startsWith('NIVEAU_VILLA')),
      if (residential) _s('cadreModeVie', 'Cadre de vie', o: _cadreOpts),
      _c('parkingCount', 'Places de garage'),
      _c('outdoorParking', 'Places de stationnement extérieur'),
    ]),
    if (residential)
      SectionDef('Pièces', Icons.bed_outlined, [
        _c('bedrooms', 'Chambres', req: true),
        _c('nbSuites', 'Dont suites parentales'),
        _c('livingRooms', 'Salons', req: true),
        _c('bathrooms', 'Salles de bain', req: true),
        _c('wc', 'WC', req: true),
        _s('bathroomType', 'Salle de bain', o: _bathroomOpts),
      ], when: (v) => !_demolition(v))
    else
      SectionDef('Pièces', Icons.meeting_room_outlined, [
        _c('rooms', 'Nombre de pièces / bureaux', req: true),
        _c('bathrooms', 'Salles de bain'),
        _c('wc', 'WC'),
      ]),
    SectionDef('Confort', Icons.thermostat_rounded, [
      _s('kitchenType', 'Cuisine', g: 'KITCHEN_TYPES', req: residential),
      _s('kitchenState', 'État de la cuisine', g: 'KITCHEN_STATES'),
      _s('heatingType', 'Chauffage', g: 'HEATING_TYPES', req: residential),
      _s('acType', 'Climatisation', g: 'AC_TYPES', req: residential),
      if (residential) ...[
        _s('waterCounter', 'Compteur d\'eau', o: _counterOpts, req: true),
        _s('elecCounter', 'Compteur électrique', o: _counterOpts, req: true),
        _s('gasCounter', 'Compteur de gaz', o: _counterOpts, req: true),
      ],
    ], when: (v) => !_demolition(v)),
    _equipments,
    _conditions(cross: true),
  ];
}

List<SectionDef> _building(String? type) => [
      SectionDef('Surfaces', Icons.square_foot_rounded, [
        _n('landArea', 'Surface du terrain', unit: 'm²'),
        _n('builtArea', 'Surface bâtie totale', unit: 'm²', req: true),
      ]),
      SectionDef('Caractéristiques', Icons.apartment_rounded, [
        const _StateField(),
        _c('floorCount', 'Nombre d\'étages', req: true),
        _c('facadesCount', 'Nombre de façades'),
        _c('parkingCount', 'Places de garage'),
        _c('outdoorParking', 'Places de stationnement extérieur'),
        if (type != 'IMMEUBLE_RESIDENTIEL') _c('rooms', 'Nombre de bureaux / locaux'),
      ]),
      if (type == 'IMMEUBLE_RESIDENTIEL')
        SectionDef('Appartements', Icons.door_front_door_outlined, [
          _n('buildingTotalApartments', 'Nombre d\'appartements', req: true),
          _s('buildingTypologyMode', 'Typologies', g: 'BUILDING_TYPOLOGY_MODES'),
          _m('buildingApartmentTypologies', 'Typologies présentes', g: 'BUILDING_APARTMENT_TYPOLOGIES', req: true),
          _m('buildingApartmentStyle', 'Style des appartements', g: 'BUILDING_APARTMENT_STYLES', req: true),
          _s('buildingSurfaceMode', 'Surfaces des appartements', g: 'BUILDING_SURFACE_MODES'),
        ], when: (v) => v['state'] != 'A_DEMOLIR'),
      _equipments,
      _conditions(cross: type != 'IMMEUBLE_COMMERCIAL'),
    ];

final _hangar = <SectionDef>[
  SectionDef('Usage & état', Icons.warehouse_outlined, [
    _m('a:hangar.usage', 'Usage', g: 'HANGAR_USAGE', req: true),
    _s('a:hangar.globalState', 'État global', g: 'INDUSTRIAL_GLOBAL_STATES', req: true),
  ]),
  SectionDef('Surfaces & dimensions', Icons.square_foot_rounded, [
    _n('a:hangar.surfaces.covered', 'Surface couverte', unit: 'm²', req: true),
    _n('a:hangar.surfaces.terrain', 'Surface du terrain', unit: 'm²'),
    _n('a:hangar.dimensions.length', 'Longueur', unit: 'm'),
    _n('a:hangar.dimensions.width', 'Largeur', unit: 'm'),
    _n('a:hangar.dimensions.height', 'Hauteur', unit: 'm'),
  ]),
  SectionDef('Structure', Icons.roofing_rounded, [
    _b('a:hangar.toiture.toleTH40', 'Toiture en tôle TN40'),
    _b('a:hangar.toiture.panneauxSandwich', 'Toiture en panneaux sandwich'),
    _b('a:hangar.sol.beton', 'Sol en béton quartzé'),
    _b('a:hangar.sol.resineEpoxy', 'Sol en résine époxy'),
  ]),
  SectionDef('Logistique', Icons.local_shipping_outlined, [
    _m('a:hangar.logistics.situation', 'Situation', g: 'INDUSTRIAL_SITUATIONS'),
    _m('a:hangar.logistics.accessTransport', 'Accès poids lourds', g: 'INDUSTRIAL_ACCESS_TRANSPORT'),
  ]),
  ..._annexes('hangar'),
  ..._energyFire('hangar'),
  _conditions(),
];

final _usine = <SectionDef>[
  SectionDef('Activité', Icons.factory_outlined, [
    _m('a:industrialFactory.sector', 'Secteur d\'activité', g: 'INDUSTRIAL_SECTORS', req: true),
    _t('a:industrialFactory.sectorOther', 'Autre secteur',
        when: (v) => (v['a:industrialFactory.sector'] as Set?)?.any((s) => s.toString().startsWith('AUTRE')) ?? false),
    _t('a:industrialFactory.productDetail', 'Production / produits', hint: 'Facultatif'),
    _s('a:industrialFactory.rentalType', 'Type de location', g: 'INDUSTRIAL_RENTAL_TYPES', when: (v) => v.rental),
    _s('a:industrialFactory.globalState', 'État global', g: 'INDUSTRIAL_GLOBAL_STATES', req: true),
    _n('a:industrialFactory.serviceYear', 'Année de mise en service'),
    _s('a:industrialFactory.configuration', 'Configuration', g: 'INDUSTRIAL_CONFIGURATIONS'),
    _c('a:industrialFactory.floorsCount', 'Nombre d\'étages',
        when: (v) => v['a:industrialFactory.configuration'] == 'ETAGES'),
  ]),
  SectionDef('Surfaces', Icons.square_foot_rounded, [
    _n('a:industrialFactory.surfaces.landArea', 'Surface du terrain', unit: 'm²'),
    _n('a:industrialFactory.surfaces.builtArea', 'Surface bâtie', unit: 'm²', req: true),
    _n('a:industrialFactory.surfaces.freeArea', 'Surface libre', unit: 'm²'),
  ]),
  SectionDef('Structure', Icons.foundation_rounded, [
    _m('a:industrialFactory.structure.ossature', 'Ossature', g: 'INDUSTRIAL_OSSATURE'),
    _m('a:industrialFactory.structure.toiture', 'Toiture', g: 'INDUSTRIAL_TOITURE'),
    _m('a:industrialFactory.structure.murs', 'Murs', g: 'INDUSTRIAL_MURS'),
    _n('a:industrialFactory.structure.hspMeters', 'Hauteur sous plafond', unit: 'm'),
  ]),
  SectionDef('Logistique', Icons.local_shipping_outlined, [
    _m('a:industrialFactory.logistics.situation', 'Situation', g: 'INDUSTRIAL_SITUATIONS'),
    _m('a:industrialFactory.logistics.accessTransport', 'Accès poids lourds', g: 'INDUSTRIAL_ACCESS_TRANSPORT'),
    _n('a:industrialFactory.logistics.highwayDistanceKm', 'Distance de l\'autoroute', unit: 'km'),
    _m('a:industrialFactory.logistics.accessProduction', 'Accès production', g: 'INDUSTRIAL_ACCESS_PRODUCTION'),
  ]),
  ..._annexes('industrialFactory', dormitory: true),
  ..._energyFire('industrialFactory', tank: true),
  _conditions(),
];

final _coldRoom = <SectionDef>[
  SectionDef('Activité', Icons.ac_unit_rounded, [
    _m('a:coldRoom.sector', 'Secteur d\'activité', g: 'CF_SECTORS', req: true),
    _t('a:coldRoom.sectorOther', 'Autre activité', when: (v) => v.has('a:coldRoom.sector', 'AUTRE_CF')),
    _s('a:coldRoom.etatGlobal', 'État global', g: 'INDUSTRIAL_GLOBAL_STATES', req: true),
  ]),
  SectionDef('Surface & dimensions', Icons.square_foot_rounded, [
    _n('area', 'Surface', unit: 'm²', req: true),
    _n('a:coldRoom.dimensions.length', 'Longueur', unit: 'm'),
    _n('a:coldRoom.dimensions.width', 'Largeur', unit: 'm'),
    _n('a:coldRoom.dimensions.height', 'Hauteur', unit: 'm'),
    _n('a:coldRoom.dimensions.capacity', 'Capacité de stockage', unit: 'm³'),
  ]),
  SectionDef('Structure & accès', Icons.foundation_rounded, [
    _s('a:coldRoom.structureType', 'Type de structure', g: 'CF_STRUCTURE_TYPES'),
    _s('a:coldRoom.configuration', 'Configuration', g: 'INDUSTRIAL_CONFIGURATIONS'),
    _c('a:coldRoom.floorsCount', 'Nombre d\'étages', when: (v) => v['a:coldRoom.configuration'] == 'ETAGES'),
    _s('a:coldRoom.logistiqueVerticale', 'Logistique verticale',
        o: const [('MONTE_CHARGE', 'Monte-charge'), ('AUCUN', 'Aucune')],
        when: (v) => v['a:coldRoom.configuration'] == 'ETAGES'),
    _n('a:coldRoom.monteChargeCapacity', 'Capacité du monte-charge', unit: 'kg',
        when: (v) => v['a:coldRoom.logistiqueVerticale'] == 'MONTE_CHARGE'),
    _m('a:coldRoom.zoneDechargement', 'Zone de déchargement', g: 'CF_ZONE_DECHARGEMENT'),
  ]),
  SectionDef('Froid & énergie', Icons.severe_cold_rounded, [
    _m('a:coldRoom.typeFroid', 'Type de froid', g: 'CF_TYPE_FROID', req: true),
    _m('a:coldRoom.techniqueFroid', 'Technique', g: 'CF_TECHNIQUE_FROID'),
    _m('a:coldRoom.modeDiffusion', 'Mode de diffusion', g: 'CF_MODE_DIFFUSION'),
    _b('a:coldRoom.generateur', 'Groupe électrogène'),
    _n('a:coldRoom.generateurKva', 'Puissance du groupe', unit: 'kVA', when: (v) => v.isOn('a:coldRoom.generateur')),
  ]),
  SectionDef('Exploitation', Icons.handshake_outlined, [
    _s('a:coldRoom.modeGestion', 'Mode de gestion', g: 'CF_MODE_GESTION'),
    _m('a:coldRoom.flexibilite', 'Flexibilité', g: 'CF_FLEXIBILITE', when: (v) => v.rental),
    _m('a:coldRoom.dureeEngagement', 'Durée d\'engagement', g: 'CF_DUREE_ENGAGEMENT', when: (v) => v.rental),
  ]),
  ..._annexes('coldRoom'),
  _conditions(),
];

List<SectionDef> _terrain(String? type) => [
      SectionDef('Surface & dimensions', Icons.landscape_outlined, [
        _n('landArea', 'Surface du terrain', unit: 'm²', req: true),
        _s('a:terrain.agricole.unite', 'Unité habituelle', g: 'TERRAIN_AGRICOLE_UNITE',
            when: (v) => v.type == 'TERRAIN_AGRICOLE'),
        _n('a:terrain.facadeLength', 'Longueur de façade', unit: 'm'),
        _n('a:terrain.depth', 'Profondeur', unit: 'm'),
      ]),
      SectionDef('Caractéristiques', Icons.terrain_rounded, [
        _s('a:terrain.topographie', 'Topographie', g: 'TERRAIN_TOPOGRAPHIE'),
        _m('a:terrain.statutZone', 'Statut de la zone', g: 'TERRAIN_STATUT_ZONE',
            when: (v) => v.type == 'TERRAIN_RESIDENTIEL'),
        _m('a:terrain.documents', 'Documents', g: 'TERRAIN_DOCUMENTS'),
        _b('a:terrain.viabilise', 'Terrain viabilisé'),
        _m('a:terrain.raccordements', 'Raccordements disponibles', g: 'TERRAIN_RACCORDEMENTS',
            when: (v) => !v.isOn('a:terrain.viabilise')),
      ]),
      if (type == 'TERRAIN_AGRICOLE')
        SectionDef('Exploitation agricole', Icons.agriculture_rounded, [
          _m('a:terrain.agricole.vocation', 'Vocation', g: 'TERRAIN_AGRICOLE_VOCATION'),
          _t('a:terrain.agricole.vocationAutre', 'Autre vocation', when: (v) => v.has('a:terrain.agricole.vocation', 'MIXTE')),
          _m('a:terrain.agricole.ressourcesEau', 'Ressources en eau', g: 'TERRAIN_AGRICOLE_RESSOURCES_EAU'),
          _n('a:terrain.agricole.debitForage', 'Débit du forage', unit: 'L/s',
              when: (v) => v.has('a:terrain.agricole.ressourcesEau', 'FORAGE')),
          _m('a:terrain.agricole.exposition', 'Exposition', g: 'TERRAIN_AGRICOLE_EXPOSITION'),
          _s('a:terrain.agricole.ensoleillement', 'Ensoleillement', g: 'TERRAIN_AGRICOLE_ENSOLEILLEMENT'),
        ]),
      _conditions(),
    ];

final _showroom = <SectionDef>[
  SectionDef('Surfaces & dimensions', Icons.square_foot_rounded, [
    _n('a:showroom.surfaces.terrain', 'Surface du terrain', unit: 'm²'),
    _n('a:showroom.surfaces.batie', 'Surface bâtie', unit: 'm²', req: true),
    _c('a:showroom.dimensions.niveaux', 'Nombre de niveaux'),
    _n('a:showroom.dimensions.facadeWidth', 'Largeur de façade', unit: 'm'),
    _n('a:showroom.dimensions.facadeDepth', 'Profondeur', unit: 'm'),
    _n('a:showroom.dimensions.hauteurPlafond', 'Hauteur sous plafond', unit: 'm'),
  ]),
  SectionDef('Style & visibilité', Icons.storefront_outlined, [
    const _StateField(),
    _m('a:showroom.style', 'Style', g: 'SHOWROOM_STYLE'),
    _s('a:showroom.structure', 'Structure', g: 'SHOWROOM_STRUCTURE'),
    _b('a:showroom.visibilite.autoroute', 'Visible depuis l\'autoroute'),
    _t('a:showroom.visibilite.axeRoutier', 'Axe routier principal', hint: 'Facultatif'),
    _c('parkingCount', 'Places de stationnement'),
  ]),
  _equipments,
  _conditions(),
];

final _local = <SectionDef>[
  SectionDef('Emplacement', Icons.place_outlined, [
    _m('a:local.environnement', 'Environnement', g: 'LOCAL_ENVIRONNEMENT'),
    _t('a:local.environnementAutre', 'Autre environnement', when: (v) => v.has('a:local.environnement', 'AUTRE')),
    _s('a:local.emplacement.zoneType', 'Type de zone', g: 'LOCAL_ZONE_TYPE'),
    _s('a:local.emplacement.fluxPieton', 'Flux piéton', g: 'LOCAL_FLUX'),
    _s('a:local.emplacement.fluxVehicules', 'Flux de véhicules', g: 'LOCAL_FLUX'),
  ]),
  SectionDef('Surfaces & dimensions', Icons.square_foot_rounded, [
    _n('a:local.surfaces.total', 'Surface totale', unit: 'm²', req: true),
    _n('a:local.surfaces.vitrineLongueur', 'Longueur de vitrine', unit: 'm'),
    _n('a:local.surfaces.largeur', 'Largeur', unit: 'm'),
    _n('a:local.surfaces.profondeur', 'Profondeur', unit: 'm'),
    _n('a:local.surfaces.hauteurPlafond', 'Hauteur sous plafond', unit: 'm'),
    _b('a:local.mezzanine.present', 'Mezzanine'),
    _n('a:local.mezzanine.surface', 'Surface de la mezzanine', unit: 'm²', when: (v) => v.isOn('a:local.mezzanine.present')),
  ]),
  SectionDef('Aménagement', Icons.storefront_outlined, [
    const _StateField(),
    _m('a:local.style', 'Style', g: 'LOCAL_STYLE'),
    _m('a:local.usage', 'Usage', g: 'LOCAL_USAGE'),
  ]),
  _equipments,
  _conditions(),
];

final _bloc = <SectionDef>[
  SectionDef('Surfaces & structure', Icons.square_foot_rounded, [
    _n('a:bloc.surfaces.terrain', 'Surface du terrain', unit: 'm²'),
    _n('a:bloc.surfaces.batie', 'Surface bâtie', unit: 'm²', req: true),
    _c('a:bloc.structure.etages', 'Nombre d\'étages'),
    _b('a:bloc.structure.sousSol', 'Sous-sol'),
    _c('a:bloc.structure.facades', 'Nombre de façades'),
    const _StateField(),
    _c('parkingCount', 'Places de stationnement'),
  ]),
  SectionDef('Espaces de travail', Icons.chair_alt_outlined, [
    _m('a:bloc.espace.typeEspace', 'Type d\'espace', g: 'BLOC_TYPE_ESPACE'),
    _m('a:bloc.espace.typeCloisonnement', 'Cloisonnement', g: 'BLOC_CLOISONNEMENT'),
    _c('rooms', 'Nombre de bureaux'),
  ]),
  SectionDef('Connectivité', Icons.router_outlined, [
    _m('a:bloc.connectivite.type', 'Réseau', g: 'BLOC_CONNECTIVITE'),
    _m('a:bloc.connectivite.typeConnexion', 'Connexion', g: 'BLOC_CONNEXION'),
    _m('a:bloc.connectivite.equipementServeur', 'Équipement serveur', g: 'BLOC_EQUIPEMENT_SERVEUR'),
  ]),
  _equipments,
  _conditions(),
];

/// Fiche de dépôt du type choisi (mêmes rubriques que le formulaire du site, simplifiées pour mobile).
List<SectionDef> sectionsFor(String? type) {
  if (type == null) return const [];
  if (_residentialHabitable.contains(type) || _commercialHybrid.contains(type)) return _habitable(type);
  if (_buildings.contains(type)) return _building(type);
  if (_terrains.contains(type)) return _terrain(type);
  switch (type) {
    case 'HANGAR':
      return _hangar;
    case 'USINE':
      return _usine;
    case 'CHAMBRE_FROIDE':
      return _coldRoom;
    case 'SHOWROOM':
      return _showroom;
    case 'LOCAL_COMMERCIAL':
      return _local;
    case 'BLOC_ADMINISTRATIF':
      return _bloc;
  }
  return _habitable(type);
}

/// Construit les champs du formulaire multipart et le JSON `amenities`, comme le site.
Map<String, dynamic> buildPayload(DepositValues v) {
  final out = <String, dynamic>{};
  final amenities = <String, dynamic>{};
  for (final s in sectionsFor(v.type)) {
    if (!s.visible(v)) continue;
    for (final f in s.fields) {
      if (!f.visible(v)) continue;
      final raw = v[f.key];
      final val = _encode(f, raw);
      if (val == null) continue;
      if (f.key.startsWith('a:')) {
        final path = f.key.substring(2).split('.');
        var node = amenities;
        for (final p in path.take(path.length - 1)) {
          node = node.putIfAbsent(p, () => <String, dynamic>{}) as Map<String, dynamic>;
        }
        node[path.last] = val is Set ? val.toList() : val;
      } else {
        if (val is Set) {
          out[f.key] = jsonEncode(val.toList());
        } else if (val is bool) {
          out[f.key] = val ? 'true' : 'false';
        } else {
          out[f.key] = val.toString();
        }
      }
    }
  }
  if (amenities.isNotEmpty) out['amenities'] = jsonEncode(amenities);
  // Surface et nombre de pièces « génériques » (cartes, filtres et tri du site).
  final area = num.tryParse('${v[areaKeyFor(v.type)] ?? ''}'.replaceAll(',', '.'));
  out['area'] = (area ?? 0).toString();
  final rooms = v[roomsKeyFor(v.type)];
  out['rooms'] = '${rooms is int ? rooms : 0}';
  return out;
}

dynamic _encode(FieldDef f, dynamic raw) {
  switch (f.kind) {
    case FK.number:
      final s = (raw ?? '').toString().replaceAll(' ', '').replaceAll(',', '.');
      if (s.isEmpty) return null;
      final n = num.tryParse(s);
      if (n == null) return null;
      return f.key.startsWith('a:') ? n : s;
    case FK.text:
      final s = (raw ?? '').toString().trim();
      return s.isEmpty ? null : s;
    case FK.single:
      return raw;
    case FK.multi:
      return raw is Set && raw.isNotEmpty ? raw : null;
    case FK.toggle:
      return raw == true ? true : (f.key.startsWith('a:') ? false : null);
    case FK.counter:
      return raw is int && raw > 0 ? raw : null;
    case FK.date:
      return raw is DateTime ? raw.toIso8601String().substring(0, 10) : null;
  }
}

/// Premier champ obligatoire manquant (message prêt à afficher), ou null.
String? missingRequired(DepositValues v, {required bool conditions}) {
  for (final s in sectionsFor(v.type)) {
    if (s.conditions != conditions || !s.visible(v)) continue;
    for (final f in s.fields) {
      if (!f.required || !f.visible(v)) continue;
      final raw = v[f.key];
      final empty = switch (f.kind) {
        FK.number => num.tryParse('${raw ?? ''}'.replaceAll(' ', '').replaceAll(',', '.')) == null,
        FK.text => '${raw ?? ''}'.trim().isEmpty,
        FK.multi => raw is! Set || raw.isEmpty,
        FK.counter => raw is! int || raw <= 0,
        _ => raw == null,
      };
      if (empty) return 'Complétez « ${f.label} » (${s.title}).';
    }
  }
  return null;
}
