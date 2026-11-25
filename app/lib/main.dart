import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'pages/login_page.dart';
import 'pages/splash_page.dart';
import 'session.dart';
import 'theme.dart';

final navigatorKey = GlobalKey<NavigatorState>();

void main() => runApp(
      ChangeNotifierProvider(create: (_) => Session(), child: const QuizApp()),
    );

class QuizApp extends StatefulWidget {
  const QuizApp({super.key});
  @override
  State<QuizApp> createState() => _QuizAppState();
}

class _QuizAppState extends State<QuizApp> {
  late final Session _session;
  bool _wasLoggedIn = false;

  @override
  void initState() {
    super.initState();
    _session = context.read<Session>();
    _session.addListener(_onSession);
  }

  @override
  void dispose() {
    _session.removeListener(_onSession);
    super.dispose();
  }

  /// Déconnexion (volontaire ou session expirée) : retour à l'écran de connexion, partout dans l'app.
  void _onSession() {
    final logged = _session.isLoggedIn;
    if (_wasLoggedIn && !logged) {
      navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => LoginPage(expired: _session.expired)),
        (_) => false,
      );
    }
    _wasLoggedIn = logged;
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'QuizMaster',
        navigatorKey: navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: ThemeMode.system,
        home: const SplashPage(),
      );
}
