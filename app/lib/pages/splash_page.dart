import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home_shell.dart';
import 'login_page.dart';

/// Écran de démarrage : reprend la session enregistrée, puis ouvre l'accueil ou la connexion.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    if (_offline) setState(() => _offline = false);
    final session = context.read<Session>();
    final minDelay = Future<void>.delayed(const Duration(milliseconds: 600)); // le logo reste lisible
    final result = await session.restore();
    await minDelay;
    if (!mounted) return;
    if (result == RestoreResult.offline) {
      setState(() => _offline = true);
      return;
    }
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (_, __, ___) => result == RestoreResult.loggedIn ? const HomeShell() : const LoginPage(),
      transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.night,
      body: AppBackground(
        child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const BrandMark(size: 96),
              const SizedBox(height: 22),
              const Wordmark(size: 34, showMark: false),
              const SizedBox(height: 8),
              Text('Teste ta culture générale', style: TextStyle(color: context.colors.muted, fontSize: 15)),
              const SizedBox(height: 40),
              if (!_offline)
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(strokeWidth: 3, color: Palette.gold),
                )
              else ...[
                Text(
                  "Impossible de joindre le serveur. Vérifie que l'API est lancée.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withAlpha(220)),
                ),
                const SizedBox(height: 16),
                GradientButton(label: 'Réessayer', icon: Icons.refresh_rounded, gold: true, expand: false, onPressed: _start),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () async {
                    await context.read<Session>().logout();
                    if (!context.mounted) return;
                    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LoginPage()));
                  },
                  child: Text('Se déconnecter', style: TextStyle(color: Colors.white.withAlpha(200))),
                ),
              ],
            ]),
          ),
        ),
      ),
      ),
    );
  }
}
