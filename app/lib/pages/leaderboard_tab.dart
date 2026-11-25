import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../format.dart';
import '../models.dart';
import '../session.dart';
import '../session_refresh.dart';
import '../theme.dart';
import '../widgets.dart';

class LeaderboardTab extends StatefulWidget {
  final VoidCallback onPlay;
  const LeaderboardTab({super.key, required this.onPlay});
  @override
  State<LeaderboardTab> createState() => _LeaderboardTabState();
}

class _LeaderboardTabState extends State<LeaderboardTab> with SessionRefresh<LeaderboardTab> {
  String _period = 'all';
  int? _categoryId;
  List<QuizCategory> _cats = [];
  Leaderboard? _board;
  String? _error;
  bool _loading = true;
  int _request = 0; // ignore les réponses d'un filtre déjà abandonné

  @override
  void initState() {
    super.initState();
    _loadCategories();
    _load();
  }

  @override
  void onDataChanged() => _load();

  Future<void> _loadCategories() async {
    try {
      final cats = await context.read<Session>().api.categories();
      if (mounted) setState(() => _cats = cats);
    } catch (_) {
      // le filtre par catégorie reste simplement masqué
    }
  }

  Future<void> _load() async {
    final id = ++_request;
    if (!_loading) setState(() => _loading = true);
    try {
      final b = await context.read<Session>().api.leaderboard(categoryId: _categoryId, period: _period);
      if (!mounted || id != _request) return;
      setState(() {
        _board = b;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || id != _request) return;
      setState(() {
        _error = errorText(e);
        _loading = false;
      });
    }
  }

  void _setPeriod(String p) {
    setState(() => _period = p);
    _load();
  }

  void _setCategory(int? id) {
    setState(() => _categoryId = id);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final me = context.watch<Session>().user;
    final board = _board;
    final explanation = _categoryId == null
        ? 'Score total : la somme de tes meilleurs scores dans chaque catégorie.'
        : 'Meilleur score obtenu dans cette catégorie.';

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
          Constrained(
            maxWidth: 720,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Classement', style: context.text.headlineMedium),
              const SizedBox(height: 16),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'all', label: Text('Depuis le début')),
                  ButtonSegment(value: 'month', label: Text('30 jours')),
                  ButtonSegment(value: 'week', label: Text('7 jours')),
                ],
                selected: {_period},
                onSelectionChanged: (s) => _setPeriod(s.first),
              ),
              if (_cats.isNotEmpty) ...[
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    _chip('Toutes les catégories', _categoryId == null, () => _setCategory(null)),
                    for (final cat in _cats) _chip('${cat.icon} ${cat.name}', _categoryId == cat.id, () => _setCategory(cat.id)),
                  ]),
                ),
              ],
              const SizedBox(height: 12),
              Text(explanation, style: TextStyle(color: c.muted, fontSize: 13)),
              const SizedBox(height: 16),
              if (_loading && board == null)
                const LoadingView()
              else if (_error != null && board == null)
                ErrorView(_error!, onRetry: _load)
              else if (board != null && board.entries.isEmpty)
                EmptyView(
                  icon: Icons.leaderboard_rounded,
                  title: 'Aucun joueur classé',
                  message: _period == 'all' ? 'Personne n’a encore terminé de partie ici.' : 'Aucune partie terminée sur cette période.',
                  action: 'Jouer une partie',
                  onAction: widget.onPlay,
                )
              else if (board != null)
                AnimatedOpacity(
                  opacity: _loading ? 0.5 : 1,
                  duration: const Duration(milliseconds: 150),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Panel(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(children: [
                        for (var i = 0; i < board.entries.length; i++) ...[
                          if (i > 0) const Divider(indent: 16, endIndent: 16),
                          _LeaderRow(entry: board.entries[i], isMe: board.entries[i].userId == me?.id),
                        ],
                      ]),
                    ),
                    if (board.me != null && !board.entries.any((e) => e.userId == board.me!.userId)) ...[
                      const SizedBox(height: 12),
                      Panel(padding: const EdgeInsets.symmetric(vertical: 4), child: _LeaderRow(entry: board.me!, isMe: true)),
                    ],
                    const SizedBox(height: 12),
                    Text(plural(board.totalPlayers, 'joueur classé', 'joueurs classés'),
                        textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 13)),
                  ]),
                ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(label: Text(label), selected: selected, onSelected: (_) => onTap()),
      );
}

class _LeaderRow extends StatelessWidget {
  final LeaderEntry entry;
  final bool isMe;
  const _LeaderRow({required this.entry, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final podium = entry.rank <= 3;
    final rankColor = switch (entry.rank) {
      1 => Palette.mimosa,
      2 => const Color(0xFFC9CCD8),
      3 => const Color(0xFFE0A574),
      _ => Colors.transparent,
    };
    final sub = [
      plural(entry.games, 'partie'),
      if (entry.accuracy != null) '${entry.accuracy} % de réussite',
    ].join(', ');

    return Container(
      color: isMe ? c.brandSoft : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: rankColor, borderRadius: BorderRadius.circular(10)),
          child: Text('${entry.rank}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontFeatures: tabular,
                color: podium ? Palette.ink : c.muted,
              )),
        ),
        const SizedBox(width: 12),
        Avatar(entry.username.length >= 2 ? entry.username.substring(0, 2).toUpperCase() : entry.username.toUpperCase(),
            size: 36, highlight: isMe),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(isMe ? '${entry.username} (toi)' : entry.username,
                style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(sub, style: TextStyle(color: c.muted, fontSize: 12)),
          ]),
        ),
        Text(formatPoints(entry.points), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, fontFeatures: tabular, color: c.ink)),
      ]),
    );
  }
}
