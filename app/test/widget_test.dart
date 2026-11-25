import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizmaster/pages/login_page.dart';
import 'package:quizmaster/session.dart';
import 'package:quizmaster/theme.dart';

void main() {
  testWidgets("l'écran de connexion s'affiche et valide les champs", (tester) async {
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => Session(),
      child: MaterialApp(theme: buildTheme(Brightness.light), home: const LoginPage()),
    ));
    expect(find.text('Connexion'), findsOneWidget);
    await tester.ensureVisible(find.text('Se connecter'));
    await tester.tap(find.text('Se connecter'));
    await tester.pump();
    expect(find.text("Saisis ton nom d'utilisateur."), findsOneWidget);
    expect(find.text('Saisis ton mot de passe.'), findsOneWidget);
  });
}
