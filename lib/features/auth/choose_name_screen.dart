import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/remote_providers.dart';
import '../../data/remote/api_exception.dart';
import '../../design_system/components/qb_button.dart';
import '../../design_system/components/qb_card.dart';
import '../../design_system/components/qb_input.dart';
import '../../design_system/components/qb_page_background.dart';
import '../../design_system/tokens/colors.dart';
import '../../design_system/tokens/spacing.dart';
import '../../design_system/tokens/typography.dart';

/// Le pseudo, demandé une fois, à la création du compte.
///
/// Sans cette question, un compte neuf jouait sous le nom que son fournisseur
/// transmet — souvent le prénom et le nom réels —, et c'est ce nom que
/// lisaient les autres tables. Le champ le propose quand même : le garder est
/// un choix comme un autre, et il suffit d'un geste.
///
/// Après l'accord aux textes et pas avant, pour la raison que l'écran d'accord
/// vient de donner : ce que le joueur écrit, son pseudo compris, est lu par
/// les autres. Les comptes antérieurs à la question ne la croisent pas.
class ChooseNameScreen extends ConsumerStatefulWidget {
  const ChooseNameScreen({super.key});

  @override
  ConsumerState<ChooseNameScreen> createState() => _ChooseNameScreenState();
}

class _ChooseNameScreenState extends ConsumerState<ChooseNameScreen> {
  late final _controller = TextEditingController(
    text: ref.read(authControllerProvider).value?.displayName?.trim() ?? '',
  );
  bool _busy = false;
  String? _error;

  /// La même borne que celle du serveur, comme dans le renommage du profil.
  static const _maxLength = 60;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _controller.text.trim();

    if (name.isEmpty) {
      setState(() => _error = 'Choisis un pseudo.');
      return;
    }
    if (name.length > _maxLength) {
      setState(() => _error = '$_maxLength caractères au maximum.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(authControllerProvider.notifier).rename(name);
    } catch (error) {
      // Tout, comme sur l'écran d'accord : celui-ci barre aussi l'app
      // entière, et une panne imprévue ne doit pas laisser un bouton éteint.
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error is ApiException
            ? error.message
            : 'Impossible d’enregistrer ton pseudo : $error';
      });
    }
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
                    Text(
                      'Choisis ton pseudo',
                      style: QBType.game().copyWith(
                        fontWeight: QBType.weightBold,
                        fontSize: 22,
                        color: QBColors.ink900,
                      ),
                    ),
                    const SizedBox(height: QBSpace.s3),
                    Text(
                      'C’est sous ce nom que les autres joueurs te verront à '
                      'leurs tables. Le nom de ton compte est proposé : '
                      'garde-le, ou préfère un pseudo si tu ne veux pas '
                      'l’afficher.',
                      style: QBType.body().copyWith(
                        fontSize: QBType.sm,
                        color: QBColors.textBody,
                      ),
                    ),
                    const SizedBox(height: QBSpace.s2),
                    Text(
                      'Tu pourras le changer quand tu veux, depuis ton profil.',
                      style: QBType.body().copyWith(
                        fontSize: QBType.xs,
                        color: QBColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: QBSpace.s4),
                    QBInput(
                      label: 'Pseudo',
                      controller: _controller,
                      placeholder: 'Le Gardien',
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _busy ? null : _submit(),
                      error: _error,
                    ),
                    const SizedBox(height: QBSpace.s4),
                    QBButton(
                      label: _busy ? 'Un instant…' : 'C’est parti',
                      expand: true,
                      onPressed: _busy ? null : _submit,
                    ),
                    const SizedBox(height: QBSpace.s3),
                    Center(
                      child: TextButton(
                        onPressed: _busy
                            ? null
                            : () =>
                                ref.read(authControllerProvider.notifier).signOut(),
                        child: Text(
                          'Me déconnecter',
                          style: QBType.body().copyWith(
                            fontSize: QBType.xs,
                            color: QBColors.textMuted,
                          ),
                        ),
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
