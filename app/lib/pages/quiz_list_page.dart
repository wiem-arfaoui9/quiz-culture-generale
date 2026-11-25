import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../format.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'quiz_detail_page.dart';

/// Les quiz d'une catégorie : le défi complet, puis chaque niveau.
class QuizListPage extends StatefulWidget {
  final QuizCategory category;
  const QuizListPage({super.key, required this.category});
  @override
  State<QuizListPage> createState() => _QuizListPageState();
}

class _QuizListPageState extends State<QuizListPage> {
  late QuizCategory _cat = widget.category;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await context.read<Session>().api.category(widget.category.id);
      if (!mounted) return;
      setState(() {
        _cat = c;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorText(e);
        _loading = false;
      });
    }
  }

  Future<void> _open(int? level) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => QuizDetailPage(category: _cat, level: level)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget body;
    if (_loading && _cat.levels.isEmpty) {
      body = const LoadingView();
    } else if (_error != null && _cat.levels.isEmpty) {
      body = ErrorView(_error!, onRetry: _load);
    } else {
      final canChallenge = _cat.levels.isNotEmpty && _cat.levels.first.playable;
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
          Constrained(
            maxWidth: 720,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                CategoryIcon(_cat.icon, size: 64),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_cat.name, style: context.text.headlineMedium),
                    const SizedBox(height: 4),
                    Text(
                      _cat.games == 0 ? plural(_cat.questionCount, 'question') : '${plural(_cat.questionCount, 'question')}, ${plural(_cat.games, 'partie jouée', 'parties jouées')}',
                      style: TextStyle(color: c.muted),
                    ),
                  ]),
                ),
              ]),
              const SizedBox(height: 24),
              _ChallengeCard(category: _cat, enabled: canChallenge, onTap: () => _open(null)),
              const SizedBox(height: 24),
              const SectionTitle('Par niveau'),
              for (final l in _cat.levels)
                Padding(padding: const EdgeInsets.only(bottom: 10), child: _LevelTile(info: l, onTap: () => _open(l.level))),
            ]),
          ),
        ]),
      );
    }
    return Scaffold(appBar: AppBar(), body: body);
  }
}

class _ChallengeCard extends StatelessWidget {
  final QuizCategory category;
  final bool enabled;
  final VoidCallback onTap;
  const _ChallengeCard({required this.category, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      color: c.stage,
      borderColor: c.stage,
      padding: const EdgeInsets.all(20),
      onTap: enabled ? onTap : null,
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Défi complet', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
              enabled
                  ? 'Les trois niveaux à la suite. Réussis un niveau pour débloquer le suivant et gagner une aide.'
                  : 'Disponible dès que le niveau 1 contient des questions.',
              style: TextStyle(color: Colors.white.withAlpha(210), height: 1.4),
            ),
            if (category.challengeBest > 0) ...[
              const SizedBox(height: 12),
              Row(children: [
                const Icon(Icons.emoji_events_rounded, color: Palette.mimosa, size: 18),
                const SizedBox(width: 6),
                Text('Record : ${formatPoints(category.challengeBest)} pts',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ]),
            ],
          ]),
        ),
        if (enabled) ...[
          const SizedBox(width: 12),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: Palette.mimosa, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.play_arrow_rounded, color: Palette.ink, size: 28),
          ),
        ],
      ]),
    );
  }
}

class _LevelTile extends StatelessWidget {
  final LevelInfo info;
  final VoidCallback onTap;
  const _LevelTile({required this.info, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Opacity(
      opacity: info.playable ? 1 : 0.55,
      child: Panel(
        onTap: info.playable ? onTap : null,
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              LevelBadge(info.level),
              const SizedBox(height: 10),
              Text(
                info.playable
                    ? '${plural(info.questionCount, 'question')}, ${info.timeLimit} s par question, ${info.pointsPerQuestion} pts par bonne réponse'
                    : 'Aucune question pour l’instant',
                style: TextStyle(color: c.muted, fontSize: 13),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          if (info.best > 0)
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(formatPoints(info.best), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, fontFeatures: tabular, color: c.ink)),
              Text('record', style: TextStyle(color: c.muted, fontSize: 12)),
            ])
          else if (info.playable)
            Icon(Icons.chevron_right_rounded, color: c.muted),
        ]),
      ),
    );
  }
}
