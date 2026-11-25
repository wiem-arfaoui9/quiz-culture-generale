import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';
import 'models.dart';

enum RestoreResult { loggedIn, loggedOut, offline }

/// Utilisateur connecté, jeton conservé entre deux lancements, et signal de rafraîchissement.
class Session extends ChangeNotifier {
  Session() {
    api.onUnauthorized = () {
      if (user == null) return;
      expired = true;
      _clear();
    };
  }

  static const _tokenKey = 'quizmaster.token';

  final Api api = Api();
  AppUser? user;

  /// Vrai quand la session vient d'être fermée par le serveur (jeton expiré).
  bool expired = false;

  /// Incrémenté après chaque partie terminée : les écrans rechargent leurs données.
  int dataVersion = 0;

  bool get isLoggedIn => user != null;
  bool get isAdmin => user?.isAdmin ?? false;

  /// Au démarrage : reprend la session enregistrée si le jeton est encore valide.
  Future<RestoreResult> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_tokenKey);
    if (saved == null) return RestoreResult.loggedOut;
    api.token = saved;
    try {
      user = await api.me();
      notifyListeners();
      return RestoreResult.loggedIn;
    } on ApiException catch (e) {
      if (e.isNetwork || (e.status ?? 0) >= 500) return RestoreResult.offline;
      await _clear();
      return RestoreResult.loggedOut;
    }
  }

  Future<void> _applyAuth(Json data) async {
    api.token = data['token'] as String;
    user = AppUser.fromJson(Json.from(data['user'] as Map));
    expired = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, api.token!);
    notifyListeners();
  }

  Future<void> login(String username, String password) async => _applyAuth(await api.login(username, password));

  /// L'inscription connecte directement le nouveau joueur.
  Future<void> register(String username, String password) async => _applyAuth(await api.register(username, password));

  Future<void> logout() => _clear();

  Future<void> _clear() async {
    api.token = null;
    user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    notifyListeners();
  }

  void dataChanged() {
    dataVersion++;
    notifyListeners();
  }
}
