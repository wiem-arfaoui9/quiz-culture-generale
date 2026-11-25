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
              Expanded(child: Text('Catégories', style: context.text.headlineMedium)),
              if (admin)
                TextButton.icon(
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

/// Grille adaptative : 1 colonne sur mobile, 2 sur tablette, 3 sur ordinateur.
class CategoryGrid extends StatelessWidget {
  final List<QuizCategory> categories;
  final void Function(QuizCategory) onTap;
  const CategoryGrid({super.key, required this.categories, required this.onTap});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= 840 ? 3 : (box.maxWidth >= 520 ? 2 : 1);
        const gap = 12.0;
        final w = (box.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final c in categories) SizedBox(width: w, child: CategoryCard(category: c, onTap: () => onTap(c))),
        ]);
      });
}

class CategoryCard extends StatelessWidget {
  final QuizCategory category;
  final VoidCallback onTap;
  const CategoryCard({super.key, required this.category, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cat = category;
    return Panel(
      onTap: onTap,
      child: Row(children: [
        CategoryIcon(cat.icon),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(cat.name, style: context.text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 3),
            Text(
              cat.questionCount == 0
                  ? 'Pas encore de questions'
                  : '${plural(cat.questionCount, 'question')}, ${plural(cat.playableLevels, 'niveau')}',
              style: TextStyle(color: c.muted, fontSize: 13),
            ),
          ]),
        ),
        const SizedBox(width: 8),
        if (cat.best > 0)
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(formatPoints(cat.best),
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: c.ink, fontFeatures: tabular)),
            Text('record', style: TextStyle(color: c.muted, fontSize: 12)),
          ])
        else
          Icon(Icons.chevron_right_rounded, color: c.muted),
      ]),
    );
  }
}
