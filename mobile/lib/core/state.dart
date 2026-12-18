import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import 'api.dart';

/// Session de l'utilisateur (même compte que sur le site).
class AuthState extends ChangeNotifier {
  AppUser? user;
  bool ready = false;

  bool get isLoggedIn => user != null;

  Future<void> restore() async {
    final token = await Api.instance.readToken();
    if (token != null) {
      try {
        await refresh();
      } catch (_) {
        // Jeton expiré ou serveur injoignable : on reste déconnecté sans bloquer l'app.
        user = null;
      }
    }
    ready = true;
    notifyListeners();
  }

  Future<void> refresh() async {
    final res = await Api.instance.dio.get('/users/me');
    user = AppUser((res.data as Map).cast<String, dynamic>());
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final res = await Api.instance.dio.post('/auth/login', data: {
      'email': email.trim().toLowerCase(),
      'password': password,
    });
    final token = res.data['access_token'] as String;
    await Api.instance.saveToken(token);
    user = AppUser((res.data['user'] as Map).cast<String, dynamic>());
    notifyListeners();
    try {
      await refresh();
    } catch (_) {}
  }

  Future<void> register(Map<String, dynamic> body) async {
    await Api.instance.dio.post('/auth/register', data: body);
  }

  Future<void> logout() async {
    await Api.instance.clearToken();
    user = null;
    notifyListeners();
  }
}

/// Favoris synchronisés avec le compte (les mêmes que sur le site).
class FavoritesState extends ChangeNotifier {
  final Set<int> ids = {};
  List<Announce> items = [];
  bool loading = false;

  Future<void> load() async {
    loading = true;
    notifyListeners();
    try {
      final res = await Api.instance.dio.get('/favorites/me');
      final list = (res.data as List).cast<Map>();
      items = list
          .map((f) => f['announce'] is Map ? Announce((f['announce'] as Map).cast<String, dynamic>()) : null)
          .whereType<Announce>()
          .toList();
      ids
        ..clear()
        ..addAll(list.map((f) => (f['announceId'] ?? (f['announce'] as Map?)?['id']) as int));
    } catch (_) {}
    loading = false;
    notifyListeners();
  }

  void clear() {
    ids.clear();
    items = [];
    notifyListeners();
  }

  bool isFav(int id) => ids.contains(id);

  Future<void> toggle(Announce a) async {
    final was = ids.contains(a.id);
    // Mise à jour immédiate (optimiste), annulée si le serveur refuse.
    if (was) {
      ids.remove(a.id);
      items.removeWhere((e) => e.id == a.id);
    } else {
      ids.add(a.id);
      items.insert(0, a);
    }
    notifyListeners();
    try {
      await Api.instance.dio.post('/favorites/${a.id}');
    } catch (e) {
      if (was) {
        ids.add(a.id);
        items.insert(0, a);
      } else {
        ids.remove(a.id);
        items.removeWhere((e) => e.id == a.id);
      }
      notifyListeners();
      rethrow;
    }
  }
}

/// Annonces publiées (validées) — même liste que la page « Recherche » du site.
class AnnouncesState extends ChangeNotifier {
  List<Announce> all = [];
  bool loading = false;
  String? error;
  DateTime? _loadedAt;

  Future<void> load({bool force = false}) async {
    if (!force && _loadedAt != null && DateTime.now().difference(_loadedAt!) < const Duration(minutes: 2)) {
      return;
    }
    loading = true;
    error = null;
    notifyListeners();
    try {
      final res = await Api.instance.dio.get('/announces');
      all = (res.data as List).map((e) => Announce((e as Map).cast<String, dynamic>())).toList()
        ..sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
      _loadedAt = DateTime.now();
    } catch (e) {
      error = Api.errorMessage(e);
    }
    loading = false;
    notifyListeners();
  }

  List<Announce> get featured {
    final f = all.where((a) => a.isFeatured).toList();
    return f.isNotEmpty ? f : all.take(6).toList();
  }
}

class Wilaya {
  final String code;
  final String name;
  Wilaya(this.code, this.name);
}

/// Wilayas et communes : mêmes listes (et mêmes noms) que le formulaire de dépôt du site.
class Geo {
  static List<Wilaya> wilayas = [];
  static Map<String, List<String>> communes = {};

  static Future<void> load() async {
    if (wilayas.isNotEmpty) return;
    final w = jsonDecode(await rootBundle.loadString('assets/data/wilayas.json')) as List;
    wilayas = w.map((e) => Wilaya(e['code'] as String, e['name'] as String)).toList()
      ..sort((a, b) => a.code.compareTo(b.code));
    final c = jsonDecode(await rootBundle.loadString('assets/data/communes.json')) as List;
    for (final e in c) {
      communes.putIfAbsent(e['w'] as String, () => []).add(e['name'] as String);
    }
    for (final l in communes.values) {
      l.sort();
    }
  }
}
