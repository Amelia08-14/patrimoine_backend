import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'config.dart';

/// Client HTTP unique, branché sur le même backend NestJS que le site.
class Api {
  Api._() {
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) async {
      final token = await storage.read(key: _tokenKey);
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
      handler.next(options);
    }));
  }

  static final Api instance = Api._();
  static const _tokenKey = 'token';
  final storage = const FlutterSecureStorage();

  final Dio dio = Dio(BaseOptions(
    baseUrl: AppConfig.apiUrl,
    connectTimeout: const Duration(seconds: 20),
    receiveTimeout: const Duration(seconds: 40),
    headers: {'Accept': 'application/json'},
  ));

  Future<void> saveToken(String token) => storage.write(key: _tokenKey, value: token);
  Future<void> clearToken() => storage.delete(key: _tokenKey);
  Future<String?> readToken() => storage.read(key: _tokenKey);

  /// Message d'erreur lisible (le backend renvoie `message` en chaîne ou en liste).
  static String errorMessage(Object e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map && data['message'] != null) {
        final m = data['message'];
        if (m is List) return m.join('\n');
        return m.toString();
      }
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.receiveTimeout) {
        return 'Connexion impossible. Vérifiez votre réseau.';
      }
      if (e.response?.statusCode == 401) return 'Session expirée, reconnectez-vous.';
    }
    return 'Une erreur est survenue. Réessayez.';
  }
}
