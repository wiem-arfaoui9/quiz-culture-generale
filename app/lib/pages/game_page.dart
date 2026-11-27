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
  String? _aiHint;
  bool _hintLoading = false;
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
      _aiHint = null;
      _hintLoading = false;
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
    if (choice != null) HapticFeedback.selectionClick();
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
      r.correct ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact();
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

  Future<void> _getAiHint() async {
  final g = _game;
  final q = _question;

  if (g == null ||
      q == null ||
      _busy ||
      _hintLoading ||
      _feedback != null ||
      _aiHint != null) {
    return;
  }

  setState(() {
    _hintLoading = true;
  });

  try {
    final hint = await _api.aiHint(g.id, q.id);

    if (!mounted) return;

    // Make sure the player is still on the same question
    if (_game?.id == g.id &&
        _question?.id == q.id &&
        _feedback == null) {
      setState(() {
        _aiHint = hint;
      });
    }
  } catch (e) {
    if (mounted &&
        _game?.id == g.id &&
        _question?.id == q.id &&
        _feedback == null) {
      snack(context, errorText(e));
    }
  } finally {
    if (mounted && _question?.id == q.id) {
      setState(() {
        _hintLoading = false;
      });
    }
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
    Widget body;
    if (_fatal != null) {
      body = _FatalView(message: _fatal!, onRetry: _game == null ? _start : null, onBack: () => Navigator.of(context).pop());
    } else if (_game == null || _question == null) {
      body = const Center(child: CircularProgressIndicator(color: Palette.gold));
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
        backgroundColor: Palette.night,
        body: AppBackground(child: SafeArea(child: body)),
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
        child: LayoutBuilder(builder: (context, box) {
          final compact = box.maxHeight < 680;
          final twoColumns = box.maxWidth >= 700;
          return Constrained(
            maxWidth: twoColumns ? 880 : 640,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Column(children: [
                _topBar(g),
                const SizedBox(height: 14),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: _progress(g)),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(6, compact ? 12 : 20, 6, 12),
                    child: Column(children: [
                      _TimerRing(
                        remainingMs: _remainingMs,
                        totalMs: g.timeLimit * 1000,
                        frozen: _feedback != null,
                        size: compact ? 78 : 100,
                      ),
                      SizedBox(height: compact ? 14 : 22),
                      _QuestionCard(text: q.text, level: q.level, compact: compact),

                      if (_aiHint != null && _aiHint!.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Palette.card,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: Palette.gold.withAlpha(150)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(
                                    Icons.auto_awesome_rounded,
                                    color: Palette.gold,
                                    size: 20,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Indice de l’IA',
                                    style: TextStyle(
                                      color: Palette.gold,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _aiHint!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      SizedBox(height: compact ? 14 : 20),
                      _options(q, twoColumns),
                    ]),
                  ),
                ),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: _bottom(g)),
              ]),
            ),
          );
        }),
      ),
    );
  }

  Widget _topBar(GameState g) => Row(children: [
        Material(
          color: Palette.card,
          shape: const CircleBorder(side: BorderSide(color: Palette.line)),
          child: IconButton(
            tooltip: 'Quitter la partie',
            onPressed: _quit,
            icon: const Icon(Icons.close_rounded, color: Colors.white),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.category.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
            Text(
              g.isChallenge ? 'Défi complet, niveau ${g.level} sur ${g.maxLevel}' : 'Niveau ${g.level}, ${levelName(g.level).toLowerCase()}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Palette.muted, fontSize: 13),
            ),
          ]),
        ),
        const SizedBox(width: 8),
        Semantics(
          label: 'Score : ${g.score} points',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(gradient: Palette.goldGradient, borderRadius: BorderRadius.circular(16)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.star_rounded, size: 18, color: Palette.night),
              const SizedBox(width: 4),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                child: Text('${g.score}',
                    key: ValueKey(g.score),
                    style: const TextStyle(color: Palette.night, fontWeight: FontWeight.w900, fontSize: 16, fontFeatures: tabular)),
              ),
            ]),
          ),
        ),
      ]);

  Widget _progress(GameState g) {
    final current = g.questionNumber - 1;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text('Question ${g.questionNumber}',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14, fontFeatures: tabular)),
        Text(' / ${g.questionsInLevel}', style: const TextStyle(color: Palette.muted, fontSize: 14, fontFeatures: tabular)),
        const Spacer(),
        const Icon(Icons.call_split_rounded, size: 16, color: Palette.gold),
        const SizedBox(width: 4),
        Text('${g.hints}', style: const TextStyle(color: Palette.muted, fontSize: 13, fontFeatures: tabular)),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        for (var i = 0; i < _marks.length; i++)
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                gradient: _marks[i] == null && i == current ? Palette.brandGradient : null,
                color: switch (_marks[i]) {
                  true => Palette.right,
                  false => Palette.wrong,
                  null => i == current ? null : Colors.white.withAlpha(30),
                },
              ),
            ),
          ),
      ]),
    ]);
  }

  Widget _options(GameQuestion q, bool twoColumns) {
    final tiles = [for (var i = 0; i < q.options.length; i++) _option(i, q.options[i])];
    if (!twoColumns) {
      return Column(children: [for (final t in tiles) Padding(padding: const EdgeInsets.only(bottom: 12), child: t)]);
    }
    return Column(children: [
      for (var r = 0; r < tiles.length; r += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: tiles[r]),
              const SizedBox(width: 12),
              Expanded(child: r + 1 < tiles.length ? tiles[r + 1] : const SizedBox.shrink()),
            ]),
          ),
        ),
    ]);
  }

  Widget _option(int i, String text) {
    final fb = _feedback;
    final hidden = _hidden.contains(i) && fb == null;
    final isCorrect = fb != null && i == fb.correctIndex;
    final isWrongPick = fb != null && i == fb.chosenIndex && !isCorrect;
    final pending = fb == null && _busy && _picked == i;

    Color? bg = Palette.card;
    Gradient? gradient;
    Color border = Palette.line;
    Color fg = Colors.white;
    Gradient? badgeGradient = Palette.brandGradient;
    Color? badgeColor;
    IconData? icon;

    if (isCorrect) {
      bg = const Color(0xFF0F3D2A);
      border = Palette.right;
      badgeGradient = null;
      badgeColor = Palette.right;
      icon = Icons.check_circle_rounded;
    } else if (isWrongPick) {
      bg = const Color(0xFF45172A);
      border = Palette.wrong;
      badgeGradient = null;
      badgeColor = Palette.wrong;
      icon = Icons.cancel_rounded;
    } else if (fb != null) {
      fg = Colors.white.withAlpha(110);
      border = Palette.line.withAlpha(90);
      bg = Palette.card.withAlpha(150);
      badgeGradient = null;
      badgeColor = Palette.cardHigh;
    } else if (pending) {
      bg = null;
      gradient = Palette.brandGradient;
      border = Colors.white.withAlpha(60);
      badgeGradient = null;
      badgeColor = Colors.white.withAlpha(45);
    }

    final enabled = fb == null && !_busy && !hidden;
    final tile = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      constraints: const BoxConstraints(minHeight: 64),
      decoration: BoxDecoration(
        color: gradient == null ? bg : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: isCorrect || isWrongPick ? 2 : 1.2),
        boxShadow: isCorrect
            ? const [BoxShadow(color: Color(0x5522C55E), blurRadius: 18)]
            : (isWrongPick ? const [BoxShadow(color: Color(0x55F43F5E), blurRadius: 18)] : null),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: enabled ? () => _submit(i) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: badgeGradient,
                  color: badgeGradient == null ? badgeColor : null,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('ABCD'[i], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    color: fg,
                    fontSize: 17,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    decoration: hidden ? TextDecoration.lineThrough : null,
                    decorationColor: Palette.muted,
                  ),
                ),
              ),
              if (icon != null) ...[
                const SizedBox(width: 8),
                Icon(icon, color: isCorrect ? Palette.right : Palette.wrong, size: 26),
              ],
            ]),
          ),
        ),
      ),
    );

    final animated = (isCorrect || isWrongPick) && !reduceMotion(context)
        ? TweenAnimationBuilder<double>(
            key: ValueKey('fb-$i-${_question?.id}'),
            tween: Tween<double>(begin: 0.94, end: 1.0),
            duration: const Duration(milliseconds: 380),
            curve: Curves.elasticOut,
            builder: (context, v, child) => Transform.scale(scale: v, child: child),
            child: tile,
          )
        : tile;

    return Semantics(
      button: true,
      enabled: enabled,
      label: 'Réponse ${'ABCD'[i]} : $text${isCorrect ? ', bonne réponse' : ''}${isWrongPick ? ', ta réponse, fausse' : ''}',
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: hidden ? 0.28 : 1,
        child: PressScale(enabled: enabled, child: animated),
      ),
    );
  }

  Widget _bottom(GameState g) {
    final fb = _feedback;

    // Tant que la réponse n'est pas envoyée, afficher les trois aides.
    if (fb == null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Aide 50/50
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Palette.gold,
              disabledForegroundColor: Palette.muted.withAlpha(120),
              backgroundColor: Palette.card.withAlpha(200),
              side: BorderSide(
                color: Palette.gold.withAlpha(150),
                width: 1.5,
              ),
              shape: const StadiumBorder(),
            ),
            onPressed: g.hints > 0 && _hidden.isEmpty && !_busy
                ? _fifty
                : null,
            icon: const Icon(Icons.call_split_rounded),
            label: Text(
              '50/50, ${plural(g.hints, 'aide restante', 'aides restantes')}',
            ),
          ),
          const SizedBox(height: 8),

          // Nouvel indice généré par l'IA
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Palette.gold,
              disabledForegroundColor: Palette.muted.withAlpha(120),
              backgroundColor: Palette.card.withAlpha(200),
              side: BorderSide(
                color: Palette.gold.withAlpha(150),
                width: 1.5,
              ),
              shape: const StadiumBorder(),
            ),
            onPressed: !_busy && !_hintLoading && _aiHint == null
                ? _getAiHint
                : null,
            icon: _hintLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Palette.gold,
                    ),
                  )
                : const Icon(Icons.auto_awesome_rounded),
            label: Text(
              _hintLoading
                  ? 'Génération de l’indice...'
                  : _aiHint != null
                      ? 'Indice affiché'
                      : 'Obtenir un indice IA',
            ),
          ),
          const SizedBox(height: 8),
        ],
      );
    }

    // À partir d'ici, fb n'est plus null : on affiche la correction.
    final title = fb.timedOut
        ? 'Temps écoulé'
        : (fb.correct ? 'Bonne réponse !' : 'Mauvaise réponse');
    final color = fb.correct ? Palette.right : Palette.wrong;
    final String action;

    if (fb.finished) {
      action = 'Voir mon résultat';
    } else if (fb.levelResult?.nextLevel != null) {
      action = 'Continuer';
    } else {
      action = 'Question suivante';
    }

    return TweenAnimationBuilder<double>(
      key: ValueKey('panel-${_question?.id}'),
      tween: Tween<double>(
        begin: reduceMotion(context) ? 1.0 : 0.0,
        end: 1.0,
      ),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 24 * (1 - t)),
          child: child,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Palette.card,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: color.withAlpha(140), width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x80000000),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: color.withAlpha(45),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    fb.correct
                        ? Icons.check_rounded
                        : (fb.timedOut
                            ? Icons.timer_off_rounded
                            : Icons.close_rounded),
                    color: color,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                ),
                if (fb.points > 0) PointsPill(fb.points, gold: true),
              ],
            ),
            if (fb.explanation.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                fb.explanation,
                style: const TextStyle(
                  color: Palette.muted,
                  height: 1.45,
                  fontSize: 15,
                ),
              ),
            ],
            const SizedBox(height: 14),
            GradientButton(
              label: action,
              icon: fb.finished
                  ? Icons.emoji_events_rounded
                  : Icons.arrow_forward_rounded,
              busy: _busy,
              onPressed: _busy ? null : _continue,
            ),
          ],
        ),
      ),
    );
  }

}

