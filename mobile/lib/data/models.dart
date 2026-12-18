import 'dart:convert';

import 'package:intl/intl.dart';

import '../core/config.dart';
import 'catalog.dart';

dynamic _json(Object? v) {
  if (v == null) return null;
  if (v is! String) return v;
  try {
    return jsonDecode(v);
  } catch (_) {
    return null;
  }
}

class Contact {
  final String phone;
  final bool whatsapp;
  final bool viber;
  final bool telegram;
  Contact(this.phone, {this.whatsapp = false, this.viber = false, this.telegram = false});

  factory Contact.fromJson(Map m) => Contact(
        (m['phone'] ?? '').toString(),
        whatsapp: m['hasWhatsapp'] == true || m['whatsapp'] == true,
        viber: m['hasViber'] == true || m['viber'] == true,
        telegram: m['hasTelegram'] == true || m['telegram'] == true,
      );

  Map<String, dynamic> toJson() =>
      {'phone': phone, 'hasWhatsapp': whatsapp, 'hasViber': viber, 'hasTelegram': telegram};
}

class Owner {
  final int id;
  final String name;
  final String? phone;
  final String? email;
  final String? avatar;
  final bool isPro;
  Owner({required this.id, required this.name, this.phone, this.email, this.avatar, this.isPro = false});

  factory Owner.fromJson(Map m) {
    final isPro = m['userType'] == 'SOCIETE';
    final person = [m['firstName'], m['lastName']].where((e) => e != null && '$e'.isNotEmpty).join(' ');
    final name = isPro && (m['companyName'] ?? '').toString().isNotEmpty ? m['companyName'].toString() : person;
    return Owner(
      id: (m['id'] ?? 0) as int,
      name: name.isEmpty ? 'Annonceur' : name,
      phone: m['phone']?.toString(),
      email: m['email']?.toString(),
      avatar: (m['agencyLogoUrl'] ?? m['imageUrl'])?.toString(),
      isPro: isPro,
    );
  }
}

/// Une annonce telle que renvoyée par `GET /announces` et `GET /announces/:id`.
class Announce {
  final Map<String, dynamic> raw;
  Announce(this.raw);

  Map<String, dynamic> get property => (raw['property'] as Map?)?.cast<String, dynamic>() ?? {};

  int get id => raw['id'] as int;
  String get reference => (raw['reference'] ?? '').toString();
  String get status => (raw['status'] ?? '').toString();
  String get type => (raw['type'] ?? '').toString();
  bool get isSale => type == 'SALE';
  double get price => (raw['price'] as num?)?.toDouble() ?? 0;
  String? get priceUnit => raw['priceUnit']?.toString();
  String? get priceType => raw['priceType']?.toString();
  int get views => (raw['nbViews'] as num?)?.toInt() ?? 0;
  DateTime? get createdAt => DateTime.tryParse(raw['createdAt']?.toString() ?? '');
  bool get exclusive => raw['exclusive'] == true;

  bool get isFeatured {
    final until = DateTime.tryParse(raw['featuredUntil']?.toString() ?? '');
    final from = DateTime.tryParse(raw['featuredFrom']?.toString() ?? '');
    final now = DateTime.now();
    return until != null && until.isAfter(now) && (from == null || from.isBefore(now));
  }

  String get propertyTypeId => (property['propertyType'] ?? '').toString().toUpperCase();
  PropertyType? get propertyType => propertyTypeById(propertyTypeId);
  Category? get category => categoryById(propertyType?.categoryId);
  String get typeLabel => propertyType?.label ?? prettyValue(propertyTypeId);
  String get transactionLabel => transactionLabels[type] ?? type;

  String get commune {
    final town = (property['address'] as Map?)?['town'] as Map?;
    return (town?['nameFr'] ?? property['commune'] ?? '').toString();
  }

  String get wilaya {
    final city = ((property['address'] as Map?)?['town'] as Map?)?['city'] as Map?;
    return (city?['nameFr'] ?? '').toString();
  }

  String get street => ((property['address'] as Map?)?['street'] ?? '').toString();

  String get location {
    final parts = [commune, wilaya].where((e) => e.isNotEmpty).toSet().toList();
    return parts.isEmpty ? 'Algérie' : parts.join(' - ');
  }

  String get title {
    final t = (raw['title'] ?? '').toString().trim();
    if (t.isNotEmpty) return t;
    return '$typeLabel à ${commune.isNotEmpty ? commune : location}';
  }

  String get description => (raw['shortDescription'] ?? '').toString();

  /// Photos (photo principale en premier).
  List<String> get images {
    final list = ((property['images'] as List?) ?? []).cast<Map>().toList();
    final mainIdx = list.indexWhere((i) => i['isMain'] == true);
    if (mainIdx > 0) list.insert(0, list.removeAt(mainIdx));
    return list.map((i) => AppConfig.mediaUrl(i['url']?.toString())).where((u) => u.isNotEmpty).toList();
  }

