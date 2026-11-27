import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../format.dart';
import '../models.dart';
import '../session.dart';
import '../session_refresh.dart';
import '../theme.dart';
import '../widgets.dart';
import 'categories_tab.dart';
import 'home_shell.dart';
import 'history_page.dart';
import 'quiz_list_page.dart';
import 'review_page.dart';
import '../screens/chat_screen.dart';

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

  void _openChat() {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => const ChatScreen(),
    ),
  );
}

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
        color: Palette.gold,
        backgroundColor: Palette.card,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Constrained(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Expanded(child: Align(alignment: Alignment.centerLeft, child: Wordmark(size: 24))),
                  Semantics(
                    button: true,
                    label: 'Profil',
                    child: GestureDetector(
                      onTap: () => widget.onOpenTab(Tabs.profile),
                      child: Avatar(user?.initials ?? '?', size: 48, highlight: true),
                    ),
                  ),
                ]),
                const SizedBox(height: 22),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: ExcludeSemantics(child: Text('👋', style: TextStyle(fontSize: 32))),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Bonjour, ${user?.username ?? ''}',
                          style: context.text.headlineMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Text(
                        s.games == 0
                            ? 'Prêt pour ta première partie ?'
                            : 'Tu as joué ${plural(s.games, 'partie')} et répondu à ${plural(s.answeredQuestions, 'question')}.',
                        style: TextStyle(color: c.muted, fontSize: 15),
                      ),
                    ]),
                  ),
                ]),
                                const SizedBox(height: 22),

                              // Assistant IA card
                              Panel(
                                borderColor: Palette.gold.withAlpha(90),
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: Palette.gold.withAlpha(30),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: const Icon(
                                        Icons.auto_awesome_rounded,
                                        color: Palette.gold,
                                        size: 26,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Assistant IA',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Pose tes questions et apprends de nouvelles choses.',
                                            style: TextStyle(
                                              color: c.muted,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: _openChat,
                                      icon: const Icon(
                                        Icons.arrow_forward_ios_rounded,
                                        size: 18,
                                        color: Palette.gold,
                                      ),
                                      tooltip: 'Ouvrir l’assistant IA',
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 22),

                              if (s.games == 0)
                                _FirstGame(onStart: () => widget.onOpenTab(Tabs.play))
                else
                  StatRow([
                    Stat(formatPoints(s.globalPoints), 'points au classement', icon: Icons.star_rounded),
                    Stat(s.globalRank == null ? '–' : '${s.globalRank}e', 'sur ${plural(s.totalPlayers, 'joueur')}',
                        icon: Icons.emoji_events_rounded),
                    Stat(s.accuracy == null ? '–' : '${s.accuracy} %', 'de bonnes réponses',
                        icon: Icons.signal_cellular_alt_rounded, iconColor: c.success),
                    Stat(formatPoints(s.bestScore), 'meilleur score', icon: Icons.military_tech_rounded),
                  ]),
                const SizedBox(height: 24),
                SectionTitle('Catégories',
                    icon: Icons.grid_view_rounded, action: 'Tout voir', onAction: () => widget.onOpenTab(Tabs.play)),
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
                const SizedBox(height: 24),
                SectionTitle(
                  'Dernières parties',
                  icon: Icons.history_rounded,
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
  Widget build(BuildContext context) => Panel(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2E2390), Color(0xFF4B2FB8)],
        ),
        borderColor: Colors.white.withAlpha(30),
        padding: const EdgeInsets.all(22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.bolt_rounded, color: Palette.gold, size: 26),
            SizedBox(width: 8),
            Expanded(
              child: Text('Comment ça marche', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 10),
          Text(
            'Chaque question a quatre réponses et une seule est juste. Réponds avant la fin du chrono : '
            'une bonne réponse rapporte 10 points au niveau 1, 20 au niveau 2 et 30 au niveau 3.',
            style: TextStyle(color: Colors.white.withAlpha(215), height: 1.5),
          ),
          const SizedBox(height: 18),
          GradientButton(label: 'Choisir une catégorie', icon: Icons.play_arrow_rounded, gold: true, onPressed: onStart),
        ]),
      );
}
