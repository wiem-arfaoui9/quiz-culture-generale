// Modèles de données, alignés sur les réponses JSON de l'API.

typedef Json = Map<String, dynamic>;

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intOrNull(dynamic v) => v == null ? null : (v as num).toInt();
String _str(dynamic v) => v == null ? '' : '$v';
DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();
List<Json> _list(dynamic v) => v == null ? const [] : (v as List).map((e) => Json.from(e as Map)).toList();

class AppUser {
  final int id;
  final String username;
  final String role;
  final DateTime? createdAt;
  const AppUser({required this.id, required this.username, required this.role, this.createdAt});

  bool get isAdmin => role == 'Admin';
  String get initials => username.isEmpty ? '?' : username.substring(0, username.length >= 2 ? 2 : 1).toUpperCase();

  factory AppUser.fromJson(Json j) => AppUser(
        id: _int(j['id']),
        username: _str(j['username']),
        role: _str(j['role']),
        createdAt: _date(j['createdAt']),
      );
}

/// Un niveau d'une catégorie = un quiz.
class LevelInfo {
  final int level;
  final int questionCount; // questions jouées par partie
  final int totalQuestions; // questions disponibles
  final int timeLimit; // secondes par question
  final int pointsPerQuestion;
  final int best;
  final int games;
  const LevelInfo({
    required this.level,
    required this.questionCount,
    required this.totalQuestions,
    required this.timeLimit,
    required this.pointsPerQuestion,
    required this.best,
    required this.games,
  });

  bool get playable => questionCount > 0;

  factory LevelInfo.fromJson(Json j) => LevelInfo(
        level: _int(j['level']),
        questionCount: _int(j['questionCount']),
        totalQuestions: _int(j['totalQuestions']),
        timeLimit: _int(j['timeLimit']),
        pointsPerQuestion: _int(j['pointsPerQuestion']),
        best: _int(j['best']),
        games: _int(j['games']),
      );
}

class QuizCategory {
  final int id;
  final String name;
  final String icon;
  final int questionCount;
  final int best;
  final int games;
  final int challengeBest;
  final List<LevelInfo> levels;
  const QuizCategory({
    required this.id,
    required this.name,
    required this.icon,
    this.questionCount = 0,
    this.best = 0,
    this.games = 0,
    this.challengeBest = 0,
    this.levels = const [],
  });

  int get playableLevels => levels.where((l) => l.playable).length;

  factory QuizCategory.fromJson(Json j) => QuizCategory(
        id: _int(j['id']),
        name: _str(j['name']),
        icon: _str(j['icon']).isEmpty ? '📚' : _str(j['icon']),
        questionCount: _int(j['questionCount']),
        best: _int(j['best']),
        games: _int(j['games']),
        challengeBest: _int(j['challengeBest']),
        levels: _list(j['levels']).map(LevelInfo.fromJson).toList(),
      );
}

class TopPlayer {
  final int rank;
  final int userId;
  final String username;
  final int best;
  const TopPlayer(this.rank, this.userId, this.username, this.best);
  factory TopPlayer.fromJson(Json j) => TopPlayer(_int(j['rank']), _int(j['userId']), _str(j['username']), _int(j['best']));
}

/// Détails d'un quiz : un niveau, ou le défi complet (level == null).
class QuizDetails {
  final QuizCategory category;
  final String mode;
  final int? level;
  final List<LevelInfo> levels;
  final int passPercent;
  final int hints;
  final bool playable;
  final int myGames;
  final int myBest;
  final int? myAccuracy;
  final List<TopPlayer> top;
  const QuizDetails({
    required this.category,
    required this.mode,
    required this.level,
    required this.levels,
    required this.passPercent,
    required this.hints,
    required this.playable,
    required this.myGames,
    required this.myBest,
    required this.myAccuracy,
    required this.top,
  });

  factory QuizDetails.fromJson(Json j) {
    final me = Json.from(j['me'] as Map);
    return QuizDetails(
      category: QuizCategory.fromJson(Json.from(j['category'] as Map)),
      mode: _str(j['mode']),
      level: _intOrNull(j['level']),
      levels: _list(j['levels']).map(LevelInfo.fromJson).toList(),
      passPercent: _int(j['passPercent']),
      hints: _int(j['hints']),
      playable: j['playable'] == true,
      myGames: _int(me['games']),
      myBest: _int(me['best']),
      myAccuracy: _intOrNull(me['accuracy']),
      top: _list(j['top']).map(TopPlayer.fromJson).toList(),
    );
  }
}

