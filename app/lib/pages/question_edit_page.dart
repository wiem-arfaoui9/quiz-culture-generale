import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'auth_layout.dart';

/// Administration : créer ou modifier une question (QCM, 4 réponses, une seule juste).
class QuestionEditPage extends StatefulWidget {
  final int categoryId;
  final Question? question; // null = nouvelle question
  const QuestionEditPage({super.key, required this.categoryId, this.question});
  @override
  State<QuestionEditPage> createState() => _QuestionEditPageState();
}

class _QuestionEditPageState extends State<QuestionEditPage> {
  final _form = GlobalKey<FormState>();
  final _text = TextEditingController();
  final _expl = TextEditingController();
  final _opts = List.generate(4, (_) => TextEditingController());
  int _correct = 0;
  int _level = 1;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final q = widget.question;
    if (q != null) {
      _text.text = q.text;
      _expl.text = q.explanation;
      for (var i = 0; i < 4; i++) {
        _opts[i].text = q.options[i];
      }
      _correct = q.correctIndex;
      _level = q.level;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _expl.dispose();
    for (final c in _opts) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final options = _opts.map((c) => c.text.trim()).toList();
    if (options.map((o) => o.toLowerCase()).toSet().length != 4) {
      setState(() => _error = 'Les 4 réponses doivent être différentes.');
      return;
    }
    final q = Question(
      id: widget.question?.id ?? 0,
      categoryId: widget.categoryId,
      level: _level,
      text: _text.text.trim(),
      options: options,
      correctIndex: _correct,
      explanation: _expl.text.trim(),
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<Session>().api.saveQuestion(q);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(title: Text(widget.question == null ? 'Nouvelle question' : 'Modifier la question')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
          Constrained(
            maxWidth: 720,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextFormField(
                controller: _text,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                decoration: const InputDecoration(labelText: 'Question'),
                validator: (v) => (v ?? '').trim().length < 5 ? 'La question doit faire au moins 5 caractères.' : null,
              ),
              const SizedBox(height: 12),
              Text('Réponses', style: context.text.titleMedium),
              const SizedBox(height: 4),
              Text('Coche la bonne réponse. L’ordre sera mélangé à chaque partie.', style: TextStyle(color: c.muted, fontSize: 13)),
              const SizedBox(height: 12),
              for (var i = 0; i < 4; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: IconButton(
                        tooltip: 'Marquer comme bonne réponse',
                        onPressed: () => setState(() => _correct = i),
                        icon: Icon(
                          _correct == i ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                          color: _correct == i ? c.success : c.muted,
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextFormField(
                        controller: _opts[i],
                        maxLength: 200,
                        decoration: InputDecoration(
                          labelText: 'Réponse ${'ABCD'[i]}${_correct == i ? ' (bonne réponse)' : ''}',
                          counterText: '',
                        ),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Réponse obligatoire.' : null,
                      ),
                    ),
                  ]),
                ),
              const SizedBox(height: 8),
              Text('Niveau', style: context.text.titleMedium),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (final l in [1, 2, 3])
                  ChoiceChip(
                    label: Text(['Niveau 1, facile', 'Niveau 2, moyen', 'Niveau 3, difficile'][l - 1]),
                    selected: _level == l,
                    onSelected: (_) => setState(() => _level = l),
                  ),
              ]),
              const SizedBox(height: 20),
              TextFormField(
                controller: _expl,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Explication (facultative)',
                  hintText: 'Affichée après la réponse et dans la correction.',
                ),
              ),
              if (_error != null) ...[const SizedBox(height: 8), FormMessage(_error!)],
              const SizedBox(height: 16),
              BusyButton(label: 'Enregistrer', busy: _busy, onPressed: _save),
              const SizedBox(height: 8),
              TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Annuler')),
            ]),
          ),
        ]),
      ),
    );
  }
}
