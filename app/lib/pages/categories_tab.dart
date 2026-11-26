import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../format.dart';
import '../models.dart';
import '../session.dart';
import '../session_refresh.dart';
import '../theme.dart';
import '../widgets.dart';
import 'admin_categories_page.dart';
import 'quiz_list_page.dart';

class CategoriesTab extends StatefulWidget {
  const CategoriesTab({super.key});
  @override
  State<CategoriesTab> createState() => _CategoriesTabState();
}

class _CategoriesTabState extends State<CategoriesTab> with SessionRefresh<CategoriesTab> {
  List<QuizCategory> _cats = [];
  String _filter = '';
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
    try {
      final list = await context.read<Session>().api.categories();
      if (!mounted) return;
      setState(() {
        _cats = list;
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

  Future<void> _open(QuizCategory c) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => QuizListPage(category: c)));
    if (mounted) _load();
  }

  Future<void> _manage() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminCategoriesPage()));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<Session>().isAdmin;
    final q = _filter.trim().toLowerCase();
    final shown = q.isEmpty ? _cats : _cats.where((c) => c.name.toLowerCase().contains(q)).toList();

    Widget body;
    if (_loading) {
      body = const LoadingView();
    } else if (_error != null) {
      body = ErrorView(_error!, onRetry: _load);
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
          Constrained(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_cats.length > 4) ...[
                TextField(
                  onChanged: (v) => setState(() => _filter = v),
                  decoration: const InputDecoration(hintText: 'Rechercher une catégorie', prefixIcon: Icon(Icons.search_rounded)),
                ),
                const SizedBox(height: 16),
              ],
              if (_cats.isEmpty)
                EmptyView(
                  icon: Icons.grid_view_rounded,
                  title: 'Aucune catégorie',
                  message: admin ? 'Crée la première catégorie et ajoute-lui des questions.' : "L'administrateur n'a pas encore créé de catégorie.",
                  action: admin ? 'Gérer les catégories' : null,
                  onAction: admin ? _manage : null,
                )
              else if (shown.isEmpty)
                EmptyView(icon: Icons.search_off_rounded, title: 'Aucun résultat', message: 'Aucune catégorie ne contient « $_filter ».')
              else
                CategoryGrid(categories: shown, onTap: _open),
            ]),
          ),
        ]),
      );
    }

    return SafeArea(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 12, 12),
          child: Constrained(
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Catégories', style: context.text.headlineMedium),
                  const SizedBox(height: 2),
                  Text('Choisis un thème, puis un niveau ou le défi complet.', style: TextStyle(color: context.colors.muted)),
                ]),
              ),
              if (admin)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: _manage,
                  icon: const Icon(Icons.tune_rounded, size: 20),
                  label: const Text('Gérer'),
                ),
            ]),
          ),
        ),
        Expanded(child: body),
      ]),
    );
  }
}

/// Grille adaptative : 2 colonnes sur téléphone (1 sur très petit écran), 3 sur tablette, 4 sur ordinateur.
class CategoryGrid extends StatelessWidget {
  final List<QuizCategory> categories;
  final void Function(QuizCategory) onTap;
  const CategoryGrid({super.key, required this.categories, required this.onTap});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        final cols = w >= 900 ? 4 : (w >= 600 ? 3 : (w >= 320 ? 2 : 1));
        const gap = 12.0;
        final cell = (w - gap * (cols - 1)) / cols;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final c in categories)
            SizedBox(width: cell, child: CategoryCard(category: c, compact: cell < 250, onTap: () => onTap(c))),
        ]);
      });
}

class CategoryCard extends StatelessWidget {
  final QuizCategory category;
  final VoidCallback onTap;
  final bool compact; // colonne étroite : icône au-dessus du texte
  const CategoryCard({super.key, required this.category, required this.onTap, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cat = category;
    final subtitle = cat.questionCount == 0
        ? 'Bientôt disponible'
        : '${plural(cat.questionCount, 'question')}, ${plural(cat.playableLevels, 'niveau')}';
    final best = cat.best > 0
        ? Row(children: [
            const Icon(Icons.emoji_events_rounded, color: Palette.gold, size: 13),
            const SizedBox(width: 3),
            Flexible(
              child: Text('${formatPoints(cat.best)} pts',
                  maxLines: 1,
                  style: const TextStyle(color: Palette.gold, fontSize: 12, fontWeight: FontWeight.w700, fontFeatures: tabular)),
            ),
          ])
        : null;

    if (compact) {
      return Panel(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CategoryIcon(cat.icon, size: 48, seed: cat.id),
            const Spacer(),
            const ChevronDot(),
          ]),
          const SizedBox(height: 12),
          Text(cat.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 3),
          Text(subtitle, style: TextStyle(color: c.muted, fontSize: 12.5, height: 1.25), maxLines: 2, overflow: TextOverflow.ellipsis),
          if (best != null) ...[const SizedBox(height: 4), best],
        ]),
      );
    }

    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 14, 10, 14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Row(children: [
          CategoryIcon(cat.icon, size: 50, seed: cat.id),
          const SizedBox(width: 12),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cat.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 3),
              Text(subtitle,
                  style: TextStyle(color: c.muted, fontSize: 12.5, height: 1.25),
                  maxLines: cat.best > 0 ? 1 : 2,
                  overflow: TextOverflow.ellipsis),
              if (best != null) ...[const SizedBox(height: 3), best],
            ]),
          ),
          const SizedBox(width: 6),
          const ChevronDot(),
        ]),
      ),
    );
  }
}