class GameQuestion {
  final int id;
  final int level;
  final String text;
  final List<String> options;
  const GameQuestion({required this.id, required this.level, required this.text, required this.options});
  factory GameQuestion.fromJson(Json j) => GameQuestion(
        id: _int(j['id']),
        level: _int(j['level']),
        text: _str(j['text']),
        options: (j['options'] as List).map((e) => '$e').toList(),
      );
}

/// État public d'une partie, tel que renvoyé par le serveur (sans la bonne réponse).
class GameState {
  final String id;
  final QuizCategory category;
  final String mode; // level | challenge
  final int level;
  final int maxLevel;
  final String status; // question | feedback | level_end | finished
  final int score;
  final int hints;
  final int questionNumber;
  final int questionsInLevel;
  final int levelCorrect;
  final int passThreshold;
  final int timeLimit;
  final int? remainingMs;
  final List<int> hidden;
  final GameQuestion? question;

  const GameState({
    required this.id,
    required this.category,
    required this.mode,
    required this.level,
    required this.maxLevel,
    required this.status,
    required this.score,
    required this.hints,
    required this.questionNumber,
    required this.questionsInLevel,
    required this.levelCorrect,
    required this.passThreshold,
    required this.timeLimit,
    required this.remainingMs,
    required this.hidden,
    required this.question,
  });

  bool get isChallenge => mode == 'challenge';

  GameState withFifty(List<int> newHidden, int newHints) => GameState(
        id: id,
        category: category,
        mode: mode,
        level: level,
        maxLevel: maxLevel,
        status: status,
        score: score,
        hints: newHints,
        questionNumber: questionNumber,
        questionsInLevel: questionsInLevel,
        levelCorrect: levelCorrect,
        passThreshold: passThreshold,
        timeLimit: timeLimit,
        remainingMs: remainingMs,
        hidden: newHidden,
        question: question,
      );

  factory GameState.fromJson(Json j) => GameState(
        id: _str(j['id']),
        category: QuizCategory.fromJson(Json.from(j['category'] as Map)),
        mode: _str(j['mode']),
        level: _int(j['level']),
        maxLevel: _int(j['maxLevel']),
        status: _str(j['status']),
        score: _int(j['score']),
        hints: _int(j['hints']),
        questionNumber: _int(j['questionNumber']),
        questionsInLevel: _int(j['questionsInLevel']),
        levelCorrect: _int(j['levelCorrect']),
        passThreshold: _int(j['passThreshold']),
        timeLimit: _int(j['timeLimit']),
        remainingMs: _intOrNull(j['remainingMs']),
        hidden: ((j['hidden'] as List?) ?? const []).map((e) => _int(e)).toList(),
        question: j['question'] == null ? null : GameQuestion.fromJson(Json.from(j['question'] as Map)),
      );
}

class LevelResult {
  final int level;
  final int correct;
  final int total;
  final int threshold;
  final bool passed;
  final int? nextLevel;
  final bool bonusHint;
  const LevelResult({
    required this.level,
    required this.correct,
    required this.total,
    required this.threshold,
    required this.passed,
    required this.nextLevel,
    required this.bonusHint,
  });
  factory LevelResult.fromJson(Json j) => LevelResult(
        level: _int(j['level']),
        correct: _int(j['correct']),
        total: _int(j['total']),
        threshold: _int(j['threshold']),
        passed: j['passed'] == true,
        nextLevel: _intOrNull(j['nextLevel']),
        bonusHint: j['bonusHint'] == true,
      );
}

/// Résumé d'une partie terminée (et enregistrée) par le serveur.
class GameResult {
  final int scoreId;
  final bool won;
  final String mode;
  final int levelReached;
  final int points;
  final int correct;
  final int total;
  final int accuracy;
  final int durationSec;
  final int previousBest;
  final bool isNewBest;
  final List<LevelResult> levels;
  const GameResult({
    required this.scoreId,
    required this.won,
    required this.mode,
    required this.levelReached,
    required this.points,
    required this.correct,
    required this.total,
    required this.accuracy,
    required this.durationSec,
    required this.previousBest,
    required this.isNewBest,
    required this.levels,
  });
  factory GameResult.fromJson(Json j) => GameResult(
        scoreId: _int(j['scoreId']),
        won: j['won'] == true,
        mode: _str(j['mode']),
        levelReached: _int(j['levelReached']),
        points: _int(j['points']),
        correct: _int(j['correct']),
        total: _int(j['total']),
        accuracy: _int(j['accuracy']),
        durationSec: _int(j['durationSec']),
        previousBest: _int(j['previousBest']),
        isNewBest: j['isNewBest'] == true,
        levels: _list(j['levels']).map(LevelResult.fromJson).toList(),
      );
}

