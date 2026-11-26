import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../format.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'game_page.dart';

/// Règles, résultats personnels et meilleurs joueurs d'un quiz, avant de lancer la partie.
class QuizDetailPage extends StatefulWidget {
  final QuizCategory category;
  final int? level; // null = défi complet
  const QuizDetailPage({super.key, required this.category, this.level});
  @override
  State<QuizDetailPage> createState() => _QuizDetailPageState();
}

class _QuizDetailPageState extends State<QuizDetailPage> {
  QuizDetails? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await context.read<Session>().api.quizDetails(widget.category.id, widget.level);
      if (!mounted) return;
      setState(() {
        _d = d;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _play() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => GamePage(category: widget.category, level: widget.level),
    ));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.level == null ? 'Défi complet' : 'Niveau ${widget.level}, ${levelName(widget.level!).toLowerCase()}';
    final d = _d;
    return Scaffold(
      backgroundColor: Palette.night,
      appBar: AppBar(title: Text(widget.category.name)),
      body: AppBackground(
        child: d == null
          ? (_error != null ? ErrorView(_error!, onRetry: _load) : const LoadingView())
          : ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
              Constrained(
                maxWidth: 720,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    CategoryIcon(widget.category.icon, size: 56, seed: widget.category.id),
                    const SizedBox(width: 14),
                    Expanded(child: Text(title, style: context.text.headlineMedium)),
                  ]),
                  const SizedBox(height: 20),
                  _Rules(d: d),
                  const SizedBox(height: 24),
                  const SectionTitle('Tes résultats', icon: Icons.insights_rounded),
                  if (d.myGames == 0)
                    Text("Tu n'as pas encore joué à ce quiz.", style: TextStyle(color: context.colors.muted))
                  else
                    StatRow([
                      Stat('${d.myGames}', d.myGames > 1 ? 'parties' : 'partie', icon: Icons.sports_esports_rounded),
                      Stat(formatPoints(d.myBest), 'record', icon: Icons.emoji_events_rounded),
                      Stat(d.myAccuracy == null ? '–' : '${d.myAccuracy} %', 'de bonnes réponses',
                          icon: Icons.signal_cellular_alt_rounded, iconColor: context.colors.success),
                    ]),
                  const SizedBox(height: 24),
                  const SectionTitle('Meilleurs joueurs', icon: Icons.leaderboard_rounded),
                  if (d.top.isEmpty)
                    Text('Personne n’a encore terminé ce quiz. La première place est libre.',
                        style: TextStyle(color: context.colors.muted))
                  else
                    Panel(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(children: [
                        for (final p in d.top)
                          ListTile(
                            leading: RankBadge(p.rank),
                            title: Text(p.username, style: const TextStyle(fontWeight: FontWeight.w700)),
                            trailing: PointsPill(p.best),
                          ),
                      ]),
                    ),
                ]),
              ),
            ]),
      ),
      bottomNavigationBar: d == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Constrained(
                  maxWidth: 720,
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (!d.playable)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text('Ce quiz n’a pas encore de questions.',
                            textAlign: TextAlign.center, style: TextStyle(color: context.colors.muted)),
                      ),
                    GradientButton(label: 'Commencer la partie', icon: Icons.play_arrow_rounded, onPressed: d.playable ? _play : null),
                  ]),
                ),
              ),
            ),
    );
  }
}

class _Rules extends StatelessWidget {
  final QuizDetails d;
  const _Rules({required this.d});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rows = <(IconData, String, String)>[];
    if (d.level != null) {
      final l = d.levels.first;
      rows.addAll([
        (Icons.help_outline_rounded, 'Questions', '${l.questionCount}'),
        (Icons.timer_outlined, 'Temps par question', '${l.timeLimit} s'),
        (Icons.star_outline_rounded, 'Bonne réponse', '+${l.pointsPerQuestion} pts'),
      ]);
    } else {
      for (final l in d.levels) {
        rows.add((
          Icons.flag_outlined,
          'Niveau ${l.level}',
          l.playable ? '${plural(l.questionCount, 'question')}, ${l.timeLimit} s, +${l.pointsPerQuestion} pts' : 'pas de questions',
        ));
      }
    }
    rows.addAll([
      (Icons.call_split_rounded, 'Aides 50/50', d.level == null ? '${d.hints}, +1 par niveau réussi' : '${d.hints}'),
      (Icons.check_circle_outline_rounded, 'Pour réussir', '${d.passPercent} % de bonnes réponses'),
    ]);

    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(children: [
              Icon(rows[i].$1, size: 20, color: Palette.gold),
              const SizedBox(width: 12),
              Expanded(child: Text(rows[i].$2, style: TextStyle(color: c.muted))),
              const SizedBox(width: 12),
              Flexible(
                child: Text(rows[i].$3,
                    textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: tabular)),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}
