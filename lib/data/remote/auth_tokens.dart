/// The token pair issued by `POST /api/v1/auth/google` and rotated by
/// `POST /api/v1/auth/refresh`.
class AuthTokens {
  const AuthTokens({required this.accessToken, required this.refreshToken});

  final String accessToken;
  final String refreshToken;
}

/// The authenticated account, as returned alongside the tokens.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    this.displayName,
    this.pictureUrl,
    this.termsAcceptedAt,
    this.legalChanges = const {},
    this.needsDisplayName = false,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        id: json['id'] as String,
        email: json['email'] as String?,
        displayName: json['displayName'] as String?,
        pictureUrl: json['pictureUrl'] as String?,
        termsAcceptedAt: switch (json['termsAcceptedAt']) {
          final String at => DateTime.parse(at),
          _ => null,
        },
        legalChanges: {
          for (final wire in json['legalChanges'] as List? ?? const [])
            ?LegalDocument.fromWire(wire),
        },
        needsDisplayName: json['needsDisplayName'] == true,
      );

  final String id;

  /// Null for an Apple account that kept its address to itself.
  final String? email;
  final String? displayName;
  final String? pictureUrl;

  /// Quand ce compte a accepté les conditions d'utilisation, nul tant qu'il
  /// ne l'a pas fait. Arrive avec le profil à chaque connexion et à chaque
  /// rafraîchissement, ce qui évite un appel de plus au démarrage.
  final DateTime? termsAcceptedAt;

  /// L'app barre son premier écran là-dessus. Un compte hors ligne n'existe
  /// pas ici : sans compte, il n'y a rien à faire accepter.
  bool get hasAcceptedTerms => termsAcceptedAt != null;

  /// Les textes qui ont changé depuis le dernier accord du compte : le
  /// serveur remet alors [termsAcceptedAt] à nul, et l'écran de consentement
  /// dit ce qu'il redemande. Vide pour un compte qui n'a encore rien
  /// accepté.
  final Set<LegalDocument> legalChanges;

  /// Vrai pour un compte neuf qui n'a pas encore choisi son pseudo : l'app
  /// le lui demande juste après son accord. Faux par défaut, pour qu'un
  /// serveur qui ne connaît pas encore la question ne barre rien.
  final bool needsDisplayName;

  /// What the UI shows: the display name, falling back to the part of the
  /// email before the `@`, then to the server's own word for a nameless
  /// player.
  String get label {
    if (displayName?.trim().isNotEmpty == true) return displayName!;
    if (email case final address?) return address.split('@').first;
    return 'Joueur';
  }
}

/// Les deux textes qu'un compte accepte pour jouer.
enum LegalDocument {
  terms('terms'),
  privacy('privacy');

  const LegalDocument(this.wire);

  final String wire;

  /// `null` pour un texte que cette version ne connaît pas encore : il ne
  /// doit pas empêcher de lire les autres.
  static LegalDocument? fromWire(Object? value) {
    for (final document in values) {
      if (document.wire == value) return document;
    }
    return null;
  }
}

class AuthSession {
  const AuthSession({required this.tokens, required this.user});

  final AuthTokens tokens;
  final AuthUser user;
}
