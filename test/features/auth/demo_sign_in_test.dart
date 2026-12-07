import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:questbook/app/auth_gate.dart';
import 'package:questbook/app/remote_providers.dart';
import 'package:questbook/data/auth/auth_repository.dart';
import 'package:questbook/data/remote/auth_tokens.dart';
import 'package:questbook/features/auth/login_screen.dart';

/// Les relecteurs des stores ne peuvent pas se connecter avec Google depuis
/// leurs locaux : un compte de demonstration leur ouvre la porte, depuis un
/// lien discret sous les boutons habituels.
class _DemoAuthRepository implements AuthRepository {
  final attempts = <(String, String)>[];

  @override
  Future<AuthUser> signInWithDemo(String login, String password) async {
    attempts.add((login, password));
    throw const AuthFailure('Identifiant ou mot de passe incorrect.');
  }

  @override
  Future<AuthUser> signInWithGoogle() async => throw UnimplementedError();

  @override
  Future<AuthUser> signInWithApple() async => throw UnimplementedError();

  @override
  Future<AuthUser?> restoreSession() async => null;

  @override
  Future<AuthUser> rename(String displayName) async =>
      throw UnimplementedError();

  @override
  Future<void> deleteAccount() async {}

  @override
  Future<AuthUser> acceptTerms() async => throw UnimplementedError();

  @override
  Future<void> signOut() async {}
}

void main() {
  /// Monte l'ecran comme `AuthGate` le fait : dans le `builder` de l'app, a la
  /// place du routeur, avec pour seul Navigator celui de `GateScreen`. Un
  /// `home:` en aurait fourni un autre, et cache qu'un champ de texte n'avait
  /// pas d'Overlay.
  Future<_DemoAuthRepository> pumpLogin(WidgetTester tester) async {
    final repository = _DemoAuthRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          locale: const Locale('fr'),
          builder: (_, _) => const GateScreen(child: LoginScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  testWidgets('le compte de démonstration se connecte avec ses identifiants',
      (tester) async {
    final repository = await pumpLogin(tester);

    await tester.tap(find.text('Compte de démonstration'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.first, ' questbook-demo ');
    await tester.enterText(fields.last, 'un-mot-de-passe');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();

    expect(repository.attempts, [('questbook-demo', 'un-mot-de-passe')]);
    expect(find.text('Identifiant ou mot de passe incorrect.'), findsOneWidget);
    // Le formulaire est reste : l'identifiant n'est pas a retaper.
    expect(find.text(' questbook-demo '), findsOneWidget);
  });

  testWidgets('le mot de passe ne s’affiche pas', (tester) async {
    await pumpLogin(tester);

    await tester.tap(find.text('Compte de démonstration'));
    await tester.pumpAndSettle();

    final fields = tester.widgetList<TextField>(find.byType(TextField));
    expect(fields.map((field) => field.obscureText), [false, true]);
  });

  testWidgets('un formulaire vide ne tente rien, et Retour ramène aux boutons',
      (tester) async {
    final repository = await pumpLogin(tester);

    await tester.tap(find.text('Compte de démonstration'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
    expect(repository.attempts, isEmpty);

    await tester.ensureVisible(find.text('Retour'));
    await tester.tap(find.text('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Se connecter avec Google'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });
}
