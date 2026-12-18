import 'package:material_ui/material_ui.dart';

/// Catégories et types de biens — repris de `src/data/propertyTypes.ts`,
/// `depositPropertyTypes.ts` et `categoryColors.ts` du site, pour garder les mêmes
/// identifiants (ce sont eux qui sont enregistrés en base).
class Category {
  final String id;
  final String label;
  final IconData icon;
  final Color color;
  const Category(this.id, this.label, this.icon, this.color);
}

class PropertyType {
  final String id;
  final String label;
  final String categoryId;
  const PropertyType(this.id, this.label, this.categoryId);
}

/// Catégories visibles publiquement (même ordre que le site ; Hébergement chez l'habitant et
/// Évènementiel sont masqués côté public).
const categories = <Category>[
  Category('RESIDENTIEL', 'Résidentiel', Icons.home_rounded, Color(0xFF22C55E)),
  Category('INDUSTRIEL', 'Industriel', Icons.factory_rounded, Color(0xFF6B7280)),
  Category('BUREAUX_COMMERCES', 'Bureaux et Commerces', Icons.business_rounded, Color(0xFF3B82F6)),
  Category('TERRAIN_FONCIER', 'Terrains et Foncier', Icons.park_rounded, Color(0xFFF59E0B)),
  Category('HOTELIER', 'Hébergement & Séjour', Icons.hotel_rounded, Color(0xFFF97316)),
];

const _allCategoriesForLookup = <Category>[
  ...categories,
  Category('HEBERGEMENT', 'Hébergement & Séjour', Icons.bed_rounded, Color(0xFFF97316)),
  Category('EVENEMENTIEL', 'Évènementiel', Icons.celebration_rounded, Color(0xFFEF4444)),
];

const defaultCategoryColor = Color(0xFF0094BD);

Category? categoryById(String? id) {
  for (final c in _allCategoriesForLookup) {
    if (c.id == id) return c;
  }
  return null;
}

/// Tous les types connus (pour afficher le libellé d'une annonce existante).
const propertyTypes = <PropertyType>[
  PropertyType('APPARTEMENT', 'Appartement', 'RESIDENTIEL'),
  PropertyType('VILLA', 'Villa', 'RESIDENTIEL'),
  PropertyType('NIVEAU_VILLA', 'Niveau de villa', 'RESIDENTIEL'),
  PropertyType('IMMEUBLE_RESIDENTIEL', "Immeuble d'appartements", 'RESIDENTIEL'),
  PropertyType('DUPLEX', 'Duplex', 'RESIDENTIEL'),
  PropertyType('TRIPLEX', 'Triplex', 'RESIDENTIEL'),
  PropertyType('STUDIO', 'Studio', 'RESIDENTIEL'),
  PropertyType('LOFT', 'Loft', 'RESIDENTIEL'),
  PropertyType('TERRAIN_RESIDENTIEL', 'Terrain résidentiel', 'TERRAIN_FONCIER'),
  PropertyType('TERRAIN_INDUSTRIEL', 'Terrain industriel', 'TERRAIN_FONCIER'),
  PropertyType('TERRAIN_AGRICOLE', 'Terrain agricole', 'TERRAIN_FONCIER'),
  PropertyType('TERRAIN_TOURISTIQUE', 'Terrain touristique', 'TERRAIN_FONCIER'),
  PropertyType('APPARTEMENT_COMMERCIAL', 'Appartement', 'BUREAUX_COMMERCES'),
  PropertyType('VILLA_COMMERCIALE', 'Villa', 'BUREAUX_COMMERCES'),
  PropertyType('NIVEAU_VILLA_COMMERCIAL', 'Niveau de villa', 'BUREAUX_COMMERCES'),
  PropertyType('IMMEUBLE_BUREAU', "Immeuble d'appartement", 'BUREAUX_COMMERCES'),
  PropertyType('BLOC_ADMINISTRATIF', 'Bloc administratif', 'BUREAUX_COMMERCES'),
  PropertyType('IMMEUBLE_COMMERCIAL', 'Bloc commercial', 'BUREAUX_COMMERCES'),
  PropertyType('LOCAL_COMMERCIAL', 'Local commercial', 'BUREAUX_COMMERCES'),
  PropertyType('CENTRE_AFFAIRES', "Centre d'affaires", 'BUREAUX_COMMERCES'),
  PropertyType('SHOWROOM', 'Showroom', 'BUREAUX_COMMERCES'),
  PropertyType('COWORKING', 'Espace co-working', 'BUREAUX_COMMERCES'),
  PropertyType('BUREAU_FLEXIBLE', 'Bureau flexible', 'BUREAUX_COMMERCES'),
  PropertyType('HANGAR', 'Hangar', 'INDUSTRIEL'),
  PropertyType('USINE', 'Usine', 'INDUSTRIEL'),
  PropertyType('CHAMBRE_FROIDE', 'Chambre froide', 'INDUSTRIEL'),
  PropertyType('CO_STOCKAGE', 'Co-stockage et entreposage', 'INDUSTRIEL'),
  PropertyType('DEPOT', 'Dépôt', 'INDUSTRIEL'),
  PropertyType('HOTEL', 'Hôtel', 'HOTELIER'),
  PropertyType('COMPLEXE_TOURISTIQUE', 'Complexe touristique', 'HOTELIER'),
  PropertyType('BUNGALOW', 'Bungalow', 'HOTELIER'),
  PropertyType('TERRAIN_HOTELIER', 'Terrain hôtelier', 'HOTELIER'),
  PropertyType('AUTRE_HOTEL', 'Autre structure hôtelière', 'HOTELIER'),
  PropertyType('ETABLISSEMENT_HEBERGEMENT', "Établissement d'hébergement", 'HOTELIER'),
  PropertyType('HEBERGEMENT_HOTELIER', 'Hébergement hôtelier étoilé', 'HEBERGEMENT'),
  PropertyType('MAISON_HOTES', "Maison d'hôtes", 'HEBERGEMENT'),
  PropertyType('COMPLEXE_TOURISTIQUE_HEBERGEMENT', 'Complexe touristique', 'HEBERGEMENT'),
  PropertyType('AUTRE_HEBERGEMENT', 'Autre hébergement', 'HEBERGEMENT'),
  PropertyType('HEBERGEMENT_SEJOUR', 'Location de séjour / vacances', 'HEBERGEMENT'),
  PropertyType('SALLE_FETES', 'Salle des fêtes', 'EVENEMENTIEL'),
  PropertyType('SALLE_CONFERENCE', 'Salle de conférence', 'EVENEMENTIEL'),
  PropertyType('SALLE_FORMATION', 'Salle de formation', 'EVENEMENTIEL'),
  PropertyType('SALLE_DINER', 'Salle de dîner', 'EVENEMENTIEL'),
];

