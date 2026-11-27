import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'config.dart';
import 'models.dart';

class ApiException implements Exception {
  final String message;
  final int? status;
  ApiException(this.message, [this.status]);

  bool get isNetwork => status == null;

  @override
  String toString() => message;
}

/// Toutes les requêtes vers le backend Node.js / MySQL.
class Api {
  Api({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  String? token;

  /// Appelé quand le serveur refuse le jeton (session expirée, compte supprimé…).
  void Function()? onUnauthorized;

  Future<dynamic> _send(String method, String path, {Object? body, Map<String, String>? query}) async {
    var uri = Uri.parse('$apiBaseUrl$path');
    if (query != null && query.isNotEmpty) uri = uri.replace(queryParameters: query);

    final request = http.Request(method, uri)..headers['Accept'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    http.Response res;
    try {
      res = await http.Response.fromStream(await _client.send(request).timeout(const Duration(seconds: 15)));
    } on TimeoutException {
      throw ApiException('Le serveur ne répond pas. Vérifie ta connexion puis réessaie.');
    } catch (_) {
      throw ApiException("Serveur injoignable. Vérifie que l'API est lancée et que l'adresse est correcte.");
    }

    dynamic data;
    if (res.bodyBytes.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(res.bodyBytes));
      } on FormatException {
        data = null;
      }
    }

    if (res.statusCode >= 400) {
      final message = data is Map && data['message'] != null ? '${data['message']}' : 'Erreur ${res.statusCode}.';
      if (res.statusCode == 401 && token != null && !path.startsWith('/auth/login')) {
        onUnauthorized?.call();
      }
      throw ApiException(message, res.statusCode);
    }
    return data;
  }

  Json _map(dynamic d) => Json.from(d as Map);
  List<Json> _maps(dynamic d) => (d as List).map((e) => Json.from(e as Map)).toList();

  // ---- authentification ----
  Future<Json> register(String username, String password) async =>
      _map(await _send('POST', '/auth/register', body: {'username': username, 'password': password}));

  Future<Json> login(String username, String password) async =>
      _map(await _send('POST', '/auth/login', body: {'username': username, 'password': password}));

  Future<AppUser> me() async => AppUser.fromJson(_map(_map(await _send('GET', '/auth/me'))['user']));

  Future<void> changePassword(String current, String next) =>
      _send('PUT', '/auth/password', body: {'currentPassword': current, 'newPassword': next});

  // ---- catégories et quiz ----
  Future<List<QuizCategory>> categories() async =>
      _maps(await _send('GET', '/categories')).map(QuizCategory.fromJson).toList();

  Future<QuizCategory> category(int id) async => QuizCategory.fromJson(_map(await _send('GET', '/categories/$id')));

  Future<QuizDetails> quizDetails(int categoryId, int? level) async => QuizDetails.fromJson(_map(await _send(
        'GET',
        '/categories/$categoryId/quiz',
        query: level == null ? null : {'level': '$level'},
      )));

  // ---- jeu (toute la logique et le score sont gérés par le serveur) ----
  Future<GameState> startGame(int categoryId, {int? level}) async => GameState.fromJson(_map(await _send(
        'POST',
        '/games',
        body: level == null
            ? {'categoryId': categoryId, 'mode': 'challenge'}
            : {'categoryId': categoryId, 'mode': 'level', 'level': level},
      )));

  Future<GameState> gameState(String gameId) async => GameState.fromJson(_map(await _send('GET', '/games/$gameId')));

  /// [choice] = index affiché (0 à 3), ou null quand le temps est écoulé.
  Future<AnswerResult> answer(String gameId, int questionId, int? choice) async => AnswerResult.fromJson(
      _map(await _send('POST', '/games/$gameId/answer', body: {'questionId': questionId, 'choice': choice})));

  Future<GameState> nextQuestion(String gameId) async =>
      GameState.fromJson(_map(await _send('POST', '/games/$gameId/next')));

  Future<(List<int>, int)> fifty(String gameId) async {
    final d = _map(await _send('POST', '/games/$gameId/fifty'));
    return ((d['hidden'] as List).map((e) => (e as num).toInt()).toList(), (d['hints'] as num).toInt());
  }

  //---AI hint ----
// ---- AI Hint ----
Future<String> aiHint(String gameId, int questionId) async {
  final d = _map(await _send(
    'POST',
    '/games/$gameId/hint',
    body: {'questionId': questionId},
  ));

  return d['hint'] as String;
}
  Future<void> abandonGame(String gameId) => _send('DELETE', '/games/$gameId');

  // ---- historique, profil, classement ----
  Future<HistoryChunk> history({int limit = 20, int offset = 0}) async => HistoryChunk.fromJson(
      _map(await _send('GET', '/me/history', query: {'limit': '$limit', 'offset': '$offset'})));

  Future<GameReview> review(int scoreId) async => GameReview.fromJson(_map(await _send('GET', '/me/history/$scoreId')));

  Future<ProfileStats> stats() async => ProfileStats.fromJson(_map(await _send('GET', '/me/stats')));

  Future<Leaderboard> leaderboard({int? categoryId, String period = 'all'}) async =>
      Leaderboard.fromJson(_map(await _send('GET', '/leaderboard', query: {
        'period': period,
        if (categoryId != null) 'categoryId': '$categoryId',
      })));

  // ---- administration ----
  Future<void> createCategory(String name, String icon) =>
      _send('POST', '/categories', body: {'name': name, 'icon': icon});

  Future<void> updateCategory(int id, String name, String icon) =>
      _send('PUT', '/categories/$id', body: {'name': name, 'icon': icon});

  Future<void> deleteCategory(int id) => _send('DELETE', '/categories/$id');

  Future<List<Question>> questionsOf(int categoryId) async =>
      _maps(await _send('GET', '/categories/$categoryId/questions')).map(Question.fromJson).toList();

  Future<void> saveQuestion(Question q) => q.id == 0
      ? _send('POST', '/questions', body: q.toJson())
      : _send('PUT', '/questions/${q.id}', body: q.toJson());

  Future<void> deleteQuestion(int id) => _send('DELETE', '/questions/$id');
}
