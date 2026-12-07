import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:questbook/app/auth_gate.dart';
import 'package:questbook/app/providers.dart';
import 'package:questbook/app/remote_providers.dart';
import 'package:questbook/data/auth/auth_repository.dart';
import 'package:questbook/data/local/database.dart';
import 'package:questbook/data/remote/api_exception.dart';
import 'package:questbook/data/remote/auth_tokens.dart';

/// Un compte neuf joue sous le nom que son fournisseur transmet, souvent son
/// vrai nom, tant qu'on ne lui demande rien. Ces tests tiennent la question :
/// posee apres l'accord, une seule fois, et sans jamais barrer un compte
/// qu'un serveur plus ancien ne marque pas.
class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository(this._user, {this.failure});

  AuthUser? _user;
  final Object? failure;
  final renamedTo = <String>[];

  @override
  Future<AuthUser?> restoreSession() async => _user;

  @override
  Future<AuthUser> rename(String displayName) async {
    renamedTo.add(displayName);
    if (failure case final error?) throw error;
    _user = AuthUser(
      id: _user!.id,
      email: _user!.email,
      displayName: displayName,
      termsAcceptedAt: _user!.termsAcceptedAt,
    );
    return _user!;
  }

  @override
  Future<AuthUser> acceptTerms() async => throw UnimplementedError();

  @override
  Future<AuthUser> signInWithGoogle() async => throw UnimplementedError();

  @override
  Future<AuthUser> signInWithApple() async => throw UnimplementedError();

  @override
  Future<AuthUser> signInWithDemo(String login, String password) async =>
      throw UnimplementedError();

  @override
  Future<void> deleteAccount() async => throw UnimplementedError();

  @override
  Future<void> signOut() async {
    _user = null;
  }
}

void main() {
  late AppDatabase database;

  setUp(() => database = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => database.close());

  AuthUser account({
    DateTime? accepted,
    bool needsName = true,
    String? name = 'Dora Martin',
  }) =>
      AuthUser(
        id: 'u-1',
        email: 'dora@example.com',
        displayName: name,
        termsAcceptedAt: accepted ?? DateTime.utc(2026, 11, 29),
        needsDisplayName: needsName,
      );

  Future<_FakeAuthRepository> pumpGate(
    WidgetTester tester, {
    required AuthUser user,
    Object? failure,
  }) async {
    final repository = _FakeAuthRepository(user, failure: failure);
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        appDatabaseProvider.overrideWithValue(database),
        remoteEnabledProvider.overrideWithValue(true),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authControllerProvider.future);
    container.read(authControllerProvider.notifier).state =
        AsyncValue.data(user);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          locale: Locale('fr'),
          home: AuthGate(child: Text('le reste de l’app')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  testWidgets('un compte neuf choisit son pseudo avant d’entrer',
      (tester) async {
    final repository = await pumpGate(tester, user: account());

    expect(find.text('Choisis ton pseudo'), findsOneWidget);
    expect(find.text('le reste de l’app'), findsNothing);

    await tester.enterText(find.byType(EditableText), '  Le Gardien ');
    await tester.tap(find.text('C’est parti'));
    await tester.pumpAndSettle();

    expect(repository.renamedTo, ['Le Gardien']);
    expect(find.text('le reste de l’app'), findsOneWidget);
  });

  testWidgets('le nom du compte est propose, et le garder suffit',
      (tester) async {
    final repository = await pumpGate(tester, user: account());

    expect(find.text('Dora Martin'), findsOneWidget);

    await tester.tap(find.text('C’est parti'));
    await tester.pumpAndSettle();

    // Garder le nom propose s'enregistre aussi : c'est ce qui fait que la
    // question ne revient pas.
    expect(repository.renamedTo, ['Dora Martin']);
    expect(find.text('le reste de l’app'), findsOneWidget);
  });

  testWidgets('un pseudo vide est refuse sans appeler le serveur',
      (tester) async {
    final repository = await pumpGate(tester, user: account(name: null));

    await tester.tap(find.text('C’est parti'));
    await tester.pumpAndSettle();

    expect(find.text('Choisis un pseudo.'), findsOneWidget);
    expect(repository.renamedTo, isEmpty);
  });

  testWidgets('un refus du serveur s’affiche et laisse reessayer',
      (tester) async {
    await pumpGate(
      tester,
      user: account(),
      failure: const ApiException(
        code: 'VALIDATION_ERROR',
        statusCode: 400,
        message: 'Pseudo refusé',
      ),
    );

    await tester.tap(find.text('C’est parti'));
    await tester.pumpAndSettle();

    expect(find.text('Pseudo refusé'), findsOneWidget);
    expect(find.text('C’est parti'), findsOneWidget);
  });

  testWidgets('le pseudo vient apres l’accord, jamais avant', (tester) async {
    await pumpGate(
      tester,
      user: AuthUser(
        id: 'u-1',
        email: 'dora@example.com',
        displayName: 'Dora Martin',
        needsDisplayName: true,
      ),
    );

    expect(find.text('Avant de t’asseoir'), findsOneWidget);
    expect(find.text('Choisis ton pseudo'), findsNothing);
  });

  testWidgets('un compte qui a deja son pseudo n’est pas interroge',
      (tester) async {
    await pumpGate(tester, user: account(needsName: false));

    expect(find.text('Choisis ton pseudo'), findsNothing);
    expect(find.text('le reste de l’app'), findsOneWidget);
  });

  test('un serveur qui ne connait pas la question ne barre rien', () {
    final user = AuthUser.fromJson({
      'id': 'u-1',
      'email': 'dora@example.com',
      'displayName': 'Dora',
      'termsAcceptedAt': '2026-11-29T00:00:00.000Z',
    });

    expect(user.needsDisplayName, isFalse);
  });
}