/// Réponse du serveur à POST /games/:id/answer.
class AnswerResult {
  final bool correct;
  final bool timedOut;
  final int? chosenIndex;
  final int correctIndex;
  final String explanation;
  final int points;
  final int score;
  final LevelResult? levelResult;
  final bool finished;
  final GameResult? result;
  final GameState game;
  const AnswerResult({
    required this.correct,
    required this.timedOut,
    required this.chosenIndex,
    required this.correctIndex,
    required this.explanation,
    required this.points,
    required this.score,
    required this.levelResult,
    required this.finished,
    required this.result,
    required this.game,
  });
  factory AnswerResult.fromJson(Json j) => AnswerResult(
        correct: j['correct'] == true,
        timedOut: j['timedOut'] == true,
        chosenIndex: _intOrNull(j['chosenIndex']),
        correctIndex: _int(j['correctIndex']),
        explanation: _str(j['explanation']),
        points: _int(j['points']),
        score: _int(j['score']),
        levelResult: j['levelResult'] == null ? null : LevelResult.fromJson(Json.from(j['levelResult'] as Map)),
        finished: j['finished'] == true,
        result: j['result'] == null ? null : GameResult.fromJson(Json.from(j['result'] as Map)),
        game: GameState.fromJson(Json.from(j['game'] as Map)),
      );
}

/// Une partie de l'historique.
class HistoryItem {
  final int id;
  final QuizCategory category;
  final String mode;
  final int levelReached;
  final int points;
  final int? correct;
  final int? total;
  final int? accuracy;
  final int? durationSec;
  final bool hasCorrection;
  final DateTime? playedAt;
  const HistoryItem({
    required this.id,
    required this.category,
    required this.mode,
    required this.levelReached,
    required this.points,
    required this.correct,
    required this.total,
    required this.accuracy,
    required this.durationSec,
    required this.hasCorrection,
    required this.playedAt,
  });

  String get modeLabel => mode == 'challenge' ? 'Défi complet' : 'Niveau $levelReached';

  factory HistoryItem.fromJson(Json j) => HistoryItem(
        id: _int(j['id']),
        category: QuizCategory.fromJson(Json.from(j['category'] as Map)),
        mode: _str(j['mode']),
        levelReached: _int(j['levelReached']),
        points: _int(j['points']),
        correct: _intOrNull(j['correct']),
        total: _intOrNull(j['total']),
        accuracy: _intOrNull(j['accuracy']),
        durationSec: _intOrNull(j['durationSec']),
        hasCorrection: j['hasCorrection'] == true,
        playedAt: _date(j['playedAt']),
      );
}

class HistoryChunk {
  final List<HistoryItem> items;
  final int total;
  const HistoryChunk(this.items, this.total);
  factory HistoryChunk.fromJson(Json j) =>
      HistoryChunk(_list(j['items']).map(HistoryItem.fromJson).toList(), _int(j['total']));
}

class ReviewAnswer {
  final int position;
  final int level;
  final String text;
  final List<String> options;
  final int? chosenIndex;
  final int correctIndex;
  final bool isCorrect;
  final bool timedOut;
  final int timeMs;
  final String explanation;
  const ReviewAnswer({
    required this.position,
    required this.level,
    required this.text,
    required this.options,
    required this.chosenIndex,
    required this.correctIndex,
    required this.isCorrect,
    required this.timedOut,
    required this.timeMs,
    required this.explanation,
  });
  factory ReviewAnswer.fromJson(Json j) => ReviewAnswer(
        position: _int(j['position']),
        level: _int(j['level']),
        text: _str(j['text']),
        options: (j['options'] as List).map((e) => '$e').toList(),
        chosenIndex: _intOrNull(j['chosenIndex']),
        correctIndex: _int(j['correctIndex']),
        isCorrect: j['isCorrect'] == true,
        timedOut: j['timedOut'] == true,
        timeMs: _int(j['timeMs']),
        explanation: _str(j['explanation']),
      );
}

