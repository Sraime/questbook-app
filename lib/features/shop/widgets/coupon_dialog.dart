import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/remote/api_exception.dart';
import '../../../data/remote/remote_shop_item.dart';
import '../../../design_system/components/qb_button.dart';
import '../../../design_system/components/qb_dialog.dart';
import '../../../design_system/components/qb_input.dart';
import '../../../design_system/tokens/colors.dart';
import '../../../design_system/tokens/spacing.dart';
import '../../../design_system/tokens/typography.dart';
import '../providers/shop_providers.dart';

/// Demande un code de coupon et l'echange. Rend l'article obtenu, ou `null`
/// si le joueur a ferme sans rien obtenir : un refus reste affiche dans la
/// modale, ou il peut corriger sa saisie.
Future<RedeemedCoupon?> showCouponDialog(BuildContext context) {
  return showQBDialog<RedeemedCoupon>(
    context: context,
    title: 'Utiliser un coupon',
    builder: (_) => const _CouponForm(),
  );
}

class _CouponForm extends ConsumerStatefulWidget {
  const _CouponForm();

  @override
  ConsumerState<_CouponForm> createState() => _CouponFormState();
}

class _CouponFormState extends ConsumerState<_CouponForm> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final code = _controller.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'Saisis le code de ton coupon.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    final navigator = Navigator.of(context);

    try {
      final redeemed = await redeemCoupon(ref, code);
      // Fermee pendant l'attente, la modale n'est plus la route du dessus.
      if (!mounted) return;
      navigator.pop(redeemed);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Un coupon t’offre un article de la boutique. Saisis son code tel '
          'qu’on te l’a donné.',
          style: QBType.body().copyWith(
            fontSize: QBType.xs,
            color: QBColors.textMuted,
          ),
        ),
        const SizedBox(height: QBSpace.s3),
        QBInput(
          label: 'Code du coupon',
          controller: _controller,
          placeholder: 'Ex. : NOEL-2026',
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          error: _error,
        ),
        const SizedBox(height: QBSpace.s4),
        QBButton(
          label: _busy ? 'Vérification…' : 'Valider',
          expand: true,
          onPressed: _busy ? null : _submit,
        ),
      ],
    );
  }
}
