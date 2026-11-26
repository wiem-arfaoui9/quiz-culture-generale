import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets.dart';

/// Mise en page commune connexion / inscription.
/// Mobile : logo, illustration, accroche puis formulaire. Grand écran : accroche à gauche, formulaire à droite.
class AuthLayout extends StatelessWidget {
  final Widget headline;
  final String subtitle;
  final Widget form;
  final bool illustration;
  const AuthLayout({
    super.key,
    required this.headline,
    required this.subtitle,
    required this.form,
    this.illustration = true,
  });

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    final intro = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      headline,
      const SizedBox(height: 12),
      Text(subtitle, style: TextStyle(color: context.colors.muted, fontSize: 16, height: 1.45)),
    ]);

    return Scaffold(
      backgroundColor: Palette.night,
      body: AppBackground(
        child: SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth >= 880;
            final back = canPop
                ? Align(
                    alignment: Alignment.topLeft,
                    child: IconButton(
                      tooltip: 'Retour',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                  )
                : const SizedBox.shrink();

            if (wide) {
              return Stack(children: [
                Row(children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(56),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Wordmark(size: 30),
                        const SizedBox(height: 40),
                        if (illustration) ...[const TrophyIllustration(size: 240), const SizedBox(height: 32)],
                        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: intro),
                      ]),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(40),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: Panel(padding: const EdgeInsets.all(28), radius: 28, child: form),
                        ),
                      ),
                    ),
                  ),
                ]),
                back,
              ]);
            }

            return Stack(children: [
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
                child: Constrained(
                  maxWidth: 460,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Center(child: Wordmark(size: 28)),
                    SizedBox(height: illustration ? 12 : 32),
                    if (illustration) ...[
                      Center(child: TrophyIllustration(size: box.maxHeight < 700 ? 150 : 190)),
                      const SizedBox(height: 8),
                    ],
                    intro,
                    const SizedBox(height: 28),
                    form,
                  ]),
                ),
              ),
              back,
            ]);
          }),
        ),
      ),
    );
  }
}

/// Accroche en trois lignes, la dernière en doré.
class Tagline extends StatelessWidget {
  final List<String> white;
  final String gold;
  final double size;
  const Tagline({super.key, required this.white, required this.gold, this.size = 34});

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(children: [
          for (final line in white) TextSpan(text: '$line\n'),
          TextSpan(text: gold, style: const TextStyle(color: Palette.gold)),
        ]),
        style: TextStyle(color: Colors.white, fontSize: size, height: 1.15, fontWeight: FontWeight.w800, letterSpacing: -0.8),
      );
}

/// Illustration : coupe dorée, fiche de réponses cochées et étoiles. Apparition unique à l'ouverture.
class TrophyIllustration extends StatelessWidget {
  final double size;
  const TrophyIllustration({super.key, this.size = 190});

  @override
  Widget build(BuildContext context) {
    final w = size * 1.45;
    final art = SizedBox(
      width: w,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        // nuage violet sous la coupe
        Positioned(
          left: w * 0.08,
          right: w * 0.12,
          bottom: 0,
          height: size * 0.32,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size),
              gradient: const LinearGradient(colors: [Color(0xFF3B2E9E), Color(0xFF5B3FD6)]),
              boxShadow: const [BoxShadow(color: Color(0x665B3FD6), blurRadius: 30)],
            ),
          ),
        ),
        // fiche de réponses
        Positioned(
          right: w * 0.04,
          top: size * 0.30,
          child: Transform.rotate(
            angle: 0.16,
            child: Container(
              width: size * 0.52,
              height: size * 0.58,
              padding: EdgeInsets.all(size * 0.06),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size * 0.08),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFF1EFFF), Color(0xFFC9C3FF)],
                ),
                boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 8))],
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                for (var i = 0; i < 3; i++)
                  Row(children: [
                    Icon(Icons.check_rounded, color: const Color(0xFF4F7CFF), size: size * 0.09),
                    SizedBox(width: size * 0.03),
                    Expanded(
                      child: Container(
                        height: size * 0.035,
                        decoration: BoxDecoration(color: const Color(0xFF8C9BFF), borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                  ]),
              ]),
            ),
          ),
        ),
        // coupe
        Positioned(
          left: w * 0.20,
          top: 0,
          child: ShaderMask(
            shaderCallback: (r) => Palette.goldGradient.createShader(r),
            blendMode: BlendMode.srcIn,
            child: Icon(Icons.emoji_events_rounded, size: size * 0.82, color: Colors.white),
          ),
        ),
        Positioned(left: w * 0.06, top: size * 0.22, child: Icon(Icons.star_rounded, color: Palette.gold, size: size * 0.16)),
        Positioned(left: w * 0.20, top: size * 0.02, child: Icon(Icons.star_rounded, color: Palette.gold, size: size * 0.09)),
        Positioned(right: w * 0.18, top: size * 0.06, child: Icon(Icons.star_rounded, color: Palette.gold, size: size * 0.11)),
      ]),
    );

    if (reduceMotion(context)) return ExcludeSemantics(child: art);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutBack,
        builder: (context, t, child) => Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.scale(scale: 0.85 + 0.15 * t, child: child),
        ),
        child: art,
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