class GameReview {
  final HistoryItem game;
  final List<ReviewAnswer> answers;
  const GameReview(this.game, this.answers);
  factory GameReview.fromJson(Json j) =>
      GameReview(HistoryItem.fromJson(j), _list(j['answers']).map(ReviewAnswer.fromJson).toList());
}

class CategoryStat {
  final int id;
  final String name;
  final String icon;
  final int games;
  final int best;
  final int? accuracy;
  const CategoryStat(this.id, this.name, this.icon, this.games, this.best, this.accuracy);
  factory CategoryStat.fromJson(Json j) => CategoryStat(
        _int(j['id']), _str(j['name']), _str(j['icon']), _int(j['games']), _int(j['best']), _intOrNull(j['accuracy']));
}

class RecentGame {
  final int id;
  final int points;
  final int? accuracy;
  final String category;
  final DateTime? playedAt;
  const RecentGame(this.id, this.points, this.accuracy, this.category, this.playedAt);
  factory RecentGame.fromJson(Json j) =>
      RecentGame(_int(j['id']), _int(j['points']), _intOrNull(j['accuracy']), _str(j['category']), _date(j['playedAt']));
}

class ProfileStats {
  final int games;
  final int totalPoints;
  final int bestScore;
  final int correctAnswers;
  final int answeredQuestions;
  final int? accuracy;
  final int playTimeSec;
  final int? globalRank;
  final int globalPoints;
  final int totalPlayers;
  final List<CategoryStat> categories;
  final List<RecentGame> recent;
  const ProfileStats({
    required this.games,
    required this.totalPoints,
    required this.bestScore,
    required this.correctAnswers,
    required this.answeredQuestions,
    required this.accuracy,
    required this.playTimeSec,
    required this.globalRank,
    required this.globalPoints,
    required this.totalPlayers,
    required this.categories,
    required this.recent,
  });
  factory ProfileStats.fromJson(Json j) => ProfileStats(
        games: _int(j['games']),
        totalPoints: _int(j['totalPoints']),
        bestScore: _int(j['bestScore']),
        correctAnswers: _int(j['correctAnswers']),
        answeredQuestions: _int(j['answeredQuestions']),
        accuracy: _intOrNull(j['accuracy']),
        playTimeSec: _int(j['playTimeSec']),
        globalRank: _intOrNull(j['globalRank']),
        globalPoints: _int(j['globalPoints']),
        totalPlayers: _int(j['totalPlayers']),
        categories: _list(j['categories']).map(CategoryStat.fromJson).toList(),
        recent: _list(j['recent']).map(RecentGame.fromJson).toList(),
      );
}

class LeaderEntry {
  final int rank;
  final int userId;
  final String username;
  final int points;
  final int games;
  final int? accuracy;
  const LeaderEntry(this.rank, this.userId, this.username, this.points, this.games, this.accuracy);
  factory LeaderEntry.fromJson(Json j) => LeaderEntry(_int(j['rank']), _int(j['userId']), _str(j['username']),
      _int(j['points']), _int(j['games']), _intOrNull(j['accuracy']));
}

class Leaderboard {
  final String period;
  final int totalPlayers;
  final List<LeaderEntry> entries;
  final LeaderEntry? me;
  const Leaderboard(this.period, this.totalPlayers, this.entries, this.me);
  factory Leaderboard.fromJson(Json j) => Leaderboard(
        _str(j['period']),
        _int(j['totalPlayers']),
        _list(j['entries']).map(LeaderEntry.fromJson).toList(),
        j['me'] == null ? null : LeaderEntry.fromJson(Json.from(j['me'] as Map)),
      );
}

/// Question complète (administration uniquement).
class Question {
  final int id;
  final int categoryId;
  final int level;
  final String text;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  const Question({
    required this.id,
    required this.categoryId,
    required this.level,
    required this.text,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });

  factory Question.fromJson(Json j) => Question(
        id: _int(j['id']),
        categoryId: _int(j['categoryId']),
        level: _int(j['level']),
        text: _str(j['text']),
        options: [_str(j['option1']), _str(j['option2']), _str(j['option3']), _str(j['option4'])],
        correctIndex: _int(j['correctIndex']),
        explanation: _str(j['explanation']),
      );

  Json toJson() => {
        'categoryId': categoryId,
        'level': level,
        'text': text,
        'option1': options[0],
        'option2': options[1],
        'option3': options[2],
        'option4': options[3],
        'correctIndex': correctIndex,
        'explanation': explanation,
      };
}
