import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'question_edit_page.dart';

/// Administration : banque de questions d'une catégorie.
class QuestionsPage extends StatefulWidget {
  final QuizCategory category;
  const QuestionsPage({super.key, required this.category});
  @override
  State<QuestionsPage> createState() => _QuestionsPageState();
}

class _QuestionsPageState extends State<QuestionsPage> {
  List<Question> _qs = [];
  bool _loading = true;
  String? _error;
  int? _levelFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await context.read<Session>().api.questionsOf(widget.category.id);
      if (!mounted) return;
      setState(() {
        _qs = list;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorText(e);
        _loading = false;
      });
    }
  }

  Future<void> _edit([Question? q]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => QuestionEditPage(categoryId: widget.category.id, question: q)),
    );
    if (saved == true) {
      if (mounted) snack(context, q == null ? 'Question ajoutée.' : 'Question modifiée.');
      _load();
    }
  }

  Future<void> _delete(Question q) async {
    final ok = await confirm(
      context,
      title: 'Supprimer cette question ?',
      message: '« ${q.text} »\n\nElle disparaîtra aussi des corrections des parties déjà jouées.',
      action: 'Supprimer',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<Session>().api.deleteQuestion(q.id);
      if (mounted) snack(context, 'Question supprimée.');
      _load();
    } catch (e) {
      if (mounted) snack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = _levelFilter == null ? _qs : _qs.where((q) => q.level == _levelFilter).toList();
    Widget body;
    if (_loading) {
      body = const LoadingView();
    } else if (_error != null) {
      body = ErrorView(_error!, onRetry: _load);
    } else {
      body = ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 96), children: [
        Constrained(
          maxWidth: 800,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(
                label: Text('Toutes (${_qs.length})'),
                selected: _levelFilter == null,
                onSelected: (_) => setState(() => _levelFilter = null),
              ),
              for (final l in [1, 2, 3])
                ChoiceChip(
                  label: Text('Niveau $l (${_qs.where((q) => q.level == l).length})'),
                  selected: _levelFilter == l,
                  onSelected: (_) => setState(() => _levelFilter = l),
                ),
            ]),
            const SizedBox(height: 16),
            if (shown.isEmpty)
              EmptyView(
                icon: Icons.quiz_outlined,
                title: 'Aucune question',
                message: 'Ajoute des questions pour rendre ce niveau jouable.',
                action: 'Ajouter une question',
                onAction: () => _edit(),
              )
            else
              for (final q in shown)
                Padding(padding: const EdgeInsets.only(bottom: 10), child: _QuestionCard(q: q, onEdit: () => _edit(q), onDelete: () => _delete(q))),
          ]),
        ),
      ]);
    }
    return Scaffold(
      appBar: AppBar(title: Text('${widget.category.icon} ${widget.category.name}')),
      body: body,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Ajouter une question'),
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  final Question q;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _QuestionCard({required this.q, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      onTap: onEdit,
      padding: const EdgeInsets.fromLTRB(16, 14, 4, 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            LevelBadge(q.level),
            const SizedBox(height: 8),
            Text(q.text, style: context.text.titleMedium),
            const SizedBox(height: 4),
            Text('Bonne réponse : ${q.options[q.correctIndex]}', style: TextStyle(color: c.success, fontSize: 13, fontWeight: FontWeight.w600)),
          ]),
        ),
        IconButton(tooltip: 'Supprimer', onPressed: onDelete, icon: Icon(Icons.delete_outline_rounded, color: c.danger)),
      ]),
    );
  }
}
