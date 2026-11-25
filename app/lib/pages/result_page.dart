import 'package:flutter/material.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'game_page.dart';
import 'review_page.dart';

/// Score final d'une partie (déjà enregistrée par le serveur).
class ResultPage extends StatelessWidget {
  final GameResult result;
  final QuizCategory category;
  final int? level;
  const ResultPage({super.key, required this.result, required this.category, this.level});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = result;
    final challenge = r.mode == 'challenge';
    final title = r.won ? (challenge ? 'Défi réussi' : 'Niveau réussi') : 'Pas cette fois';
    final failedLevel = r.levels.where((l) => !l.passed).toList();
    final String detail;
    if (r.won) {
      detail = challenge ? 'Tu as franchi les ${r.levelReached} niveaux de ${category.name}.' : '${category.name}, niveau ${r.levelReached}.';
    } else if (failedLevel.isNotEmpty) {
      final l = failedLevel.first;
      detail = 'Il fallait ${l.threshold} bonnes réponses sur ${l.total} au niveau ${l.level}. Tu en as eu ${l.correct}.';
    } else {
      detail = category.name;
    }

    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
          Constrained(
            maxWidth: 560,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Panel(
                color: c.stage,
                borderColor: c.stage,
                radius: 24,
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
                  const SizedBox(height: 6),
                  Text(detail, style: TextStyle(color: Colors.white.withAlpha(205), height: 1.4)),
                  const SizedBox(height: 24),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(formatPoints(r.points),
                        style: const TextStyle(
                            color: Palette.mimosa, fontSize: 72, height: 1, fontWeight: FontWeight.w900, letterSpacing: -2, fontFeatures: tabular)),
                    const SizedBox(width: 10),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text('points', style: TextStyle(color: Colors.white.withAlpha(205), fontSize: 18)),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  if (r.isNewBest)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: Palette.mimosa, borderRadius: BorderRadius.circular(10)),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.emoji_events_rounded, size: 18, color: Palette.ink),
                        SizedBox(width: 6),
                        Text('Nouveau record', style: TextStyle(color: Palette.ink, fontWeight: FontWeight.w800)),
                      ]),
                    )
                  else if (r.previousBest > 0)
                    Text('Ton record ici : ${formatPoints(r.previousBest)} pts',
                        style: TextStyle(color: Colors.white.withAlpha(205))),
                ]),
              ),
              const SizedBox(height: 16),
              StatRow([
                Stat('${r.correct}/${r.total}', 'bonnes réponses'),
                Stat('${r.accuracy} %', 'de réussite'),
                Stat(formatDuration(r.durationSec), 'de jeu'),
              ]),
              if (challenge && r.levels.isNotEmpty) ...[
                const SizedBox(height: 16),
                Panel(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Column(children: [
                    for (var i = 0; i < r.levels.length; i++) ...[
                      if (i > 0) const Divider(),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(children: [
                          LevelBadge(r.levels[i].level),
                          const Spacer(),
                          Text('${r.levels[i].correct}/${r.levels[i].total}',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: tabular)),
                          const SizedBox(width: 10),
                          Icon(r.levels[i].passed ? Icons.check_circle_rounded : Icons.cancel_rounded,
                              color: r.levels[i].passed ? c.success : c.danger, size: 22),
                        ]),
                      ),
                    ],
                  ]),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReviewPage(scoreId: r.scoreId))),
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Voir la correction'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => GamePage(category: category, level: level)),
                ),
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Rejouer'),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
                child: const Text("Retour à l'accueil"),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
