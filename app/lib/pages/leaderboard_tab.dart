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

    Widget content;
    if (_loading && board == null) {
      content = const LoadingView();
    } else if (_error != null && board == null) {
      content = ErrorView(_error!, onRetry: _load);
    } else if (board == null || board.entries.isEmpty) {
      content = EmptyView(
        icon: Icons.leaderboard_rounded,
        title: 'Aucun joueur classé',
        message: _period == 'all' ? 'Personne n’a encore terminé de partie ici.' : 'Aucune partie terminée sur cette période.',
        action: 'Jouer une partie',
        onAction: widget.onPlay,
      );
    } else {
      final podium = board.entries.length >= 3 ? board.entries.take(3).toList() : <LeaderEntry>[];
      final rest = board.entries.skip(podium.length).toList();
      final meVisible = board.entries.any((e) => e.userId == board.me?.userId);
      content = AnimatedOpacity(
        opacity: _loading ? 0.5 : 1,
        duration: const Duration(milliseconds: 150),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (podium.isNotEmpty) ...[
            _Podium(entries: podium, meId: me?.id),
            const SizedBox(height: 16),
          ],
          if (rest.isNotEmpty)
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                for (var i = 0; i < rest.length; i++) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  _LeaderRow(entry: rest[i], isMe: rest[i].userId == me?.id),
                ],
              ]),
            ),
          if (board.me != null && !meVisible) ...[
            const SizedBox(height: 12),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 6),
              borderColor: Palette.violet.withAlpha(150),
              child: _LeaderRow(entry: board.me!, isMe: true),
            ),
          ],
          const SizedBox(height: 12),
          Text(plural(board.totalPlayers, 'joueur classé', 'joueurs classés'),
              textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 13)),
        ]),
      );
    }

    return SafeArea(
      child: RefreshIndicator(
        color: Palette.gold,
        backgroundColor: Palette.card,
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 28), children: [
          Constrained(
            maxWidth: 720,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Icon(Icons.emoji_events_rounded, color: Palette.gold, size: 30),
                const SizedBox(width: 10),
                Expanded(child: Text('Classement', style: context.text.headlineMedium)),
              ]),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    backgroundColor: Palette.card,
                    foregroundColor: Palette.muted,
                    selectedBackgroundColor: Palette.violet,
                    selectedForegroundColor: Colors.white,
                    side: const BorderSide(color: Palette.line),
                  ),
                  segments: const [
                    ButtonSegment(value: 'all', label: Text('Toujours')),
                    ButtonSegment(value: 'month', label: Text('30 jours')),
                    ButtonSegment(value: 'week', label: Text('7 jours')),
                  ],
                  selected: {_period},
                  onSelectionChanged: (s) => _setPeriod(s.first),
                ),
              ),
              if (_cats.isNotEmpty) ...[
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    _chip('Toutes', _categoryId == null, () => _setCategory(null)),
                    for (final cat in _cats) _chip('${cat.icon} ${cat.name}', _categoryId == cat.id, () => _setCategory(cat.id)),
                  ]),
                ),
              ],
              const SizedBox(height: 12),
              Text(explanation, style: TextStyle(color: c.muted, fontSize: 13)),
              const SizedBox(height: 18),
              content,
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          backgroundColor: Palette.card,
          selectedColor: Palette.violet,
          side: BorderSide(color: selected ? Palette.violet : Palette.line),
          labelStyle: TextStyle(color: selected ? Colors.white : Palette.muted, fontWeight: FontWeight.w600),
          shape: const StadiumBorder(),
          onSelected: (_) => onTap(),
        ),
      );
}

/// Podium des 3 premiers : 2e, 1er (plus haut), 3e.
class _Podium extends StatelessWidget {
  final List<LeaderEntry> entries;
  final int? meId;
  const _Podium({required this.entries, required this.meId});

  @override
  Widget build(BuildContext context) {
    final order = [entries[1], entries[0], entries[2]];
    const heights = [88.0, 116.0, 70.0];
    return Panel(
      padding: const EdgeInsets.fromLTRB(10, 20, 10, 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < 3; i++)
          Expanded(child: _PodiumColumn(entry: order[i], height: heights[i], isMe: order[i].userId == meId, first: i == 1)),
      ]),
    );
  }
}

class _PodiumColumn extends StatelessWidget {
  final LeaderEntry entry;
  final double height;
  final bool isMe;
  final bool first;
  const _PodiumColumn({required this.entry, required this.height, required this.isMe, required this.first});

  @override
  Widget build(BuildContext context) {
    final initials = entry.username.length >= 2 ? entry.username.substring(0, 2).toUpperCase() : entry.username.toUpperCase();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (first) const Icon(Icons.workspace_premium_rounded, color: Palette.gold, size: 26),
        Avatar(initials, size: first ? 58 : 48, highlight: isMe || first),
        const SizedBox(height: 8),
        Text(isMe ? '${entry.username} (toi)' : entry.username,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        const SizedBox(height: 2),
        Text('${formatPoints(entry.points)} pts',
            style: const TextStyle(color: Palette.gold, fontWeight: FontWeight.w800, fontSize: 13, fontFeatures: tabular)),
        const SizedBox(height: 8),
        Container(
          height: height,
          width: double.infinity,
          alignment: Alignment.topCenter,
          padding: const EdgeInsets.only(top: 10),
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: first ? const [Color(0xFF6A3FE0), Color(0xFF2E2390)] : const [Color(0xFF3A2F8A), Color(0xFF1E1B56)],
            ),
          ),
          child: RankBadge(entry.rank, size: 32),
        ),
      ]),
    );
  }
}

class _LeaderRow extends StatelessWidget {
  final LeaderEntry entry;
  final bool isMe;
  const _LeaderRow({required this.entry, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sub = [
      plural(entry.games, 'partie'),
      if (entry.accuracy != null) '${entry.accuracy} % de réussite',
    ].join(', ');

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: isMe ? Palette.violetSoft : null,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Row(children: [
        RankBadge(entry.rank),
        const SizedBox(width: 12),
        Avatar(entry.username.length >= 2 ? entry.username.substring(0, 2).toUpperCase() : entry.username.toUpperCase(),
            size: 38, highlight: isMe),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(isMe ? '${entry.username} (toi)' : entry.username,
                style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(sub, style: TextStyle(color: c.muted, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
        const SizedBox(width: 8),
        PointsPill(entry.points),
      ]),
    );
  }
}
