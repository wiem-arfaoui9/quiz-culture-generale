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
    final title = r.won ? (challenge ? 'Défi réussi !' : 'Niveau réussi !') : 'Pas cette fois';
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
    final animate = !reduceMotion(context);

    return Scaffold(
      backgroundColor: Palette.night,
      body: AppBackground(
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 32), children: [
            Constrained(
              maxWidth: 560,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: "Retour à l'accueil",
                    onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
                Panel(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: r.won ? const [Color(0xFF3A2AB8), Color(0xFF6A3FE0)] : const [Color(0xFF26245F), Color(0xFF3A2F7A)],
                  ),
                  borderColor: Colors.white.withAlpha(35),
                  radius: 30,
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
                  child: Column(children: [
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: r.won ? Palette.goldGradient : null,
                        color: r.won ? null : Colors.white.withAlpha(30),
                        boxShadow: r.won ? const [BoxShadow(color: Color(0x80F5A524), blurRadius: 30)] : null,
                      ),
                      child: Icon(r.won ? Icons.emoji_events_rounded : Icons.replay_rounded,
                          size: 44, color: r.won ? Palette.night : Colors.white),
                    ),
                    const SizedBox(height: 16),
                    Text(title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
                    const SizedBox(height: 6),
                    Text(detail, textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withAlpha(210), height: 1.4)),
                    const SizedBox(height: 22),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: animate ? 0.0 : r.points.toDouble(), end: r.points.toDouble()),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutCubic,
                      builder: (context, v, _) => Text(
                        formatPoints(v.round()),
                        style: const TextStyle(
                            color: Palette.gold, fontSize: 76, height: 1, fontWeight: FontWeight.w900, letterSpacing: -2, fontFeatures: tabular),
                      ),
                    ),
                    Text('points', style: TextStyle(color: Colors.white.withAlpha(210), fontSize: 17)),
                    const SizedBox(height: 16),
                    if (r.isNewBest)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(gradient: Palette.goldGradient, borderRadius: BorderRadius.circular(20)),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.auto_awesome_rounded, size: 18, color: Palette.night),
                          SizedBox(width: 6),
                          Text('Nouveau record', style: TextStyle(color: Palette.night, fontWeight: FontWeight.w800)),
                        ]),
                      )
                    else if (r.previousBest > 0)
                      Text('Ton record ici : ${formatPoints(r.previousBest)} pts', style: TextStyle(color: Colors.white.withAlpha(210))),
                  ]),
                ),
                const SizedBox(height: 16),
                StatRow([
                  Stat('${r.correct}/${r.total}', 'bonnes réponses', icon: Icons.check_circle_rounded, iconColor: c.success),
                  Stat('${r.accuracy} %', 'de réussite', icon: Icons.signal_cellular_alt_rounded),
                  Stat(formatDuration(r.durationSec), 'de jeu', icon: Icons.timer_outlined),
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
                                style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: tabular)),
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
                GradientButton(
                  label: 'Voir la correction',
                  icon: Icons.fact_check_rounded,
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReviewPage(scoreId: r.scoreId))),
                ),
                const SizedBox(height: 12),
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
      ),
    );
  }
}
