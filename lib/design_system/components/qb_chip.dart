import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// Une pastille a choisir parmi d'autres : un chapitre des regles, un rayon
/// de la boutique. Une seule est choisie a la fois, et elle se voit de loin.
class QBChip extends StatelessWidget {
  const QBChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: QBSpace.s4,
            vertical: QBSpace.s2,
          ),
          decoration: BoxDecoration(
            color: selected ? QBColors.leather700 : QBColors.paper200,
            border: Border.all(color: QBColors.borderStrong, width: 2),
            borderRadius: BorderRadius.circular(QBRadius.full),
          ),
          child: Text(
            label,
            style: QBType.game().copyWith(
              fontWeight: QBType.weightSemibold,
              fontSize: 11,
              letterSpacing: 11 * QBType.trackingWide,
              color: selected ? QBColors.paper50 : QBColors.leather800,
            ),
          ),
        ),
      ),
    );
  }
}
