import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../format.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';

/// Ouvre la correction d'une partie de l'historique (si elle existe).
void openReview(BuildContext context, HistoryItem item) {
  if (!item.hasCorrection) {
    snack(context, 'Cette partie date de l’ancienne version : la correction détaillée n’est pas disponible.');
    return;
  }
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReviewPage(scoreId: item.id)));
}

/// Correction d'une partie : chaque question, ta réponse, la bonne réponse et l'explication.
class ReviewPage extends StatefulWidget {
  final int scoreId;
  const ReviewPage({super.key, required this.scoreId});
  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  GameReview? _review;
  String? _error;
  bool _errorsOnly = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await context.read<Session>().api.review(widget.scoreId);
      if (mounted) setState(() => _review = r);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _review;
    return Scaffold(
      backgroundColor: Palette.night,
      appBar: AppBar(title: const Text('Correction')),
      body: AppBackground(
        child: r == null ? (_error != null ? ErrorView(_error!, onRetry: _load) : const LoadingView()) : _content(r),
      ),
    );
  }

  Widget _content(GameReview r) {
    final c = context.colors;
    final g = r.game;
    final wrong = r.answers.where((a) => !a.isCorrect).length;
    final shown = _errorsOnly ? r.answers.where((a) => !a.isCorrect).toList() : r.answers;

    return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
      Constrained(
        maxWidth: 720,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            CategoryIcon(g.category.icon, size: 52, seed: g.category.id),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(g.category.name, style: context.text.titleLarge),
                Text('${g.modeLabel}, ${formatDate(g.playedAt)}', style: TextStyle(color: c.muted)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          StatRow([
            Stat(formatPoints(g.points), 'points', icon: Icons.star_rounded),
            Stat('${g.correct ?? 0}/${g.total ?? 0}', 'bonnes réponses', icon: Icons.check_circle_rounded, iconColor: c.success),
            Stat(g.accuracy == null ? '–' : '${g.accuracy} %', 'de réussite', icon: Icons.signal_cellular_alt_rounded),
          ]),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: false, label: Text('Toutes (${r.answers.length})')),
                ButtonSegment(value: true, label: Text('Erreurs ($wrong)')),
              ],
              selected: {_errorsOnly},
              onSelectionChanged: (s) => setState(() => _errorsOnly = s.first),
            ),
          ),
          const SizedBox(height: 16),
          if (shown.isEmpty)
            const EmptyView(icon: Icons.verified_rounded, title: 'Aucune erreur', message: 'Toutes tes réponses étaient justes.')
          else
            for (final a in shown) Padding(padding: const EdgeInsets.only(bottom: 12), child: _AnswerCard(a)),
        ]),
      ),
    ]);
  }
}

class _AnswerCard extends StatelessWidget {
  final ReviewAnswer a;
  const _AnswerCard(this.a);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final seconds = (a.timeMs / 1000).toStringAsFixed(1).replaceAll('.', ',');
    return Panel(
      borderColor: a.isCorrect ? c.success.withAlpha(90) : c.danger.withAlpha(120),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(a.isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 20, color: a.isCorrect ? c.success : c.danger),
          const SizedBox(width: 6),
          Flexible(
            child: Text('Question ${a.position}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          LevelBadge(a.level, compact: true),
          const Spacer(),
          Icon(Icons.timer_outlined, size: 16, color: c.muted),
          const SizedBox(width: 4),
          Text(a.timedOut ? 'temps écoulé' : '$seconds s', style: TextStyle(color: c.muted, fontSize: 13, fontFeatures: tabular)),
        ]),
        const SizedBox(height: 10),
        Text(a.text, style: context.text.titleMedium),
        const SizedBox(height: 12),
        for (var i = 0; i < a.options.length; i++) _optionRow(context, i),
        if (a.timedOut)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Aucune réponse donnée avant la fin du chrono.', style: TextStyle(color: c.danger, fontSize: 13)),
          ),
        if (a.explanation.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.brandSoft, borderRadius: BorderRadius.circular(12)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.lightbulb_rounded, size: 18, color: Palette.gold),
              const SizedBox(width: 8),
              Expanded(child: Text(a.explanation, style: TextStyle(color: c.onBrandSoft, height: 1.4))),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _optionRow(BuildContext context, int i) {
    final c = context.colors;
    final isCorrect = i == a.correctIndex;
    final isChosenWrong = i == a.chosenIndex && !isCorrect;
    final Color color = isCorrect ? c.success : (isChosenWrong ? c.danger : c.muted);
    final IconData icon = isCorrect ? Icons.check_circle_rounded : (isChosenWrong ? Icons.cancel_rounded : Icons.circle_outlined);
    String label = a.options[i];
    if (isCorrect && i == a.chosenIndex) label = '$label  (ta réponse)';
    if (isChosenWrong) label = '$label  (ta réponse)';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: isCorrect || isChosenWrong ? color : c.ink,
              fontWeight: isCorrect || isChosenWrong ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ]),
    );
  }
}
