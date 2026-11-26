import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'auth_layout.dart';
import 'home_shell.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _form = GlobalKey<FormState>();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<Session>().register(_user.text.trim(), _pass.text);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const HomeShell()), (_) => false);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthLayout(
        illustration: false,
        headline: const Tagline(white: ['Crée ton compte.'], gold: 'Prêt à jouer ?'),
        subtitle: 'Ton score, ton historique et ta place au classement seront enregistrés.',
        form: Form(
          key: _form,
          child: AutofillGroup(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextFormField(
                controller: _user,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newUsername],
                validator: validateUsername,
                decoration: const InputDecoration(
                  labelText: "Nom d'utilisateur",
                  helperText: 'Visible dans le classement.',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
              ),
              const SizedBox(height: 14),
              PasswordField(
                controller: _pass,
                label: 'Mot de passe',
                validator: validateNewPassword,
                action: TextInputAction.next,
                autofill: const [AutofillHints.newPassword],
              ),
              const SizedBox(height: 14),
              PasswordField(
                controller: _confirm,
                label: 'Confirme le mot de passe',
                validator: (v) => v != _pass.text ? 'Les deux mots de passe ne correspondent pas.' : null,
                autofill: const [AutofillHints.newPassword],
                onSubmitted: _register,
              ),
              const SizedBox(height: 8),
              Text('8 caractères minimum, avec au moins une lettre et un chiffre.',
                  style: TextStyle(color: context.colors.muted, fontSize: 13)),
              if (_error != null) ...[const SizedBox(height: 16), FormMessage(_error!)],
              const SizedBox(height: 22),
              BusyButton(label: 'Créer mon compte', icon: Icons.person_add_alt_1_rounded, busy: _busy, onPressed: _register),
              const SizedBox(height: 12),
              TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text("J'ai déjà un compte")),
            ]),
          ),
        ),
      );
}
