import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:questbook/app/remote_providers.dart';
import 'package:questbook/data/auth/auth_repository.dart';
import 'package:questbook/data/remote/auth_tokens.dart';

/// Signing in used to report only the failures the repository had foreseen.
/// Anything else — a platform channel giving way, typically the iOS keychain
/// refusing to store the token pair — escaped `signIn()` into the caller's
/// `await`, so the sign-in screen never cleared its spinner and the cause was
/// readable nowhere. These tests guard that no failure can stay invisible.
class _FailingAuthRepository implements AuthRepository {
  _FailingAuthRepository(this.failure);

  final Object failure;

  @override
  Future<AuthUser> signInWithGoogle() async => throw failure;

  @override
  Future<AuthUser> signInWithApple() async => throw failure;

  @override
  Future<AuthUser> signInWithDemo(String login, String password) async =>
      throw failure;

  @override
  Future<AuthUser?> restoreSession() async => null;

  @override
  Future<AuthUser> rename(String displayName) async => throw failure;

  @override
  Future<void> deleteAccount() async => throw failure;

  @override
  Future<AuthUser> acceptTerms() async => throw UnimplementedError();

  @override
  Future<void> signOut() async {}
}

void main() {
  Future<String?> signInWith(Object failure, {bool apple = false}) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider
          .overrideWithValue(_FailingAuthRepository(failure)),
    ]);
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    final controller = container.read(authControllerProvider.notifier);
    return apple ? controller.signInWithApple() : controller.signIn();
  }

  test('an unexpected platform failure is reported instead of thrown',
      () async {
    final message = await signInWith(
      PlatformException(code: 'keychain error', message: 'OSStatus -34018'),
    );

    expect(message, isNotNull);
    expect(message, contains('keychain error'));
  });

  test('an anticipated failure keeps its own wording', () async {
    final message = await signInWith(
      const AuthFailure('Configuration Google invalide pour cette application.'),
    );

    expect(message, 'Configuration Google invalide pour cette application.');
  });

  test('a cancellation stays silent', () async {
    final message = await signInWith(
      const AuthFailure('Connexion annulée.', isCancellation: true),
    );

    expect(message, isNull);
  });

  test('the Apple door hangs from the same net', () async {
    // Les deux fournisseurs partagent `_signIn` : ce test tient que la
    // seconde porte ne puisse pas repartir sans filet le jour ou l'une des
    // deux est retouchee.
    final unexpected = await signInWith(
      PlatformException(code: 'keychain error', message: 'OSStatus -34018'),
      apple: true,
    );
    expect(unexpected, contains('keychain error'));

    final cancelled = await signInWith(
      const AuthFailure('Connexion annulée.', isCancellation: true),
      apple: true,
    );
    expect(cancelled, isNull);
  });

  test('signing in never passes through a loading state', () async {
    // `AuthGate` montrerait l'ecran d'attente a la place de l'ecran de
    // connexion, qui reviendrait neuf : sans le message d'echec, et sans ce
    // que le joueur avait saisi.
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(
        _FailingAuthRepository(
          const AuthFailure('Identifiant ou mot de passe incorrect.'),
        ),
      ),
    ]);
    addTearDown(container.dispose);
    await container.read(authControllerProvider.future);

    final states = <AsyncValue<AuthUser?>>[];
    container.listen(authControllerProvider, (_, next) => states.add(next));

    final message = await container
        .read(authControllerProvider.notifier)
        .signInWithDemo('questbook-demo', 'mauvais');

    expect(message, 'Identifiant ou mot de passe incorrect.');
    expect(states.where((state) => state.isLoading), isEmpty);
  });

  test('the session is left signed out after a failure', () async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(
        _FailingAuthRepository(Exception('boom')),
      ),
    ]);
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    await container.read(authControllerProvider.notifier).signIn();

    expect(container.read(authControllerProvider).value, isNull);
  });
}
