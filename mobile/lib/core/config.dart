/// Configuration de l'application.
///
/// L'adresse de l'API est la MÊME que celle du site : tout ce qui est publié depuis le site
/// apparaît dans l'application, et inversement.
/// Pour pointer vers un autre serveur (tests en local par exemple) :
///   flutter run --dart-define=API_URL=http://10.0.2.2:8000
class AppConfig {
  static const String apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://api.patrimoine-immobilier.dz',
  );

  /// Adresse du site (liens « Voir sur le site », partage d'une annonce).
  static const String siteUrl = String.fromEnvironment(
    'SITE_URL',
    defaultValue: 'https://patrimoine-immobilier.dz',
  );

  /// Transforme un chemin renvoyé par l'API (`uploads/images-123.webp`) en URL complète.
  static String mediaUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http')) return path;
    var clean = path.replaceAll('\\', '/');
    if (clean.startsWith('/')) clean = clean.substring(1);
    return '$apiUrl/$clean';
  }
}