/// Carte de la question : grande, lisible, centrée.
class _QuestionCard extends StatelessWidget {
  final String text;
  final int level;
  final bool compact;
  const _QuestionCard({required this.text, required this.level, required this.compact});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(20, compact ? 16 : 22, 20, compact ? 18 : 26),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1F1D5C), Color(0xFF15173F)],
          ),
          border: Border.all(color: Palette.line),
        ),
        child: Column(children: [
          LevelBadge(level),
          SizedBox(height: compact ? 10 : 14),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: compact ? 20 : 23, height: 1.32, fontWeight: FontWeight.w800),
          ),
        ]),
      );
}

/// Chronomètre circulaire animé : or, puis orange, puis rouge ; pulse dans les 5 dernières secondes.
class _TimerRing extends StatelessWidget {
  final int remainingMs;
  final int totalMs;
  final bool frozen;
  final double size;
  const _TimerRing({required this.remainingMs, required this.totalMs, required this.frozen, this.size = 100});

  @override
  Widget build(BuildContext context) {
    final fraction = totalMs <= 0 ? 0.0 : (remainingMs / totalMs).clamp(0.0, 1.0);
    final color = fraction > 0.5 ? Palette.gold : (fraction > 0.25 ? const Color(0xFFFF9F43) : Palette.wrong);
    final seconds = (remainingMs / 1000).ceil();
    final urgent = !frozen && seconds <= 5 && seconds > 0;
    final pulse = urgent && !reduceMotion(context) && seconds.isOdd;

    return Semantics(
      label: '$seconds secondes restantes',
      child: AnimatedScale(
        scale: pulse ? 1.08 : 1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        child: Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Palette.card,
            boxShadow: [BoxShadow(color: (frozen ? Palette.violet : color).withAlpha(urgent ? 120 : 70), blurRadius: urgent ? 28 : 20)],
          ),
          child: Stack(fit: StackFit.expand, children: [
            TweenAnimationBuilder<double>(
              tween: Tween<double>(end: fraction),
              duration: const Duration(milliseconds: 120),
              builder: (context, v, _) => CircularProgressIndicator(
                value: v,
                strokeWidth: size * 0.075,
                strokeCap: StrokeCap.round,
                color: frozen ? Palette.muted : color,
                backgroundColor: Colors.white.withAlpha(25),
              ),
            ),
            Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(
                  '$seconds',
                  style: TextStyle(
                    color: frozen ? Palette.muted : Colors.white,
                    fontSize: size * 0.34,
                    height: 1,
                    fontWeight: FontWeight.w900,
                    fontFeatures: tabular,
                  ),
                ),
                if (size >= 90) const Text('sec', style: TextStyle(color: Palette.muted, fontSize: 11)),
              ]),
            ),
          ]),
        ),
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
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: Palette.goldGradient,
                    boxShadow: [BoxShadow(color: Color(0x80F5A524), blurRadius: 30)],
                  ),
                  child: const Icon(Icons.flag_rounded, color: Palette.night, size: 50),
                ),
              ),
              const SizedBox(height: 22),
              Text('Niveau ${result.level} réussi',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.8)),
              const SizedBox(height: 18),
              StatRow([
                Stat('${result.correct}/${result.total}', 'bonnes réponses', icon: Icons.check_circle_rounded, iconColor: Palette.right),
                Stat('$score', 'points', icon: Icons.star_rounded),
                Stat('$hints', hints > 1 ? 'aides 50/50' : 'aide 50/50', icon: Icons.call_split_rounded),
              ]),
              if (result.bonusHint) ...[
                const SizedBox(height: 12),
                const Text('+1 aide 50/50 pour le niveau suivant.',
                    textAlign: TextAlign.center, style: TextStyle(color: Palette.gold, fontWeight: FontWeight.w700)),
              ],
              const SizedBox(height: 26),
              GradientButton(
                label: 'Commencer le niveau ${result.nextLevel}',
                icon: Icons.play_arrow_rounded,
                gold: true,
                busy: busy,
                onPressed: busy ? null : onNext,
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
              const Icon(Icons.error_outline_rounded, color: Palette.gold, size: 48),
              const SizedBox(height: 14),
              Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 17, height: 1.4)),
              const SizedBox(height: 20),
              if (onRetry != null) ...[
                GradientButton(label: 'Réessayer', icon: Icons.refresh_rounded, onPressed: onRetry),
                const SizedBox(height: 8),
              ],
              TextButton(onPressed: onBack, child: const Text('Retour')),
            ]),
          ),
        ),
      );
}