PropertyType? propertyTypeById(String? id) {
  if (id == null) return null;
  final up = id.toUpperCase();
  for (final t in propertyTypes) {
    if (t.id == up) return t;
  }
  return null;
}

/// Types proposés dans le formulaire de dépôt simplifié de l'application (les fiches très
/// spécifiques — hôtel, chambre froide, usine… — restent à déposer depuis le site, qui a les
/// formulaires détaillés).
const mobileDepositTypes = <String>[
  'APPARTEMENT', 'VILLA', 'NIVEAU_VILLA', 'DUPLEX', 'TRIPLEX', 'STUDIO',
  'TERRAIN_RESIDENTIEL', 'TERRAIN_AGRICOLE', 'TERRAIN_INDUSTRIEL', 'TERRAIN_TOURISTIQUE',
  'LOCAL_COMMERCIAL', 'APPARTEMENT_COMMERCIAL', 'VILLA_COMMERCIALE', 'SHOWROOM', 'BUREAU_FLEXIBLE',
  'HANGAR', 'DEPOT',
];

const transactionLabels = {
  'SALE': 'Vente',
  'RENTAL': 'Location',
  'HOLIDAY_RENTAL': 'Location vacances',
};

IconData iconForType(String? id) {
  switch ((id ?? '').toUpperCase()) {
    case 'APPARTEMENT':
    case 'APPARTEMENT_COMMERCIAL':
    case 'IMMEUBLE_RESIDENTIEL':
    case 'IMMEUBLE_BUREAU':
      return Icons.apartment_rounded;
    case 'VILLA':
    case 'VILLA_COMMERCIALE':
    case 'NIVEAU_VILLA':
    case 'NIVEAU_VILLA_COMMERCIAL':
      return Icons.villa_rounded;
    case 'DUPLEX':
    case 'TRIPLEX':
      return Icons.layers_rounded;
    case 'STUDIO':
    case 'LOFT':
      return Icons.weekend_rounded;
    case 'LOCAL_COMMERCIAL':
    case 'SHOWROOM':
      return Icons.storefront_rounded;
    case 'HANGAR':
    case 'DEPOT':
    case 'CO_STOCKAGE':
      return Icons.warehouse_rounded;
    case 'USINE':
      return Icons.factory_rounded;
    case 'CHAMBRE_FROIDE':
      return Icons.ac_unit_rounded;
    case 'BUREAU_FLEXIBLE':
    case 'COWORKING':
    case 'CENTRE_AFFAIRES':
    case 'BLOC_ADMINISTRATIF':
      return Icons.business_center_rounded;
    case 'HOTEL':
    case 'ETABLISSEMENT_HEBERGEMENT':
      return Icons.hotel_rounded;
  }
  if ((id ?? '').startsWith('TERRAIN')) return Icons.landscape_rounded;
  return Icons.home_work_rounded;
}

