import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../design_system/components/qb_button.dart';
import '../../../design_system/components/qb_dialog.dart';
import '../../../design_system/components/qb_icon_button.dart';
import '../../../design_system/components/qb_input.dart';
import '../../../design_system/components/qb_menu.dart';
import '../../../design_system/tokens/colors.dart';
import '../../../design_system/tokens/spacing.dart';
import '../../../design_system/tokens/typography.dart';
import '../models/board_set.dart';

/// Les plateaux que le MJ a prepares, au-dessus de celui qu'il regarde.
///
/// Celui que regarde le MJ est celui que voit la table : en choisir un le
/// montre aussitot aux joueurs, a l'ecran de projection et aux autres
/// appareils du MJ.
class BoardSwitcher extends StatefulWidget {
  const BoardSwitcher({
    super.key,
    required this.boards,
    required this.onSelect,
    required this.onAdd,
    required this.onRename,
    required this.onRemove,
    this.compact = false,
  });

  final BoardSet boards;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onAdd;
  final void Function(String id, String name) onRename;
  final ValueChanged<String> onRemove;
  final bool compact;

  @override
  State<BoardSwitcher> createState() => _BoardSwitcherState();
}

class _BoardSwitcherState extends State<BoardSwitcher> {
  /// Le plateau courant reste a l'ecran : un plateau tout juste cree, ou
  /// choisi depuis un autre appareil, peut tomber au-dela du bord.
  final _currentKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _revealCurrent();
  }

  @override
  void didUpdateWidget(BoardSwitcher old) {
    super.didUpdateWidget(old);
    if (old.boards.currentId != widget.boards.currentId ||
        old.boards.boards.length != widget.boards.boards.length) {
      _revealCurrent();
    }
  }

  void _revealCurrent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chip = _currentKey.currentContext;
      if (chip == null || !chip.mounted) return;
      Scrollable.ensureVisible(
        chip,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        duration: const Duration(milliseconds: 200),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final boards = widget.boards;
    final compact = widget.compact;
    final current = boards.current;
    final removable = boards.boards.length > 1;
    final onSelect = widget.onSelect;
    final onAdd = widget.onAdd;
    final onRename = widget.onRename;
    final onRemove = widget.onRemove;

    return Container(
      decoration: const BoxDecoration(
        color: QBColors.surfaceCard,
        border: Border(bottom: BorderSide(color: QBColors.borderHairline)),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? QBSpace.s3 : QBSpace.s5,
        vertical: QBSpace.s2,
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final board in boards.boards) ...[
                    _BoardChip(
                      key: board.id == current.id ? _currentKey : null,
                      name: board.name,
                      selected: board.id == current.id,
                      onTap: () => onSelect(board.id),
                    ),
                    const SizedBox(width: QBSpace.s2),
                  ],
                  QBIconButton(
                    icon: const Icon(
                      LucideIcons.plus,
                      size: 16,
                      color: QBColors.ink700,
                    ),
                    label: 'Nouveau plateau',
                    size: 32,
                    variant: QBIconButtonVariant.ghost,
                    onPressed: () async {
                      final name = await _askName(
                        context,
                        title: 'Nouveau plateau',
                        initial: boards.nextName(),
                        confirm: 'Créer',
                      );
                      if (name != null) onAdd(name);
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: QBSpace.s2),
          QBMenu(
              tooltip: 'Options du plateau',
              entries: [
                QBMenuEntry(
                  icon: LucideIcons.pencil,
                  label: 'Renommer',
                  onSelected: () async {
                    final name = await _askName(
                      context,
                      title: 'Renommer le plateau',
                      initial: current.name,
                      confirm: 'Renommer',
                    );
                    if (name != null) onRename(current.id, name);
                  },
                ),
                if (removable)
                  QBMenuEntry(
                    icon: LucideIcons.trash2,
                    label: 'Supprimer',
                    danger: true,
                    onSelected: () async {
                      if (await _confirmRemoval(context, current.name)) {
                        onRemove(current.id);
                      }
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _BoardChip extends StatelessWidget {
  const _BoardChip({
    super.key,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? QBColors.ink900 : QBColors.leather800;

    return Semantics(
      selected: selected,
      button: true,
      label: name,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 220),
          padding: const EdgeInsets.symmetric(
            horizontal: QBSpace.s3,
            vertical: QBSpace.s2,
          ),
          decoration: BoxDecoration(
            gradient: selected
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [QBColors.juicyGoldTop, QBColors.juicyGoldBottom],
                  )
                : null,
            color: selected ? null : QBColors.paper200,
            border: Border.all(
              color: selected ? QBColors.ink900 : QBColors.borderStrong,
              width: 2,
            ),
            borderRadius: BorderRadius.circular(QBRadius.full),
          ),
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: QBType.game().copyWith(
              fontWeight: QBType.weightSemibold,
              fontSize: 11,
              letterSpacing: 11 * QBType.trackingWide,
              color: foreground,
            ),
          ),
        ),
      ),
    );
  }
}

/// Le nom d'un plateau, tel qu'on le saisit ; nul si l'on renonce.
Future<String?> _askName(
  BuildContext context, {
  required String title,
  required String initial,
  required String confirm,
}) {
  return showQBDialog<String>(
    context: context,
    title: title,
    builder: (_) => _BoardNameForm(initial: initial, confirm: confirm),
  );
}

/// Un etat a part pour le champ : son controleur doit survivre a l'animation
/// de fermeture, qui le relit encore apres que la reponse est rendue.
class _BoardNameForm extends StatefulWidget {
  const _BoardNameForm({required this.initial, required this.confirm});

  final String initial;
  final String confirm;

  @override
  State<_BoardNameForm> createState() => _BoardNameFormState();
}

class _BoardNameFormState extends State<_BoardNameForm> {
  late final _controller = TextEditingController(text: widget.initial)
    ..selection =
        TextSelection(baseOffset: 0, extentOffset: widget.initial.length);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop(name.length > 60 ? name.substring(0, 60) : name);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QBInput(
          label: 'Nom du plateau',
          controller: _controller,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: QBSpace.s5),
        QBButton(label: widget.confirm, expand: true, onPressed: _submit),
      ],
    );
  }
}

Future<bool> _confirmRemoval(BuildContext context, String name) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Supprimer ce plateau ?'),
      content: Text('« $name » et ses pions disparaîtront.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Garder'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Supprimer'),
        ),
      ],
    ),
  );
  return confirmed == true;
}
