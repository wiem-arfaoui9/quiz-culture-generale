import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets.dart';

/// Mise en page commune connexion / inscription.
/// Grand écran : panneau de marque à gauche, formulaire à droite. Mobile : bandeau puis formulaire.
class AuthLayout extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget form;
  const AuthLayout({super.key, required this.title, required this.subtitle, required this.form});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final formColumn = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(title, style: context.text.headlineMedium),
      const SizedBox(height: 6),
      Text(subtitle, style: TextStyle(color: c.muted, fontSize: 15)),
      const SizedBox(height: 28),
      form,
    ]);

    return Scaffold(
      body: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 880;
        if (wide) {
          return Row(children: [
            Expanded(flex: 5, child: _BrandPanel(height: box.maxHeight)),
            Expanded(
              flex: 6,
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(48),
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 400), child: formColumn),
                ),
              ),
            ),
          ]);
        }
        return SingleChildScrollView(
          child: Column(children: [
            const _BrandPanel(),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
              child: Constrained(maxWidth: 440, child: formColumn),
            ),
          ]),
        );
      }),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  final double? height;
  const _BrandPanel({this.height});

  @override
  Widget build(BuildContext context) {
    final big = height != null;
    return Container(
      width: double.infinity,
      height: height,
      color: context.colors.stage,
      padding: EdgeInsets.fromLTRB(big ? 56 : 24, MediaQuery.of(context).padding.top + (big ? 56 : 28), big ? 56 : 24, big ? 56 : 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: big ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
        children: [
          Row(children: [
            BrandMark(size: big ? 44 : 36, onDark: true),
            const SizedBox(width: 12),
            const Text('QuizMaster', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          ]),
          if (big)
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text(
                'Quatre réponses.\nUne seule est juste.\nLe chrono tourne.',
                style: TextStyle(color: Colors.white, fontSize: 40, height: 1.15, fontWeight: FontWeight.w800, letterSpacing: -1.2),
              ),
              const SizedBox(height: 20),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Text(
                  'Choisis une catégorie, grimpe les trois niveaux et compare ton score à celui des autres joueurs.',
                  style: TextStyle(color: Colors.white.withAlpha(200), fontSize: 16, height: 1.5),
                ),
              ),
            ]),
          if (big) const SizedBox.shrink(),
        ],
      ),
    );
  }
}

/// Message d'erreur ou d'information sous un formulaire.
class FormMessage extends StatelessWidget {
  final String text;
  final bool error;
  const FormMessage(this.text, {super.key, this.error = true});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: error ? c.dangerSoft : c.brandSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        Icon(error ? Icons.error_outline_rounded : Icons.info_outline_rounded, size: 20, color: error ? c.danger : c.onBrandSoft),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: TextStyle(color: error ? c.danger : c.onBrandSoft, fontWeight: FontWeight.w500))),
      ]),
    );
  }
}

/// Champ mot de passe avec bouton afficher / masquer.
class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final TextInputAction action;
  final VoidCallback? onSubmitted;
  final List<String> autofill;
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.validator,
    this.action = TextInputAction.done,
    this.onSubmitted,
    this.autofill = const [AutofillHints.password],
  });

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        obscureText: _hidden,
        validator: widget.validator,
        textInputAction: widget.action,
        autofillHints: widget.autofill,
        onFieldSubmitted: (_) => widget.onSubmitted?.call(),
        decoration: InputDecoration(
          labelText: widget.label,
          prefixIcon: const Icon(Icons.lock_outline_rounded),
          suffixIcon: IconButton(
            tooltip: _hidden ? 'Afficher le mot de passe' : 'Masquer le mot de passe',
            icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
            onPressed: () => setState(() => _hidden = !_hidden),
          ),
        ),
      );
}

// Règles identiques à celles du serveur.
String? validateUsername(String? v) {
  final s = (v ?? '').trim();
  if (s.length < 3) return '3 caractères minimum.';
  if (s.length > 30) return '30 caractères maximum.';
  if (!RegExp(r'^[A-Za-z0-9_.-]+$').hasMatch(s)) return 'Lettres, chiffres, « _ », « . » et « - » uniquement.';
  return null;
}

String? validateNewPassword(String? v) {
  final s = v ?? '';
  if (s.length < 8) return '8 caractères minimum.';
  if (s.length > 72) return '72 caractères maximum.';
  if (!RegExp(r'[A-Za-z]').hasMatch(s) || !RegExp(r'\d').hasMatch(s)) return 'Au moins une lettre et un chiffre.';
  return null;
}