/// Libellés des valeurs codées les plus courantes (état, cuisine, chauffage…).
const valueLabels = {
  'NEUF': 'Neuf',
  'RENOVE': 'Rénové',
  'BON_ETAT': 'Bon état',
  'A_RENOVER': 'À rénover',
  'A_DEMOLIR': 'À démolir',
  'INACHEVE': 'Inachevé',
  'AMERICAINE': 'Américaine',
  'OUVERTE': 'Ouverte',
  'FERMEE': 'Fermée',
  'SEMI_OUVERTE': 'Semi-ouverte',
  'EQUIPEE': 'Équipée',
  'AMENAGEE': 'Aménagée',
  'CENTRAL': 'Central',
  'CENTRALISE': 'Centralisé',
  'SOL': 'Au sol',
  'GAZ': 'À gaz',
  'SPLIT': 'Split',
  'SPLITS': 'Splits',
  'SANS': 'Sans',
  'INDIVIDUEL': 'Individuel',
  'COMMUN': 'Commun',
  'FIXED': 'Prix fixe',
  'NEGOTIABLE': 'Négociable',
  'OUI': 'Oui',
  'NON': 'Non',
  'GARDEN': 'Jardin',
  'SECURITY_CAMERAS': 'Caméras',
  'TERRACE': 'Terrasse',
  'POOL': 'Piscine',
  'GARAGE': 'Garage',
  'AIR_CONDITIONER': 'Climatisation',
  'CELLAR': 'Sous-sol',
  'CLOSET': 'Placard',
  'PARKING': 'Parking',
  'BALCONY': 'Balcon',
  'PLATES': 'Plaques',
  'OVEN': 'Four',
  'HOOD': 'Hotte',
  'DISHWASHER': 'Lave-vaisselle',
  'MICROWAVE': 'Micro-onde',
  'FRIDGE': 'Frigo',
  'WASHING_MACHINE': 'Machine à laver',
  'NO_APPLIANCES': 'Cuisine vide',
  'PLAYGROUND': 'Espace extérieur',
  'BARBECUE': 'Barbecue',
  'ELEVATOR': 'Ascenseur',
  'WATER_TANK': 'Bâche à eau',
  'GENERATOR': 'Groupe électrogène',
  'CENTRAL_HEATING': 'Chauffage central',
  'CAMERAS': 'Caméras',
  'ALARM': 'Alarme',
  'GUARDIAN': 'Gardiennage 24/7',
  'FIBER': 'Fibre',
  'ADSL': 'ADSL',
  'PHONE_LINE': 'Ligne fixe',
};

/// « BON_ETAT » -> « Bon état » ; repli : « SOME_VALUE » -> « Some value ».
String prettyValue(Object? raw) {
  if (raw == null) return '';
  final s = raw.toString();
  final known = valueLabels[s.toUpperCase()];
  if (known != null) return known;
  if (!s.contains('_') && s != s.toUpperCase()) return s;
  final lower = s.replaceAll('_', ' ').toLowerCase();
  return lower.isEmpty ? lower : lower[0].toUpperCase() + lower.substring(1);
}

/// Équipements proposés au dépôt — mêmes identifiants que le formulaire du site
/// (VILLA_EQUIPMENTS dans deposit/page.tsx), regroupés par champ envoyé au backend.
const depositEquipments = <String, List<(String, String, IconData)>>{
  'exteriorFeatures': [
    ('garden', 'Jardin', Icons.park_outlined),
    ('terrace', 'Terrasse', Icons.wb_sunny_outlined),
    ('balcony', 'Balcon', Icons.balcony_outlined),
    ('pool', 'Piscine', Icons.pool_outlined),
    ('elevator', 'Ascenseur', Icons.elevator_outlined),
    ('barbecue', 'Barbecue', Icons.outdoor_grill_outlined),
  ],
  'kitchenEquipment': [
    ('plates', 'Plaques', Icons.grid_view_outlined),
    ('oven', 'Four', Icons.microwave_outlined),
    ('fridge', 'Frigo', Icons.kitchen_outlined),
    ('washing_machine', 'Machine à laver', Icons.local_laundry_service_outlined),
  ],
  'utilities': [
    ('water_tank', 'Bâche à eau', Icons.water_drop_outlined),
    ('generator', 'Groupe électrogène', Icons.bolt_outlined),
    ('central_heating', 'Chauffage central', Icons.local_fire_department_outlined),
  ],
  'securityFeatures': [
    ('cameras', 'Caméras', Icons.videocam_outlined),
    ('alarm', 'Alarme', Icons.notifications_active_outlined),
    ('guardian', 'Gardiennage 24/7', Icons.shield_outlined),
  ],
  'connectivity': [
    ('fiber', 'Fibre', Icons.wifi_rounded),
    ('adsl', 'ADSL', Icons.router_outlined),
    ('phone_line', 'Ligne fixe', Icons.phone_outlined),
  ],
};
