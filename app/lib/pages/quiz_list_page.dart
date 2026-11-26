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
        color: Palette.gold,
        backgroundColor: Palette.card,
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
          Constrained(
            maxWidth: 720,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                CategoryIcon(_cat.icon, size: 68, seed: _cat.id),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_cat.name, style: context.text.headlineMedium),
                    const SizedBox(height: 4),
                    Text(
                      _cat.games == 0
                          ? plural(_cat.questionCount, 'question')
                          : '${plural(_cat.questionCount, 'question')}, ${plural(_cat.games, 'partie jouée', 'parties jouées')}',
                      style: TextStyle(color: c.muted),
                    ),
                  ]),
                ),
              ]),
              const SizedBox(height: 24),
              _ChallengeCard(category: _cat, enabled: canChallenge, onTap: () => _open(null)),
              const SizedBox(height: 26),
              const SectionTitle('Par niveau', icon: Icons.stairs_rounded),
              for (final l in _cat.levels)
                Padding(padding: const EdgeInsets.only(bottom: 12), child: _LevelTile(info: l, onTap: () => _open(l.level))),
            ]),
          ),
        ]),
      );
    }
    return Scaffold(
      backgroundColor: Palette.night,
      appBar: AppBar(),
      body: AppBackground(child: body),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  final QuizCategory category;
  final bool enabled;
  final VoidCallback onTap;
  const _ChallengeCard({required this.category, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: enabled ? 1 : 0.6,
        child: Panel(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF3A2AB8), Color(0xFF6A3FE0)],
          ),
          borderColor: Colors.white.withAlpha(35),
          radius: 26,
          padding: const EdgeInsets.all(22),
          onTap: enabled ? onTap : null,
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Icon(Icons.local_fire_department_rounded, color: Palette.gold, size: 24),
                  SizedBox(width: 6),
                  Text('Défi complet', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 8),
                Text(
                  enabled
                      ? 'Les trois niveaux à la suite. Réussis un niveau pour débloquer le suivant et gagner une aide 50/50.'
                      : 'Disponible dès que le niveau 1 contient des questions.',
                  style: TextStyle(color: Colors.white.withAlpha(215), height: 1.4),
                ),
                if (category.challengeBest > 0) ...[
                  const SizedBox(height: 12),
                  PointsPill(category.challengeBest, gold: true),
                ],
              ]),
            ),
            if (enabled) ...[
              const SizedBox(width: 14),
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: Palette.goldGradient,
                  boxShadow: [BoxShadow(color: Color(0x66F5A524), blurRadius: 16, offset: Offset(0, 6))],
                ),
                child: const Icon(Icons.play_arrow_rounded, color: Palette.night, size: 34),
              ),
            ],
          ]),
        ),
      );
}

class _LevelTile extends StatelessWidget {
  final LevelInfo info;
  final VoidCallback onTap;
  const _LevelTile({required this.info, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Opacity(
      opacity: info.playable ? 1 : 0.5,
      child: Panel(
        onTap: info.playable ? onTap : null,
        padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              LevelBadge(info.level),
              const SizedBox(height: 12),
              if (info.playable)
                Wrap(spacing: 14, runSpacing: 6, children: [
                  _Fact(Icons.help_outline_rounded, plural(info.questionCount, 'question')),
                  _Fact(Icons.timer_outlined, '${info.timeLimit} s'),
                  _Fact(Icons.star_outline_rounded, '+${info.pointsPerQuestion} pts'),
                ])
              else
                Text('Aucune question pour l’instant', style: TextStyle(color: c.muted, fontSize: 13)),
            ]),
          ),
          const SizedBox(width: 8),
          if (info.best > 0)
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              PointsPill(info.best),
              const SizedBox(height: 4),
              Text('record', style: TextStyle(color: c.muted, fontSize: 12)),
            ])
          else if (info.playable)
            const ChevronDot(),
        ]),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Fact(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: context.colors.muted),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(color: context.colors.muted, fontSize: 13, fontFeatures: tabular)),
      ]);
}
