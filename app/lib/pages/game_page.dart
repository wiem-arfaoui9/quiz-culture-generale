import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../api.dart';
import '../format.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'result_page.dart';

/// Écran de jeu. Le serveur fournit les questions (sans la bonne réponse), chronomètre,
/// corrige et calcule le score ; l'application affiche et envoie les choix.
class GamePage extends StatefulWidget {
  final QuizCategory category;
  final int? level; // null = défi complet
  const GamePage({super.key, required this.category, this.level});
  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  late final Api _api;
  GameState? _game; // dernier état connu (score, niveau, aides…)
  GameQuestion? _question; // question affichée (reste visible pendant la correction)
  List<int> _hidden = []; // réponses retirées par le 50/50
  AnswerResult? _feedback; // correction de la question en cours
  int? _picked;
  List<bool?> _marks = []; // résultat de chaque question du niveau
  bool _busy = false;
  bool _showLevelEnd = false;
  String? _fatal; // erreur bloquante (partie impossible à lancer ou expirée)
  String? _sendError; // échec d'envoi d'une réponse

  Timer? _ticker;
  DateTime? _deadline;
  int _remainingMs = 0;

  @override
  void initState() {
    super.initState();
    _api = context.read<Session>().api;
    _start();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  bool get _inProgress => _game != null && _fatal == null && !(_feedback?.finished ?? false);

  // ------------------------------------------------------------------ déroulement

  Future<void> _start() async {
    if (_fatal != null || _game != null) {
      setState(() {
        _fatal = null;
        _game = null;
      });
    }
    try {
      final g = await _api.startGame(widget.category.id, level: widget.level);
      if (mounted) _apply(g, newLevel: true);
    } catch (e) {
      if (mounted) setState(() => _fatal = errorText(e));
    }
  }

  /// Affiche un nouvel état reçu du serveur et relance le chronomètre si une question est posée.
  void _apply(GameState g, {bool newLevel = false}) {
    _ticker?.cancel();
    setState(() {
      _game = g;
      _feedback = null;
      _picked = null;
      _busy = false;
      _sendError = null;
      _showLevelEnd = false;
      if (newLevel || _marks.length != g.questionsInLevel) _marks = List<bool?>.filled(g.questionsInLevel, null);
      if (g.question != null) {
        _question = g.question;
        _hidden = List<int>.from(g.hidden);
        _remainingMs = g.remainingMs ?? g.timeLimit * 1000;
        _deadline = DateTime.now().add(Duration(milliseconds: _remainingMs));
      }
    });
    if (g.status == 'question') _startTicker();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  void _tick() {
    final deadline = _deadline;
    if (deadline == null || !mounted) return;
    final ms = deadline.difference(DateTime.now()).inMilliseconds;
    if (ms > 0) {
      setState(() => _remainingMs = ms);
      return;
    }
    _ticker?.cancel();
    setState(() => _remainingMs = 0);
    if (_feedback == null && !_busy && _sendError == null) _submit(null); // temps écoulé
  }

  Future<void> _submit(int? choice) async {
    final g = _game;
    final q = _question;
    if (g == null || q == null || g.status != 'question' || _feedback != null || _busy) return;
    if (choice != null && _hidden.contains(choice)) return;

    _ticker?.cancel();
    setState(() {
      _busy = true;
      _picked = choice;
      _sendError = null;
    });
    try {
      final r = await _api.answer(g.id, q.id, choice);
      if (!mounted) return;
      final index = g.questionNumber - 1;
      setState(() {
        _feedback = r;
        _game = r.game;
        _busy = false;
        if (index >= 0 && index < _marks.length) _marks[index] = r.correct;
      });
      if (r.finished) context.read<Session>().dataChanged();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _picked = null;
      });
      if (e.status == 404 || e.status == 409) {
        await _resync(e.message);
        return;
      }
      setState(() => _sendError = e.message);
      if (_deadline != null && _deadline!.isAfter(DateTime.now())) _startTicker();
    }
  }

