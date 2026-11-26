import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../format.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'questions_page.dart';

/// Administration : créer, renommer, supprimer les catégories et accéder à leurs questions.
class AdminCategoriesPage extends StatefulWidget {
  const AdminCategoriesPage({super.key});
  @override
  State<AdminCategoriesPage> createState() => _AdminCategoriesPageState();
}

class _AdminCategoriesPageState extends State<AdminCategoriesPage> {
  List<QuizCategory> _cats = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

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

  Future<void> _edit([QuizCategory? cat]) async {
    final saved = await showDialog<bool>(context: context, builder: (_) => _CategoryDialog(category: cat));
    if (saved == true) {
      if (mounted) snack(context, cat == null ? 'Catégorie créée.' : 'Catégorie modifiée.');
      _load();
    }
  }

  Future<void> _delete(QuizCategory cat) async {
    final ok = await confirm(
      context,
      title: 'Supprimer « ${cat.name} » ?',
      message: 'Ses ${plural(cat.questionCount, 'question')} et tous les scores associés seront définitivement supprimés.',
      action: 'Supprimer',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<Session>().api.deleteCategory(cat.id);
      if (mounted) snack(context, 'Catégorie supprimée.');
      _load();
    } catch (e) {
      if (mounted) snack(context, errorText(e));
    }
  }

  Future<void> _questions(QuizCategory cat) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => QuestionsPage(category: cat)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget body;
    if (_loading) {
      body = const LoadingView();
    } else if (_error != null) {
      body = ErrorView(_error!, onRetry: _load);
    } else if (_cats.isEmpty) {
      body = EmptyView(
        icon: Icons.grid_view_rounded,
        title: 'Aucune catégorie',
        message: 'Crée une catégorie, puis ajoute-lui des questions.',
        action: 'Nouvelle catégorie',
        onAction: () => _edit(),
      );
    } else {
      body = ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 96), children: [
        Constrained(
          maxWidth: 720,
          child: Column(children: [
            for (final cat in _cats)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(
                  onTap: () => _questions(cat),
                  padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                  child: Row(children: [
                    CategoryIcon(cat.icon, size: 44, seed: cat.id),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(cat.name, style: context.text.titleMedium),
                        Text(
                          cat.levels.map((l) => 'niv. ${l.level} : ${l.totalQuestions}').join(', '),
                          style: TextStyle(color: c.muted, fontSize: 13),
                        ),
                      ]),
                    ),
                    IconButton(tooltip: 'Modifier', onPressed: () => _edit(cat), icon: const Icon(Icons.edit_outlined)),
                    IconButton(
                      tooltip: 'Supprimer',
                      onPressed: () => _delete(cat),
                      icon: Icon(Icons.delete_outline_rounded, color: c.danger),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      ]);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Gérer les catégories')),
      body: body,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nouvelle catégorie'),
      ),
    );
  }
}

class _CategoryDialog extends StatefulWidget {
  final QuizCategory? category;
  const _CategoryDialog({this.category});
  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.category?.name ?? '');
  late final _icon = TextEditingController(text: widget.category?.icon ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _icon.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final api = context.read<Session>().api;
    final name = _name.text.trim();
    final icon = _icon.text.trim().isEmpty ? '📚' : _icon.text.trim();
    try {
      if (widget.category == null) {
        await api.createCategory(name, icon);
      } else {
        await api.updateCategory(widget.category!.id, name, icon);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.category == null ? 'Nouvelle catégorie' : 'Modifier la catégorie'),
        content: SizedBox(
          width: 380,
          child: Form(
            key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextFormField(
                controller: _name,
                autofocus: true,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Nom'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Le nom est obligatoire.' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _icon,
                maxLength: 16,
                decoration: const InputDecoration(labelText: 'Icône (un emoji)', hintText: '🌍'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: context.colors.danger)),
              ],
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Annuler')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: _busy ? null : _save,
            child: Text(widget.category == null ? 'Créer' : 'Enregistrer'),
          ),
        ],
      );
}
