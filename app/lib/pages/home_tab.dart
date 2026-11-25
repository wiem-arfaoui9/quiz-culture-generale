import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../format.dart';
import '../models.dart';
import '../session.dart';
import '../session_refresh.dart';
import '../theme.dart';
import '../widgets.dart';
import 'categories_tab.dart';
import 'history_page.dart';
import 'quiz_list_page.dart';
import 'review_page.dart';

class HomeTab extends StatefulWidget {
  final void Function(int tab) onOpenTab;
  const HomeTab({super.key, required this.onOpenTab});
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> with SessionRefresh<HomeTab> {
  ProfileStats? _stats;
  List<QuizCategory> _cats = [];
  List<HistoryItem> _recent = [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void onDataChanged() => _load();

  Future<void> _load() async {
    final api = context.read<Session>().api;
    try {
      final stats = api.stats();
      final cats = api.categories();
      final recent = api.history(limit: 3);
      final s = await stats;
      final c = await cats;
      final r = await recent;
      if (!mounted) return;
      setState(() {
        _stats = s;
        _cats = c;
        _recent = r.items;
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

  @override
  Widget build(BuildContext context) {
    final user = context.watch<Session>().user;
    if (_loading) return const SafeArea(child: LoadingView());
    if (_error != null) return SafeArea(child: ErrorView(_error!, onRetry: _load));
    final s = _stats!;
    final c = context.colors;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            Constrained(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Bonjour, ${user?.username ?? ''}', style: context.text.headlineMedium),
                      const SizedBox(height: 4),
                      Text(
                        s.games == 0
                            ? 'Prêt pour ta première partie ?'
                            : 'Tu as joué ${plural(s.games, 'partie')} et répondu à ${plural(s.answeredQuestions, 'question')}.',
                        style: TextStyle(color: c.muted),
                      ),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => widget.onOpenTab(3),
                    child: Avatar(user?.initials ?? '?', size: 48),
                  ),
                ]),
                const SizedBox(height: 24),
                if (s.games == 0)
                  _FirstGame(onStart: () => widget.onOpenTab(1))
                else
                  StatRow([
                    Stat(formatPoints(s.globalPoints), 'points au classement'),
                    Stat(s.globalRank == null ? '–' : '${s.globalRank}e', 'sur ${plural(s.totalPlayers, 'joueur')}'),
                    Stat(s.accuracy == null ? '–' : '${s.accuracy} %', 'de bonnes réponses'),
                    Stat(formatPoints(s.bestScore), 'meilleur score'),
                  ]),
                const SizedBox(height: 20),
                SectionTitle('Catégories', action: 'Tout voir', onAction: () => widget.onOpenTab(1)),
                if (_cats.isEmpty)
                  const EmptyView(
                    icon: Icons.grid_view_rounded,
                    title: 'Aucune catégorie',
                    message: "L'administrateur n'a pas encore créé de catégorie.",
                  )
                else
                  CategoryGrid(
                    categories: _cats.take(4).toList(),
                    onTap: (cat) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => QuizListPage(category: cat))),
                  ),
                const SizedBox(height: 20),
                SectionTitle(
                  'Dernières parties',
                  action: _recent.isEmpty ? null : 'Historique',
                  onAction: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HistoryPage())),
                ),
                if (_recent.isEmpty)
                  Text('Tes parties apparaîtront ici, avec leur correction.', style: TextStyle(color: c.muted))
                else
                  for (final item in _recent)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: HistoryTile(item: item, onTap: () => openReview(context, item)),
                    ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _FirstGame extends StatelessWidget {
  final VoidCallback onStart;
  const _FirstGame({required this.onStart});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      color: c.stage,
      borderColor: c.stage,
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Comment ça marche',
            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        Text(
          'Chaque question a quatre réponses et une seule est juste. Réponds avant la fin du chrono : '
          'une bonne réponse rapporte 10 points au niveau 1, 20 au niveau 2 et 30 au niveau 3.',
          style: TextStyle(color: Colors.white.withAlpha(215), height: 1.5),
        ),
        const SizedBox(height: 18),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Palette.mimosa, foregroundColor: Palette.ink),
          onPressed: onStart,
          child: const Text('Choisir une catégorie'),
        ),
      ]),
    );
  }
}