  String? get cover => images.isEmpty ? null : images.first;

  List<String> get videos {
    final v = _json(property['videos']);
    if (v is List) return v.map((e) => AppConfig.mediaUrl(e.toString())).toList();
    return [];
  }

  double? get area => _num(property['area']);
  double? get landArea => _num(property['landArea']);
  double? get builtArea => _num(property['builtArea']);
  int? get rooms => _num(property['nbRooms'])?.toInt();
  int? get bathrooms => _num(property['nbBathrooms'])?.toInt();
  int? get floors => _num(property['nbFloors'])?.toInt();
  String? get typology => property['typology']?.toString();

  static double? _num(Object? v) {
    if (v == null) return null;
    if (v is num) return v == 0 ? null : v.toDouble();
    final d = double.tryParse(v.toString());
    return d == 0 ? null : d;
  }

  Map<String, dynamic> get amenities {
    final a = _json(property['amenities']);
    return a is Map ? a.cast<String, dynamic>() : {};
  }

  List<Contact> get contacts {
    final c = _json(property['contacts']);
    if (c is List) {
      return c.whereType<Map>().map(Contact.fromJson).where((c) => c.phone.isNotEmpty).toList();
    }
    final p = owner?.phone;
    return p == null || p.isEmpty ? [] : [Contact(p)];
  }

  Owner? get owner => raw['user'] is Map ? Owner.fromJson(raw['user'] as Map) : null;

  String? get mapsLink {
    final m = property['mapsLink']?.toString();
    return m == null || m.isEmpty ? null : m;
  }

  /// 2 à 3 critères clés affichés sur les cartes.
  List<String> get keySpecs {
    final out = <String>[];
    final cat = propertyType?.categoryId;
    if (cat == 'TERRAIN_FONCIER') {
      final a = landArea ?? area;
      if (a != null) out.add('${formatNumber(a)} m²');
      final f = _num(property['facadesCount']);
      if (f != null) out.add('${f.toInt()} façade${f > 1 ? 's' : ''}');
    } else {
      if (typology != null && typology!.isNotEmpty) out.add(typology!);
      if (area != null) out.add('${formatNumber(area!)} m²');
      if (rooms != null && out.length < 3 && typology == null) out.add('$rooms ch.');
      if (bathrooms != null && out.length < 3) out.add('$bathrooms sdb');
    }
    return out.take(3).toList();
  }
}

final _numberFormat = NumberFormat.decimalPattern('fr');

String formatNumber(num v) => _numberFormat.format(v % 1 == 0 ? v.toInt() : v);

/// Prix tel qu'affiché sur le site : « 12 500 000 DA » (+ unité au m² / mois).
String formatPrice(Announce a) {
  if (a.price <= 0) return 'Prix sur demande';
  final unit = (a.priceUnit ?? '').endsWith('_M2') ? ' DA/m²' : ' DA';
  final per = a.type == 'RENTAL' ? ' / mois' : '';
  return '${formatNumber(a.price)}$unit$per';
}

/// Prix court pour les petites cartes : 12,5 M DA / 1,2 Md DA.
String formatPriceShort(Announce a) => a.price <= 0 ? 'Sur demande' : formatAmountShort(a.price);

/// Montant court : 12,5 M DA / 1,2 Md DA.
String formatAmountShort(num p) {
  final f = NumberFormat('#,##0.#', 'fr');
  if (p >= 1e9) return '${f.format(p / 1e9)} Md DA';
  if (p >= 1e6) return '${f.format(p / 1e6)} M DA';
  return '${formatNumber(p)} DA';
}

class AppUser {
  final Map<String, dynamic> raw;
  AppUser(this.raw);
  int get id => raw['id'] as int;
  String get email => (raw['email'] ?? '').toString();
  String get firstName => (raw['firstName'] ?? '').toString();
  String get lastName => (raw['lastName'] ?? '').toString();
  bool get isPro => raw['userType'] == 'SOCIETE';
  String get displayName {
    if (isPro && (raw['companyName'] ?? '').toString().isNotEmpty) return raw['companyName'].toString();
    final n = '$firstName $lastName'.trim();
    return n.isEmpty ? email : n;
  }

  String? get avatar {
    final a = (raw['agencyLogoUrl'] ?? raw['imageUrl'])?.toString();
    return a == null || a.isEmpty ? null : AppConfig.mediaUrl(a);
  }

  bool get adminVerified => raw['adminVerified'] == true;
  int get points {
    final p = raw['points'];
    if (p is Map) return (p['currentPoints'] as num?)?.toInt() ?? 0;
    return 0;
  }
}