  /// Réponse perdue ou état désynchronisé : on repart de l'état du serveur.
  Future<void> _resync(String message) async {
    final g = _game;
    if (g == null) return;
    try {
      var state = await _api.gameState(g.id);
      if (state.status == 'feedback' || state.status == 'level_end') state = await _api.nextQuestion(g.id);
      if (mounted) _apply(state, newLevel: state.questionNumber == 1);
    } catch (_) {
      if (mounted) setState(() => _fatal = message);
    }
  }

  /// Bouton sous la correction.
  void _continue() {
    final r = _feedback;
    if (r == null || _busy) return;
    if (r.finished && r.result != null) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => ResultPage(result: r.result!, category: widget.category, level: widget.level),
      ));
      return;
    }
    if (r.levelResult?.nextLevel != null && !_showLevelEnd) {
      setState(() => _showLevelEnd = true);
      return;
    }
    _next();
  }

  Future<void> _next() async {
    final g = _game;
    if (g == null || _busy) return;
    final newLevel = _showLevelEnd;
    setState(() => _busy = true);
    try {
      final n = await _api.nextQuestion(g.id);
      if (mounted) _apply(n, newLevel: newLevel);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (e.status == 404) {
        setState(() => _fatal = e.message);
      } else {
        snack(context, e.message);
      }
    }
  }

  Future<void> _fifty() async {
    final g = _game;
    if (g == null || _busy || _feedback != null || g.hints <= 0 || _hidden.isNotEmpty) return;
    setState(() => _busy = true);
    try {
      final (hidden, hints) = await _api.fifty(g.id);
      if (!mounted) return;
      setState(() {
        _hidden = hidden;
        _game = g.withFifty(hidden, hints);
        _busy = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      snack(context, e.message);
    }
  }

  Future<void> _quit() async {
    if (!_inProgress) {
      Navigator.of(context).pop();
      return;
    }
    final ok = await confirm(
      context,
      title: 'Abandonner la partie ?',
      message: 'Ton score ne sera pas enregistré.',
      action: 'Abandonner',
      destructive: true,
    );
    if (!ok || !mounted) return;
    _ticker?.cancel();
    final id = _game?.id;
    if (id != null) {
      try {
        await _api.abandonGame(id);
      } catch (_) {
        // la partie expirera d'elle-même côté serveur
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  // ------------------------------------------------------------------ affichage

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget body;
    if (_fatal != null) {
      body = _FatalView(message: _fatal!, onRetry: _game == null ? _start : null, onBack: () => Navigator.of(context).pop());
    } else if (_game == null || _question == null) {
      body = const Center(child: CircularProgressIndicator(color: Palette.mimosa));
    } else if (_showLevelEnd && _feedback?.levelResult != null) {
      body = _LevelEndView(result: _feedback!.levelResult!, score: _game!.score, hints: _game!.hints, busy: _busy, onNext: _next);
    } else {
      body = _playView(context);
    }

    return PopScope(
      canPop: !_inProgress,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _quit();
      },
      child: Scaffold(
        backgroundColor: c.stage,
        body: SafeArea(child: body),
      ),
    );
  }

  Widget _playView(BuildContext context) {
    final g = _game!;
    final q = _question!;
    final keys = <ShortcutActivator, VoidCallback>{
      for (var i = 0; i < 4; i++) ...{
        SingleActivator([LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2, LogicalKeyboardKey.digit3, LogicalKeyboardKey.digit4][i]): () => _submit(i),
        SingleActivator([LogicalKeyboardKey.keyA, LogicalKeyboardKey.keyB, LogicalKeyboardKey.keyC, LogicalKeyboardKey.keyD][i]): () => _submit(i),
      },
      const SingleActivator(LogicalKeyboardKey.enter): _continue,
    };

    return CallbackShortcuts(
      bindings: keys,
      child: Focus(
        autofocus: true,
        child: Constrained(
          maxWidth: 720,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
            child: Column(children: [
              _topBar(g),
              const SizedBox(height: 12),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: _progress(g)),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
                  child: Column(children: [
                    _TimerRing(remainingMs: _remainingMs, totalMs: g.timeLimit * 1000, frozen: _feedback != null),
                    const SizedBox(height: 24),
                    Text(
                      q.text,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 24, height: 1.3, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 28),
                    for (var i = 0; i < q.options.length; i++) _option(i, q.options[i]),
                  ]),
                ),
              ),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: _bottom(g)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _topBar(GameState g) => Row(children: [
        IconButton(
          tooltip: 'Quitter la partie',
          onPressed: _quit,
          icon: const Icon(Icons.close_rounded, color: Colors.white),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.category.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
            Text(
              g.isChallenge ? 'Défi complet, niveau ${g.level} sur ${g.maxLevel}' : 'Niveau ${g.level}, ${levelName(g.level).toLowerCase()}',
              style: TextStyle(color: Colors.white.withAlpha(180), fontSize: 13),
            ),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: Palette.mimosa, borderRadius: BorderRadius.circular(12)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.star_rounded, size: 18, color: Palette.ink),
            const SizedBox(width: 4),
            Text('${g.score}', style: const TextStyle(color: Palette.ink, fontWeight: FontWeight.w800, fontSize: 16, fontFeatures: tabular)),
          ]),
        ),
        const SizedBox(width: 4),
      ]);

  Widget _progress(GameState g) {
    final current = g.questionNumber - 1;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        for (var i = 0; i < _marks.length; i++)
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                color: switch (_marks[i]) {
                  true => Palette.right,
                  false => Palette.wrong,
                  null => i == current ? Colors.white : Colors.white.withAlpha(45),
                },
              ),
            ),
          ),
      ]),
      const SizedBox(height: 8),
      Text('Question ${g.questionNumber} sur ${g.questionsInLevel}',
          style: TextStyle(color: Colors.white.withAlpha(190), fontSize: 13, fontFeatures: tabular)),
    ]);
  }

  Widget _option(int i, String text) {
    final fb = _feedback;
    final hidden = _hidden.contains(i);
    var bg = Colors.white;
    var fg = Palette.ink;
    var badgeBg = const Color(0xFFE9E9FB);
    var badgeFg = Palette.indigo;
    IconData? icon;

    if (fb != null) {
      if (i == fb.correctIndex) {
        bg = Palette.right;
        fg = Colors.white;
        badgeBg = Colors.white.withAlpha(50);
        badgeFg = Colors.white;
        icon = Icons.check_rounded;
      } else if (i == fb.chosenIndex) {
        bg = Palette.wrong;
        fg = Colors.white;
        badgeBg = Colors.white.withAlpha(50);
        badgeFg = Colors.white;
        icon = Icons.close_rounded;
      } else {
        bg = Colors.white.withAlpha(30);
        fg = Colors.white.withAlpha(160);
        badgeBg = Colors.white.withAlpha(25);
        badgeFg = Colors.white.withAlpha(160);
      }
    } else if (_busy && _picked == i) {
      bg = Palette.mimosa;
    }

    final enabled = fb == null && !_busy && !hidden;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: hidden && fb == null ? 0.3 : 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: enabled ? () => _submit(i) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                child: Row(children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(10)),
                    child: Text('ABCD'[i], style: TextStyle(color: badgeFg, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      text,
                      style: TextStyle(
                        color: fg,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        decoration: hidden && fb == null ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ),
                  if (icon != null) Icon(icon, color: Colors.white),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottom(GameState g) {
    final fb = _feedback;
    if (fb == null) {
      final canFifty = g.hints > 0 && _hidden.isEmpty && !_busy;
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_sendError != null) ...[
          Text(_sendError!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
          const SizedBox(height: 8),
          if (_remainingMs <= 0)
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Palette.mimosa, foregroundColor: Palette.ink),
              onPressed: () {
                setState(() => _sendError = null);
                _submit(null);
              },
              child: const Text('Renvoyer'),
            ),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white.withAlpha(90),
            side: BorderSide(color: Colors.white.withAlpha(canFifty ? 120 : 40), width: 1.5),
          ),
          onPressed: canFifty ? _fifty : null,
          icon: const Icon(Icons.call_split_rounded),
          label: Text(g.hints > 0 ? '50/50, ${plural(g.hints, 'aide restante', 'aides restantes')}' : 'Plus d’aide 50/50'),
        ),
      ]);
    }

    final title = fb.timedOut ? 'Temps écoulé' : (fb.correct ? 'Bonne réponse' : 'Mauvaise réponse');
    final color = fb.correct ? Palette.right : Palette.wrong;
    final String action;
    if (fb.finished) {
      action = 'Voir mon résultat';
    } else if (fb.levelResult?.nextLevel != null) {
      action = 'Continuer';
    } else {
      action = 'Question suivante';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(fb.correct ? Icons.check_circle_rounded : (fb.timedOut ? Icons.timer_off_rounded : Icons.cancel_rounded), color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 17))),
          if (fb.points > 0)
            Text('+${fb.points} pts', style: const TextStyle(color: Palette.ink, fontWeight: FontWeight.w800, fontFeatures: tabular)),
        ]),
        if (fb.explanation.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(fb.explanation, style: const TextStyle(color: Palette.ink, height: 1.4)),
        ],
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Palette.indigo, foregroundColor: Colors.white),
          onPressed: _busy ? null : _continue,
          child: Text(action),
        ),
      ]),
    );
  }
}

