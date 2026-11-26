import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizmaster/pages/login_page.dart';
import 'package:quizmaster/session.dart';
import 'package:quizmaster/theme.dart';

Future<void> _pumpLogin(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ChangeNotifierProvider(
    create: (_) => Session(),
    child: MaterialApp(theme: buildTheme(), home: const LoginPage()),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets("connexion sur téléphone : affichage et validation des champs", (tester) async {
    await _pumpLogin(tester, const Size(390, 844));
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text('Créer un compte'), findsOneWidget);
    await tester.ensureVisible(find.text('Se connecter'));
    await tester.tap(find.text('Se connecter'));
    await tester.pump();
    expect(find.text("Saisis ton nom d'utilisateur."), findsOneWidget);
    expect(find.text('Saisis ton mot de passe.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('connexion sur petit téléphone et sur ordinateur : aucun débordement', (tester) async {
    for (final size in const [Size(320, 568), Size(1280, 800)]) {
      await _pumpLogin(tester, size);
      expect(find.text('Se connecter'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'taille $size');
    }
  });
}
