import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// Ported from components/forms/Select.jsx.
class QBSelect extends StatelessWidget {
  const QBSelect({
    super.key,
    this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.optionLabel,
  });

  final String? label;
  final String? value;
  final List<String> options;
  final ValueChanged<String?> onChanged;

  /// Le texte d'une option, quand sa valeur n'est pas faite pour etre lue :
  /// un identifiant, par exemple. L'option elle-meme sinon.
  final String Function(String option)? optionLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: QBType.body().copyWith(
              fontSize: QBType.sm,
              fontWeight: QBType.weightSemibold,
              color: QBColors.ink800,
            ),
          ),
          const SizedBox(height: 6),
        ],
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 2),
          decoration: BoxDecoration(
            color: QBColors.surfaceRaised,
            borderRadius: BorderRadius.circular(QBRadius.sm),
            border: Border.all(color: QBColors.borderStrong, width: 2),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              icon: const Icon(Icons.expand_more, color: QBColors.ink800),
              style: QBType.body().copyWith(
                fontSize: QBType.base,
                color: QBColors.ink900,
              ),
              items: [
                for (final option in options)
                  DropdownMenuItem(
                    value: option,
                    child: Text(
                      optionLabel?.call(option) ?? option,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}