/// Chronomètre circulaire : mimosa, puis orange, puis rouge.
class _TimerRing extends StatelessWidget {
  final int remainingMs;
  final int totalMs;
  final bool frozen;
  const _TimerRing({required this.remainingMs, required this.totalMs, required this.frozen});

  @override
  Widget build(BuildContext context) {
    final fraction = totalMs <= 0 ? 0.0 : (remainingMs / totalMs).clamp(0.0, 1.0);
    final color = fraction > 0.5 ? Palette.mimosa : (fraction > 0.25 ? const Color(0xFFFF9F43) : Palette.wrong);
    final seconds = (remainingMs / 1000).ceil();
    return Semantics(
      label: '$seconds secondes restantes',
      child: SizedBox(
        width: 96,
        height: 96,
        child: Stack(fit: StackFit.expand, children: [
          CircularProgressIndicator(
            value: fraction,
            strokeWidth: 7,
            color: frozen ? Colors.white.withAlpha(120) : color,
            backgroundColor: Colors.white.withAlpha(35),
          ),
          Center(
            child: Text(
              '$seconds',
              style: TextStyle(
                color: frozen ? Colors.white.withAlpha(160) : Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.w800,
                fontFeatures: tabular,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _LevelEndView extends StatelessWidget {
  final LevelResult result;
  final int score;
  final int hints;
  final bool busy;
  final VoidCallback onNext;
  const _LevelEndView({required this.result, required this.score, required this.hints, required this.busy, required this.onNext});

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Icon(Icons.flag_rounded, color: Palette.mimosa, size: 56),
              const SizedBox(height: 16),
              Text('Niveau ${result.level} réussi',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.8)),
              const SizedBox(height: 10),
              Text(
                '${result.correct} bonnes réponses sur ${result.total}. Ton score : $score points.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withAlpha(210), fontSize: 16, height: 1.4),
              ),
              if (result.bonusHint) ...[
                const SizedBox(height: 6),
                Text('Tu gagnes une aide 50/50 (tu en as $hints).',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withAlpha(210), fontSize: 16)),
              ],
              const SizedBox(height: 28),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Palette.mimosa, foregroundColor: Palette.ink),
                onPressed: busy ? null : onNext,
                child: Text('Commencer le niveau ${result.nextLevel}'),
              ),
            ]),
          ),
        ),
      );
}

class _FatalView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  final VoidCallback onBack;
  const _FatalView({required this.message, required this.onRetry, required this.onBack});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 17, height: 1.4)),
              const SizedBox(height: 20),
              if (onRetry != null) ...[
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Palette.mimosa, foregroundColor: Palette.ink),
                  onPressed: onRetry,
                  child: const Text('Réessayer'),
                ),
                const SizedBox(height: 8),
              ],
              TextButton(onPressed: onBack, child: const Text('Retour', style: TextStyle(color: Colors.white))),
            ]),
          ),
        ),
      );
}
