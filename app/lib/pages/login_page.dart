import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../session.dart';
import '../widgets.dart';
import 'auth_layout.dart';
import 'home_shell.dart';
import 'register_page.dart';

class LoginPage extends StatefulWidget {
  final bool expired;
  const LoginPage({super.key, this.expired = false});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<Session>().login(_user.text.trim(), _pass.text);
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
        title: 'Connexion',
        subtitle: 'Reprends là où tu t’es arrêté.',
        form: Form(
          key: _form,
          child: AutofillGroup(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (widget.expired && _error == null) ...[
                const FormMessage('Ta session a expiré. Reconnecte-toi pour continuer.', error: false),
                const SizedBox(height: 16),
              ],
              TextFormField(
                controller: _user,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                validator: (v) => (v ?? '').trim().isEmpty ? "Saisis ton nom d'utilisateur." : null,
                decoration: const InputDecoration(labelText: "Nom d'utilisateur", prefixIcon: Icon(Icons.person_outline_rounded)),
              ),
              const SizedBox(height: 14),
              PasswordField(
                controller: _pass,
                label: 'Mot de passe',
                validator: (v) => (v ?? '').isEmpty ? 'Saisis ton mot de passe.' : null,
                onSubmitted: _login,
              ),
              if (_error != null) ...[const SizedBox(height: 16), FormMessage(_error!)],
              const SizedBox(height: 22),
              BusyButton(label: 'Se connecter', busy: _busy, onPressed: _login),
              const SizedBox(height: 18),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Text('Pas encore de compte ?'),
                TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterPage())),
                  child: const Text('Créer un compte'),
                ),
              ]),
            ]),
          ),
        ),
      );
}
