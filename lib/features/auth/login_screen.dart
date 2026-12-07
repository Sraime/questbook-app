import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../app/remote_providers.dart';
import '../../design_system/components/qb_button.dart';
import '../../design_system/components/qb_card.dart';
import '../../design_system/components/qb_input.dart';
import '../../design_system/components/qb_page_background.dart';
import '../../design_system/tokens/colors.dart';
import '../../design_system/tokens/spacing.dart';
import '../../design_system/tokens/typography.dart';
import '../tables/invitation_link.dart';

/// Shown at launch when nobody is signed in, and the only way past it.
///
/// There used to be a way through without an account. It could not be kept:
/// tables are shared with other players, and answering a session means being
/// somebody the server can name.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  String? _error;
  bool _busy = false;

  Future<void> _signIn() => _attempt(
        () => ref.read(authControllerProvider.notifier).signIn(),
      );

  Future<void> _signInWithApple() => _attempt(
        () => ref.read(authControllerProvider.notifier).signInWithApple(),
      );

  /// Le formulaire du compte de démonstration remplace les boutons dans la
  /// carte, plutôt que de s'ouvrir en dialogue : cet écran est monté par
  /// `AuthGate` à la place du routeur, sans Navigator au-dessus de lui.
  bool _demo = false;

  Future<void> _signInWithDemo(String login, String password) => _attempt(
        () => ref
            .read(authControllerProvider.notifier)
            .signInWithDemo(login, password),
      );

  Future<void> _attempt(Future<String?> Function() signIn) async {
    setState(() {
      _busy = true;
      _error = null;
    });

    String? message;
    try {
      message = await signIn();
    } catch (error) {
      // The controller turns failures into messages already; this is the net
      // that keeps an unforeseen one from freezing the button for good.
      message = 'La connexion a échoué : $error';
    }

    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: QBPageBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: QBCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Centred rather than stretched: the column stretches its
                    // children, which would pull the mark out of square.
                    const Center(
                      child: Image(
                        image: AssetImage('assets/brand/logo-mark.png'),
                        width: 104,
                        height: 104,
                      ),
                    ),
                    const SizedBox(height: QBSpace.s2),
                    Text(
                      'Questbook',
                      textAlign: TextAlign.center,
                      style: QBType.game().copyWith(
                        fontWeight: QBType.weightBold,
                        fontSize: 30,
                        color: QBColors.ink900,
                      ),
                    ),
                    const SizedBox(height: QBSpace.s2),
                    // Arrive par le lien d'une invitation, le joueur doit
                    // savoir que la table l'attend de l'autre cote.
                    Text(
                      ref.watch(pendingInvitationProvider) != null
                          ? 'Connecte-toi pour rejoindre la table à laquelle '
                              'tu as été invité.'
                          : 'Connecte-toi pour retrouver tes investigateurs '
                              'sur tous tes appareils.',
                      textAlign: TextAlign.center,
                      style: QBType.body().copyWith(
                        fontSize: QBType.sm,
                        color: QBColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Le formulaire reste monte pendant l'attente : un refus
                    // doit laisser l'identifiant saisi, et le gestionnaire de
                    // mots de passe ne propose d'enregistrer que ce qui a
                    // ouvert une session, quand l'ecran s'en va.
                    if (_demo)
                      _DemoForm(
                        busy: _busy,
                        onSubmit: _signInWithDemo,
                        onCancel: () => setState(() {
                          _demo = false;
                          _error = null;
                        }),
                      )
                    else if (_busy)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else ...[
                      QBButton(
                        label: 'Se connecter avec Google',
                        expand: true,
                        iconLeft: const Icon(
                          LucideIcons.logIn,
                          size: 18,
                          color: QBColors.ink900,
                        ),
                        onPressed: _signIn,
                      ),
                      // Sur iOS seulement : Apple l'exige sur son store, et
                      // sur Android le paquet passerait par un detour
                      // navigateur pour un besoin qui n'y existe pas.
                      //
                      // C'est le bouton fourni par le paquet, et non un
                      // QBButton habille en noir : Apple impose son logo, son
                      // libelle et un encombrement au moins egal aux autres
                      // boutons de connexion, et un bouton maison qui derive
                      // est un motif de rejet.
                      if (defaultTargetPlatform == TargetPlatform.iOS) ...[
                        const SizedBox(height: QBSpace.s3),
                        SignInWithAppleButton(
                          text: 'Se connecter avec Apple',
                          height: 48,
                          borderRadius:
                              const BorderRadius.all(Radius.circular(QBRadius.md)),
                          onPressed: _signInWithApple,
                        ),
                      ],
                      // Pour les relecteurs des stores, que Google empeche de
                      // se connecter depuis leurs locaux. Volontairement
                      // discret : un joueur n'a rien a y faire, et aucun
                      // compte ne s'y cree.
                      const SizedBox(height: QBSpace.s2),
                      Center(
                        child: TextButton(
                          onPressed: () => setState(() {
                            _demo = true;
                            _error = null;
                          }),
                          style: TextButton.styleFrom(
                            foregroundColor: QBColors.textMuted,
                          ),
                          child: Text(
                            'Compte de démonstration',
                            style: QBType.body().copyWith(
                              fontSize: QBType.xs,
                              color: QBColors.textMuted,
                              decoration: TextDecoration.underline,
                              decorationColor: QBColors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (_error case final message?) ...[
                      const SizedBox(height: QBSpace.s3),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: QBType.body().copyWith(
                          fontSize: QBType.xs,
                          color: QBColors.semanticDanger,
                        ),
                      ),
                    ],
                    const SizedBox(height: QBSpace.s3),
                    Text(
                      'Une fois connecté, tes investigateurs et tes tables '
                      'restent consultables sans réseau.',
                      textAlign: TextAlign.center,
                      style: QBType.body().copyWith(
                        fontSize: QBType.xs,
                        color: QBColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// L'identifiant et le mot de passe d'un compte de démonstration, à la place
/// des boutons de connexion.
class _DemoForm extends StatefulWidget {
  const _DemoForm({
    required this.busy,
    required this.onSubmit,
    required this.onCancel,
  });

  final bool busy;
  final void Function(String login, String password) onSubmit;
  final VoidCallback onCancel;

  @override
  State<_DemoForm> createState() => _DemoFormState();
}

class _DemoFormState extends State<_DemoForm> {
  final _login = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    final login = _login.text.trim();
    final password = _password.text;
    if (widget.busy || login.isEmpty || password.isEmpty) return;
    widget.onSubmit(login, password);
  }

  @override
  Widget build(BuildContext context) {
    return AutofillGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Réservé aux comptes fournis par l’équipe Questbook. Pour jouer, '
            'connecte-toi avec Google ou Apple.',
            textAlign: TextAlign.center,
            style: QBType.body().copyWith(
              fontSize: QBType.xs,
              color: QBColors.textMuted,
            ),
          ),
          const SizedBox(height: QBSpace.s4),
          QBInput(
            label: 'Identifiant',
            controller: _login,
            autocorrect: false,
            autofillHints: const [AutofillHints.username],
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: QBSpace.s3),
          QBInput(
            label: 'Mot de passe',
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: QBSpace.s5),
          if (widget.busy)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            QBButton(label: 'Se connecter', expand: true, onPressed: _submit),
          const SizedBox(height: QBSpace.s2),
          Center(
            child: TextButton(
              onPressed: widget.busy ? null : widget.onCancel,
              style: TextButton.styleFrom(foregroundColor: QBColors.textMuted),
              child: Text(
                'Retour',
                style: QBType.body().copyWith(
                  fontSize: QBType.xs,
                  color: QBColors.textMuted,
                  decoration: TextDecoration.underline,
                  decorationColor: QBColors.textMuted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}