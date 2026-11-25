import 'package:flutter/foundation.dart';

/// Adresse de l'API.
///
/// Pour un déploiement, passe l'adresse à la compilation, sans modifier ce fichier :
///   flutter build web --dart-define=API_URL=https://api.mon-site.com/api
///
/// Sinon :
///  - Émulateur Android : 10.0.2.2 (= le PC)
///  - Windows / Web     : localhost
///  - Vrai téléphone    : remplace par l'IP de ton PC, ex. 'http://192.168.1.20:3000/api'
const _apiUrlFromBuild = String.fromEnvironment('API_URL');

String get apiBaseUrl {
  if (_apiUrlFromBuild.isNotEmpty) return _apiUrlFromBuild;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:3000/api';
  }
  return 'http://localhost:3000/api';
}
