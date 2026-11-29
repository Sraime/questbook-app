import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// Un champ de recherche : la loupe devant, une croix pour vider des qu'il y
/// a quelque chose a vider. Vider passe aussi par [onChanged], pour que la
/// liste filtree n'ait qu'un seul chemin a ecouter.
class QBSearchField extends StatelessWidget {
  const QBSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.hint,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: QBType.body().copyWith(
        fontSize: QBType.sm,
        color: QBColors.ink900,
      ),
      cursorColor: QBColors.ink900,
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: QBType.body().copyWith(
          fontSize: QBType.sm,
          color: QBColors.textPlaceholder,
        ),
        prefixIcon: const Icon(
          LucideIcons.search,
          size: 16,
          color: QBColors.ink500,
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 34),
        suffixIcon: controller.text.isEmpty
            ? null
            : Semantics(
                button: true,
                label: 'Effacer la recherche',
                child: GestureDetector(
                  onTap: () {
                    controller.clear();
                    onChanged('');
                  },
                  child: const Icon(
                    LucideIcons.x,
                    size: 16,
                    color: QBColors.ink500,
                  ),
                ),
              ),
        suffixIconConstraints: const BoxConstraints(minWidth: 30),
        filled: true,
        fillColor: QBColors.surfaceRaised,
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(QBRadius.sm),
          borderSide: const BorderSide(color: QBColors.borderStrong, width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(QBRadius.sm),
          borderSide: const BorderSide(color: QBColors.borderStrong, width: 2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(QBRadius.sm),
          borderSide: const BorderSide(color: QBColors.accentFocus, width: 2),
        ),
      ),
    );
  }
}
