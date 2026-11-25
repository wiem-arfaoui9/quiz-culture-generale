// Vérifie que les modèles lisent correctement de vraies réponses de l'API
// (réponses enregistrées depuis le backend QuizMaster).
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizmaster/format.dart';
import 'package:quizmaster/models.dart';

const _answer = r'''{"correct": true, "timedOut": false, "chosenIndex": 2, "correctIndex": 2, "explanation": "Fe vient du latin ferrum, le fer.", "points": 30, "score": 180, "levelResult": {"level": 3, "correct": 3, "total": 3, "threshold": 2, "passed": true, "nextLevel": null, "bonusHint": false}, "finished": true, "result": {"scoreId": 1, "won": true, "mode": "challenge", "levelReached": 3, "points": 180, "correct": 9, "total": 9, "accuracy": 100, "durationSec": 1, "previousBest": 0, "isNewBest": true, "levels": [{"level": 1, "correct": 3, "total": 3, "threshold": 2, "passed": true, "nextLevel": 2, "bonusHint": true}, {"level": 2, "correct": 3, "total": 3, "threshold": 2, "passed": true, "nextLevel": 3, "bonusHint": true}, {"level": 3, "correct": 3, "total": 3, "threshold": 2, "passed": true, "nextLevel": null, "bonusHint": false}]}, "game": {"id": "df3ab220-e050-46f9-8894-b9305fe790ac", "category": {"id": 1, "name": "Culture générale", "icon": "🌍"}, "mode": "challenge", "level": 3, "maxLevel": 3, "status": "finished", "score": 180, "hints": 5, "questionNumber": 3, "questionsInLevel": 3, "levelCorrect": 3, "passThreshold": 2, "answeredTotal": 9, "timeLimit": 30, "remainingMs": null, "hidden": [], "question": null}}''';
const _stats = r'''{"games": 1, "totalPoints": 180, "bestScore": 180, "correctAnswers": 9, "answeredQuestions": 9, "accuracy": 100, "playTimeSec": 1, "globalRank": 1, "globalPoints": 180, "totalPlayers": 1, "categories": [{"id": 1, "name": "Culture générale", "icon": "🌍", "games": 1, "best": 180, "accuracy": 100}, {"id": 3, "name": "Gastronomie", "icon": "🍕", "games": 0, "best": 0, "accuracy": null}, {"id": 4, "name": "Musique", "icon": "🎵", "games": 0, "best": 0, "accuracy": null}, {"id": 2, "name": "Sport", "icon": "⚽", "games": 0, "best": 0, "accuracy": null}], "recent": [{"id": 1, "points": 180, "accuracy": 100, "category": "Culture générale", "playedAt": "2026-11-24T21:03:14.000Z"}]}''';
const _categories = r'''[{"id": 1, "name": "Culture générale", "icon": "🌍", "questionCount": 9, "best": 0, "games": 0, "challengeBest": 0, "levels": [{"level": 1, "timeLimit": 20, "pointsPerQuestion": 10, "questionCount": 3, "totalQuestions": 3, "best": 0, "games": 0}, {"level": 2, "timeLimit": 25, "pointsPerQuestion": 20, "questionCount": 3, "totalQuestions": 3, "best": 0, "games": 0}, {"level": 3, "timeLimit": 30, "pointsPerQuestion": 30, "questionCount": 3, "totalQuestions": 3, "best": 0, "games": 0}]}]''';

void main() {
  test('réponse finale d\'une partie (défi complet)', () {
    final r = AnswerResult.fromJson(jsonDecode(_answer) as Json);
    expect(r.finished, isTrue);
    expect(r.result, isNotNull);
    expect(r.result!.points, 180);
    expect(r.result!.won, isTrue);
    expect(r.result!.levels.length, 3);
    expect(r.game.status, 'finished');
    expect(r.game.question, isNull);
  });

  test('statistiques du profil', () {
    final s = ProfileStats.fromJson(jsonDecode(_stats) as Json);
    expect(s.games, 1);
    expect(s.totalPoints, 180);
    expect(s.accuracy, 100);
    expect(s.recent.single.points, 180);
    expect(s.categories, isNotEmpty);
  });

  test('catégories et niveaux', () {
    final list = (jsonDecode(_categories) as List).map((e) => QuizCategory.fromJson(e as Json)).toList();
    expect(list.single.levels.length, 3);
    expect(list.single.levels.first.pointsPerQuestion, 10);
  });

  test('mise en forme', () {
    expect(formatDuration(42), '42 s');
    expect(formatDuration(75), '1 min 15 s');
    expect(formatDuration(120), '2 min');
    expect(formatPoints(12345), '12\u202F345');
    expect(plural(1, 'partie'), '1 partie');
    expect(plural(3, 'partie'), '3 parties');
    expect(levelName(3), 'Difficile');
  });
}
