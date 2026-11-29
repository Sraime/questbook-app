import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import '../../../data/remote/remote_table.dart';
import '../../../design_system/components/qb_icon_button.dart';
import '../../../design_system/components/qb_reader_dialog.dart';
import '../../../design_system/components/qb_search_field.dart';
import '../../../design_system/tokens/colors.dart';
import '../../../design_system/tokens/effects.dart';
import '../../../design_system/tokens/spacing.dart';
import '../../../design_system/tokens/typography.dart';
import '../../assets/providers/hosted_assets_provider.dart';
import '../../assets/providers/owned_assets_provider.dart';
import '../models/board_catalog.dart';
import '../../tables/widgets/attendee_character_sheet.dart';
import '../models/board_token.dart';
import '../providers/game_master_providers.dart';
import '../widgets/board_surface.dart';
import '../widgets/board_token_view.dart';
import '../widgets/npc_dialog.dart';

/// La carte, les pions posés dessus, et le tiroir d'où on les tire.
///
/// Le plateau est le seul propriétaire de ses pions pendant qu'il est à
/// l'écran. Il ne remonte l'état que lorsqu'il vaut la peine d'être
/// enregistré, jamais pendant un glissement : faire remonter chaque image
/// jusqu'à l'écran MJ reconstruisait le rail et le tiroir soixante fois par
/// seconde, et le pion traînait derrière le doigt.
class BoardPanel extends ConsumerStatefulWidget {
  const BoardPanel({
    super.key,
    required this.session,
    required this.initialTokens,
    required this.initialMapId,
    required this.onTokensPersisted,
    required this.onMapPersisted,
    this.compact = false,
  });

  /// Ses investigateurs et ses PNJ ont leur pion dans le tiroir, et c'est
  /// leur fiche qu'ouvre un pion posé.
  final RemoteGameSession session;

  final List<BoardToken> initialTokens;
  final String? initialMapId;
  final ValueChanged<List<BoardToken>> onTokensPersisted;
  final ValueChanged<String> onMapPersisted;

  /// Sur un écran étroit, le tiroir n'a plus de colonne à lui : il recouvre la
  /// carte le temps d'y piocher un pion, puis se range.
  final bool compact;

  @override
  ConsumerState<BoardPanel> createState() => _BoardPanelState();
}

class _BoardPanelState extends ConsumerState<BoardPanel> {
  /// Taille de l'aperçu qui suit le doigt, en points.
  static const double _feedbackSide = 60;
  static const _uuid = Uuid();

  final _boardKey = GlobalKey();

  late final _tokens = ValueNotifier<List<BoardToken>>(widget.initialTokens);
  final _selectedId = ValueNotifier<String?>(null);
  final _adjusting = ValueNotifier<_Adjust?>(null);

  /// L'identifiant seul, résolu à chaque dessin : une carte achetée peut
  /// arriver après l'ouverture du plateau, avec la liste des cartes hébergées.
  late String? _mapId = widget.initialMapId;

  /// Le tiroir se replie pour rendre la carte à la table : une fois les pions
  /// posés, c'est le plateau qu'on regarde, pas le catalogue. Il démarre
  /// fermé là où il recouvrirait la carte d'entrée de jeu.
  late bool _drawerOpen = !widget.compact;

  @override
  void dispose() {
    _tokens.dispose();
    _selectedId.dispose();
    _adjusting.dispose();
    super.dispose();
  }

  void _persist() => widget.onTokensPersisted(_tokens.value);

  void _select(String? id) {
    _selectedId.value = id;
    if (id == null) _adjusting.value = null;
  }

  void _toggleAdjust(_Adjust mode) =>
      _adjusting.value = _adjusting.value == mode ? null : mode;

  void _drop(BoardAsset asset, Offset globalTopLeft) {
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;

    // `details.offset` désigne le coin de l'aperçu, pas le doigt : on vise son
    // centre, sinon le pion se pose en haut à gauche de ce qu'on visait.
    final centre =
        globalTopLeft + const Offset(_feedbackSide / 2, _feedbackSide / 2);
    final local = box.globalToLocal(centre);

    _tokens.value = [
      ..._tokens.value,
      BoardToken(
        id: _uuid.v4(),
        kind: asset.kind,
        color: asset.color,
        assetKey: asset.key,
        character: asset.character,
        x: (local.dx / box.size.width).clamp(0.0, 1.0),
        y: (local.dy / box.size.height).clamp(0.0, 1.0),
      ),
    ];
    _persist();
  }

  void _update(BoardToken token) {
    _tokens.value = [
      for (final existing in _tokens.value)
        existing.id == token.id ? token : existing,
    ];
  }

  void _remove(String id) {
    _select(null);
    _tokens.value = [
      for (final token in _tokens.value)
        if (token.id != id) token,
    ];
    _persist();
  }

  void _selectMap(BoardMap map) {
    setState(() => _mapId = map.id);
    widget.onMapPersisted(map.id);
  }

  /// Les personnages de la session qui ont un pion : les investigateurs,
  /// puis les PNJ.
  List<BoardAsset> _cast(
    Map<String, BoardAsset> hosted,
    List<RemoteNpc> npcs,
  ) {
    final cast = <BoardAsset>[];
    for (final attendance in widget.session.accepted) {
      final character = attendance.character;
      if (character == null) continue;
      final asset = boardAssetForRef(attendance.token, hosted: hosted);
      if (asset == null) continue;
      cast.add(asset.representing(
        character.name,
        BoardCharacterLink(
          kind: BoardCharacterKind.investigator,
          id: character.id,
          userId: attendance.userId,
        ),
      ));
    }
    for (final npc in npcs) {
      final asset = boardAssetForRef(npc.token, hosted: hosted);
      if (asset == null) continue;
      cast.add(asset.representing(
        npc.name,
        BoardCharacterLink(kind: BoardCharacterKind.npc, id: npc.id),
      ));
    }
    return cast;
  }

  /// La fiche du personnage d'un pion posé, telle qu'elle est maintenant :
  /// un PNJ renommé depuis s'ouvre sous son nouveau nom.
  void _openCharacter(BoardCharacterLink link) {
    final sessionId = widget.session.id;
    final messenger = ScaffoldMessenger.of(context);

    switch (link.kind) {
      case BoardCharacterKind.investigator:
        final attendance = widget.session.accepted
            .where((each) =>
                each.userId == link.userId && each.character?.id == link.id)
            .firstOrNull;
        if (attendance == null) {
          messenger.showSnackBar(const SnackBar(
            content: Text('Cet investigateur n’est plus dans la session.'),
          ));
          return;
        }
        showAttendeeCharacterSheet(
          context,
          sessionId: sessionId,
          userId: attendance.userId,
          playerLabel: attendance.user.label,
        );
      case BoardCharacterKind.npc:
        final npc = ref
            .read(sessionNpcsProvider(sessionId))
            .value
            ?.where((each) => each.id == link.id)
            .firstOrNull;
        if (npc == null) {
          messenger.showSnackBar(const SnackBar(
            content: Text('Ce PNJ n’est plus dans la session.'),
          ));
          return;
        }
        if (npc.isEditable) {
          showNpcDialog(context, sessionId: sessionId, existing: npc);
        } else {
          showQBReaderDialog(
            context,
            title: npc.name,
            contentMarkdown: npc.description,
          );
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hostedTokens =
        ref.watch(hostedAssetsProvider).value ?? const <String, BoardAsset>{};
    final npcs =
        ref.watch(sessionNpcsProvider(widget.session.id)).value ?? const [];
    final catalogue = ref.watch(boardCatalogueProvider);
    final sections = withCast(catalogue, _cast(hostedTokens, npcs));
    // Ce que le tiroir propose est exactement ce que le plateau sait
    // dessiner : un pion venu d'ailleurs — un plateau partagé, un achat
    // rendu — se rend en pion par défaut plutôt que de s'évanouir.
    final ownedKeys = {
      for (final section in catalogue)
        for (final asset in section.assets) ?asset.key,
    };
    final hosted = hostedTokens;
    final maps = ref.watch(boardMapsCatalogueProvider);
    // Toutes les cartes hébergées, pas seulement les possédées : un plateau
    // repris d'une autre table garde sa carte, même si ce MJ ne l'a pas.
    final map = boardMapById(
      _mapId,
      hosted: ref.watch(hostedMapsProvider).value ?? const {},
    );

    final board = Padding(
      padding: EdgeInsets.all(widget.compact ? QBSpace.s3 : QBSpace.s5),
      child: LayoutBuilder(
        builder: (context, constraints) {
                var width = constraints.maxWidth;
                var height = width / map.aspectRatio;
                if (height > constraints.maxHeight) {
                  height = constraints.maxHeight;
                  width = height * map.aspectRatio;
                }
                return Center(
                  child: SizedBox(
                    key: _boardKey,
                    width: width,
                    height: height,
                    child: _Board(
                      map: map,
                      ownedKeys: ownedKeys,
                      hosted: hosted,
                      tokens: _tokens,
                      selectedId: _selectedId,
                      adjusting: _adjusting,
                      onSelect: _select,
                      onChanged: _update,
                      onCommit: _persist,
                      onRemove: _remove,
                      onToggleAdjust: _toggleAdjust,
                      onDrop: _drop,
                      onOpenCharacter: _openCharacter,
                    ),
                  ),
                );
              },
            ),
          );

    Widget drawer({double? width, int minColumns = 2}) => Offstage(
          // Replié plutôt que démonté : la recherche en cours et les rayons
          // laissés ouverts sont encore là au retour.
          offstage: !_drawerOpen,
          child: _AssetDrawer(
            sections: sections,
            maps: maps,
            feedbackSide: _feedbackSide,
            selectedMapId: map.id,
            width: width,
            minColumns: minColumns,
            onSelectMap: _selectMap,
            // Le tiroir recouvre la carte : le garder ouvert pendant qu'on
            // tire un pion reviendrait à viser derrière lui.
            onDragStarted:
                widget.compact ? () => setState(() => _drawerOpen = false) : null,
          ),
        );

    final handle = _DrawerHandle(
      open: _drawerOpen,
      onTap: () => setState(() => _drawerOpen = !_drawerOpen),
    );

    if (!widget.compact) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: board),
          handle,
          drawer(),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        children: [
          Positioned.fill(child: board),
          // Une Row qui ne remplit que sa droite : là où elle n'a pas
          // d'enfant, le toucher traverse jusqu'à la carte.
          Positioned.fill(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                handle,
                // Juste de quoi poser une vignette par ligne : au-delà, le
                // tiroir recouvre la carte sans rien montrer de plus.
                drawer(
                  width: math.min(200, constraints.maxWidth * 0.55),
                  minColumns: 1,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// La languette qui ouvre et ferme le tiroir, accrochée à son bord.
class _DrawerHandle extends StatelessWidget {
  const _DrawerHandle({required this.open, required this.onTap});

  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Semantics(
        button: true,
        container: true,
        label: open ? 'Masquer le tiroir des pions' : 'Afficher les pions',
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: 22,
            height: 76,
            decoration: BoxDecoration(
              color: QBColors.paper200,
              border: const Border(
                top: BorderSide(color: QBColors.borderStrong, width: 2),
                left: BorderSide(color: QBColors.borderStrong, width: 2),
                bottom: BorderSide(color: QBColors.borderStrong, width: 2),
              ),
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(QBRadius.md),
              ),
            ),
            child: Icon(
              open ? LucideIcons.chevronRight : LucideIcons.chevronLeft,
              size: 16,
              color: QBColors.leather800,
            ),
          ),
        ),
      ),
    );
  }
}

class _Board extends StatelessWidget {
  const _Board({
    required this.map,
    required this.ownedKeys,
    required this.hosted,
    required this.tokens,
    required this.selectedId,
    required this.adjusting,
    required this.onSelect,
    required this.onChanged,
    required this.onCommit,
    required this.onRemove,
    required this.onToggleAdjust,
    required this.onDrop,
    required this.onOpenCharacter,
  });

  final BoardMap map;

  /// Les assets achetés dont ce compte dispose, pour savoir lesquels des
  /// pions posés il sait encore dessiner.
  final Set<String> ownedKeys;

  /// Les pions dont le serveur héberge l'image.
  final Map<String, BoardAsset> hosted;
  final ValueListenable<List<BoardToken>> tokens;
  final ValueListenable<String?> selectedId;
  final ValueListenable<_Adjust?> adjusting;
  final ValueChanged<String?> onSelect;
  final ValueChanged<BoardToken> onChanged;
  final VoidCallback onCommit;
  final ValueChanged<String> onRemove;
  final ValueChanged<_Adjust> onToggleAdjust;
  final void Function(BoardAsset asset, Offset globalTopLeft) onDrop;
  final ValueChanged<BoardCharacterLink> onOpenCharacter;

  @override
  Widget build(BuildContext context) {
    return DragTarget<BoardAsset>(
      onAcceptWithDetails: (details) => onDrop(details.data, details.offset),
      builder: (context, candidate, rejected) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            final reference = math.min(width, height);

            return DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  color:
                      candidate.isEmpty ? QBColors.leather800 : QBColors.gold500,
                  width: 3,
                ),
                boxShadow: QBShadows.paperLg,
              ),
              // Le seul morceau de l'écran reconstruit pendant un geste. Les
              // pions restent des enfants directs de cette pile : les isoler
              // dans une pile à eux leur faisait perdre le toucher.
              child: ListenableBuilder(
                listenable: Listenable.merge([tokens, selectedId, adjusting]),
                builder: (context, _) {
                  final selected = selectedId.value;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Isolée des pions : sans cette barrière, déplacer un
                      // pion repeindrait aussi la carte à chaque image.
                      Positioned.fill(
                        child: RepaintBoundary(child: BoardSurface(map: map)),
                      ),
                      // Toucher la carte à côté d'un pion le désélectionne :
                      // sans cela, l'encadré doré reste et le MJ croit à un
                      // blocage.
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onSelect(null),
                        ),
                      ),
                      for (final token in tokens.value)
                        _PlacedToken(
                          token: token,
                          ownedKeys: ownedKeys,
                          hosted: hosted,
                          boardWidth: width,
                          boardHeight: height,
                          reference: reference,
                          selected: token.id == selected,
                          adjust:
                              token.id == selected ? adjusting.value : null,
                          onSelect: () => onSelect(token.id),
                          onChanged: onChanged,
                          onCommit: onCommit,
                          onRemove: () => onRemove(token.id),
                          onToggleAdjust: onToggleAdjust,
                          onOpenCharacter: switch (token.character) {
                            final link? => () => onOpenCharacter(link),
                            null => null,
                          },
                        ),
                    ],
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}

/// Ce que les poignées d'un pion sélectionné modifient.
enum _Adjust { resize, rotate }

class _PlacedToken extends StatelessWidget {
  const _PlacedToken({
    required this.token,
    required this.ownedKeys,
    required this.hosted,
    required this.boardWidth,
    required this.boardHeight,
    required this.reference,
    required this.selected,
    required this.adjust,
    required this.onSelect,
    required this.onChanged,
    required this.onCommit,
    required this.onRemove,
    required this.onToggleAdjust,
    this.onOpenCharacter,
  });

  static const double _handleSide = 18;
  static const double _actionsHeight = 40;
  static const double _rotationHandleSide = 28;

  /// Écart entre le bord du pion et le centre de la poignée de rotation.
  static const double _rotationReach = 26;

  final BoardToken token;
  final Set<String> ownedKeys;
  final Map<String, BoardAsset> hosted;
  final double boardWidth;
  final double boardHeight;

  /// Le plus petit côté de la carte : la taille d'un pion s'y rapporte pour
  /// qu'il garde ses proportions quelle que soit la fenêtre.
  final double reference;
  final bool selected;

  /// Le mode de ce pion, `null` s'il n'est pas sélectionné ou s'il se
  /// contente de se déplacer.
  final _Adjust? adjust;
  final VoidCallback onSelect;
  final ValueChanged<BoardToken> onChanged;
  final VoidCallback onCommit;
  final VoidCallback onRemove;
  final ValueChanged<_Adjust> onToggleAdjust;

  /// Présent pour un pion lié à un personnage : la barre gagne alors un
  /// bouton qui ouvre sa fiche.
  final VoidCallback? onOpenCharacter;

  @override
  Widget build(BuildContext context) {
    final side = token.size * reference;
    final left = token.x * boardWidth - side / 2;
    final top = token.y * boardHeight - side / 2;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: left,
          top: top,
          width: side,
          height: side,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onSelect,
            onPanStart: (_) => onSelect(),
            onPanUpdate: (details) => onChanged(
              token.copyWith(
                x: (token.x + details.delta.dx / boardWidth).clamp(0.0, 1.0),
                y: (token.y + details.delta.dy / boardHeight).clamp(0.0, 1.0),
              ),
            ),
            onPanEnd: (_) => onCommit(),
            child: Transform.rotate(
              angle: token.rotation * math.pi / 180,
              child: BoardTokenView.of(
                token,
                selected: selected,
                ownedKeys: ownedKeys,
                hosted: hosted,
              ),
            ),
          ),
        ),
        if (selected) ..._actions(side, left, top),
        if (adjust == _Adjust.resize) ..._handles(side, left, top),
        if (adjust == _Adjust.rotate) _rotationHandle(side, left, top),
      ],
    );
  }

  /// Au-dessus du pion, sauf s'il touche le haut de la carte : la barre
  /// passe alors dessous plutôt que de sortir du cadre.
  Rect _actionsRect(double side, double left, double top) {
    final above = top - _actionsHeight - 6;
    final width = onOpenCharacter == null ? 112.0 : 144.0;
    return Rect.fromLTWH(
      (left + side / 2 - width / 2).clamp(0.0, boardWidth - width),
      above >= 0 ? above : top + side + 6,
      width,
      _actionsHeight,
    );
  }

  List<Widget> _actions(double side, double left, double top) {
    final rect = _actionsRect(side, left, top);

    return [
      Positioned(
        left: rect.left,
        top: rect.top,
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: QBColors.leather900,
            borderRadius: BorderRadius.circular(QBRadius.md),
            border: Border.all(color: QBColors.gold500, width: 2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onOpenCharacter case final open?) ...[
                QBIconButton(
                  icon: const Icon(
                    LucideIcons.scrollText,
                    size: 14,
                    color: QBColors.paper100,
                  ),
                  label: 'Ouvrir la fiche du personnage',
                  size: 28,
                  variant: QBIconButtonVariant.solid,
                  onPressed: open,
                ),
                const SizedBox(width: 4),
              ],
              QBIconButton(
                icon: Icon(
                  LucideIcons.scaling,
                  size: 14,
                  color: adjust == _Adjust.resize
                      ? QBColors.ink900
                      : QBColors.paper100,
                ),
                label: 'Redimensionner le pion',
                size: 28,
                variant: adjust == _Adjust.resize
                    ? QBIconButtonVariant.outline
                    : QBIconButtonVariant.solid,
                onPressed: () => onToggleAdjust(_Adjust.resize),
              ),
              const SizedBox(width: 4),
              QBIconButton(
                icon: Icon(
                  LucideIcons.rotateCw,
                  size: 14,
                  color: adjust == _Adjust.rotate
                      ? QBColors.ink900
                      : QBColors.paper100,
                ),
                label: 'Faire pivoter le pion',
                size: 28,
                variant: adjust == _Adjust.rotate
                    ? QBIconButtonVariant.outline
                    : QBIconButtonVariant.solid,
                onPressed: () => onToggleAdjust(_Adjust.rotate),
              ),
              const SizedBox(width: 4),
              QBIconButton(
                icon: const Icon(
                  LucideIcons.trash2,
                  size: 14,
                  color: QBColors.paper100,
                ),
                label: 'Retirer le pion du plateau',
                size: 28,
                variant: QBIconButtonVariant.solid,
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _handles(double side, double left, double top) {
    const corners = [
      Offset(-1, -1),
      Offset(1, -1),
      Offset(-1, 1),
      Offset(1, 1),
    ];

    return [
      for (final corner in corners)
        Positioned(
          left: left + (corner.dx > 0 ? side : 0) - _handleSide / 2,
          top: top + (corner.dy > 0 ? side : 0) - _handleSide / 2,
          width: _handleSide,
          height: _handleSide,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (details) {
              // Le pion grandit depuis son centre : tirer une poignée d'un
              // point en ajoute deux au côté.
              final growth =
                  details.delta.dx * corner.dx + details.delta.dy * corner.dy;
              final next = (token.size + 2 * growth / reference)
                  .clamp(BoardToken.minSize, BoardToken.maxSize);
              onChanged(token.copyWith(size: next));
            },
            onPanEnd: (_) => onCommit(),
            child: Container(
              decoration: BoxDecoration(
                color: QBColors.gold500,
                border: Border.all(color: QBColors.leather900, width: 2),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
    ];
  }

  Widget _rotationHandle(double side, double left, double top) =>
      _RotationHandle(
        token: token,
        centre: Offset(left + side / 2, top + side / 2),
        radius: side / 2 + _rotationReach,
        board: Size(boardWidth, boardHeight),
        avoid: _actionsRect(side, left, top),
        onChanged: onChanged,
        onCommit: onCommit,
      );
}

/// La poignée qu'on fait tourner autour d'un pion pour l'orienter.
///
/// Elle tourne avec lui, mais part du côté où elle reste touchable : hors de
/// la carte, elle ne recevrait plus le doigt, et sous la barre d'actions,
/// on ne la verrait pas.
class _RotationHandle extends StatefulWidget {
  const _RotationHandle({
    required this.token,
    required this.centre,
    required this.radius,
    required this.board,
    required this.avoid,
    required this.onChanged,
    required this.onCommit,
  });

  final BoardToken token;
  final Offset centre;
  final double radius;
  final Size board;
  final Rect avoid;
  final ValueChanged<BoardToken> onChanged;
  final VoidCallback onCommit;

  @override
  State<_RotationHandle> createState() => _RotationHandleState();
}

class _RotationHandleState extends State<_RotationHandle> {
  /// Les côtés essayés, par rapport à l'orientation du pion : dessous
  /// d'abord, la barre d'actions étant le plus souvent au-dessus.
  static const _sides = [180.0, 90.0, 270.0, 0.0];
  static const double _side = _PlacedToken._rotationHandleSide;

  /// Le côté retenu, figé le temps d'un geste : sans cela, la poignée
  /// pourrait sauter de l'autre côté sous le doigt.
  double? _draggedSide;

  /// Le doigt, en coordonnées de la carte.
  Offset _pointer = Offset.zero;
  double _startAngle = 0;
  double _startRotation = 0;

  Offset _at(double degrees) {
    final radians = degrees * math.pi / 180;
    return widget.centre +
        Offset(math.sin(radians), -math.cos(radians)) * widget.radius;
  }

  bool _reachable(Offset centre) {
    final box = Rect.fromCenter(center: centre, width: _side, height: _side);
    return box.left >= 0 &&
        box.top >= 0 &&
        box.right <= widget.board.width &&
        box.bottom <= widget.board.height &&
        !box.overlaps(widget.avoid);
  }

  double get _restingSide {
    for (final side in _sides) {
      if (_reachable(_at(side + widget.token.rotation))) return side;
    }
    return _sides.first;
  }

  /// L'angle du point vu depuis le centre du pion, `0` vers le haut, dans le
  /// sens des aiguilles d'une montre comme [BoardToken.rotation].
  double _angleOf(Offset point) {
    final d = point - widget.centre;
    return math.atan2(d.dx, -d.dy) * 180 / math.pi;
  }

  @override
  Widget build(BuildContext context) {
    final side = _draggedSide ?? _restingSide;
    final centre = _at(side + widget.token.rotation);
    final topLeft = centre - const Offset(_side / 2, _side / 2);

    return Positioned(
      left: topLeft.dx,
      top: topLeft.dy,
      width: _side,
      height: _side,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (details) {
          _draggedSide = side;
          _pointer = topLeft + details.localPosition;
          _startAngle = _angleOf(_pointer);
          _startRotation = widget.token.rotation;
        },
        onPanUpdate: (details) {
          // Le déplacement s'additionne plutôt que de relire la position :
          // celle-ci reste rapportée à l'endroit où était la poignée quand
          // le doigt s'est posé.
          _pointer += details.delta;
          const step = BoardToken.rotationStep;
          final raw = _startRotation + _angleOf(_pointer) - _startAngle;
          final next =
              BoardToken.normalizeRotation((raw / step).round() * step);
          if (next != widget.token.rotation) {
            widget.onChanged(widget.token.copyWith(rotation: next));
          }
        },
        onPanEnd: (_) {
          setState(() => _draggedSide = null);
          widget.onCommit();
        },
        onPanCancel: () => setState(() => _draggedSide = null),
        child: Container(
          decoration: BoxDecoration(
            color: QBColors.gold500,
            shape: BoxShape.circle,
            border: Border.all(color: QBColors.leather900, width: 2),
          ),
          child: const Icon(
            LucideIcons.rotateCw,
            size: 14,
            color: QBColors.ink900,
          ),
        ),
      ),
    );
  }
}

/// Le tiroir : la carte à afficher, un champ de recherche, puis les rayons
/// de pions.
class _AssetDrawer extends StatefulWidget {
  const _AssetDrawer({
    required this.sections,
    required this.maps,
    required this.feedbackSide,
    required this.selectedMapId,
    required this.onSelectMap,
    this.width,
    this.minColumns = 2,
    this.onDragStarted,
  });

  /// Le catalogue de ce compte, socle et collection réunis.
  final List<BoardAssetSection> sections;

  /// Les cartes qu'il peut choisir, de même.
  final List<BoardMap> maps;
  final double feedbackSide;
  final String selectedMapId;
  final ValueChanged<BoardMap> onSelectMap;

  /// Sa largeur habituelle, sauf sur un écran qui ne peut pas la lui offrir.
  final double? width;

  /// Combien de vignettes par ligne au minimum : deux dans une colonne à lui,
  /// une seule quand il est resserré sur la carte.
  final int minColumns;
  final VoidCallback? onDragStarted;

  @override
  State<_AssetDrawer> createState() => _AssetDrawerState();
}

class _AssetDrawerState extends State<_AssetDrawer> {
  final _search = TextEditingController();

  /// Les rayons repliés. Tout est ouvert au départ ; c'est en grandissant que
  /// le catalogue rendra le pliage utile.
  final _collapsed = <String>{};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text;
    final sections = filterBoardAssets(query, sections: widget.sections);
    // Une recherche déplie : chercher pour tomber sur un rayon fermé serait
    // une deuxième énigme.
    final searching = foldForSearch(query).isNotEmpty;

    return Container(
      width: widget.width ?? 280,
      decoration: const BoxDecoration(
        color: QBColors.paper200,
        border: Border(left: BorderSide(color: QBColors.borderStrong, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              QBSpace.s3,
              QBSpace.s4,
              QBSpace.s3,
              QBSpace.s3,
            ),
            child: QBSearchField(
              controller: _search,
              hint: 'Rechercher un pion…',
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                QBSpace.s3,
                0,
                QBSpace.s3,
                QBSpace.s6,
              ),
              children: [
                if (!searching) ...[
                  _DrawerSection(
                    title: 'Carte',
                    collapsed: _collapsed.contains('Carte'),
                    // Les fonds de carte restent côte à côte même dans un
                    // tiroir resserré : à une par ligne, il fallait les
                    // dépasser avant d'atteindre le premier pion.
                    minColumns: 2,
                    onToggle: () => _toggle('Carte'),
                    children: [
                      for (final map in widget.maps)
                        _MapTile(
                          map: map,
                          selected: map.id == widget.selectedMapId,
                          onTap: () => widget.onSelectMap(map),
                        ),
                    ],
                  ),
                  const _Hint(
                    'Fais glisser un pion sur la carte. Touche-le ensuite '
                    'pour le redimensionner, le faire pivoter ou le retirer.',
                  ),
                ],
                if (sections.isEmpty)
                  const _Hint('Aucun pion ne porte ce nom.')
                else
                  for (final section in sections)
                    _DrawerSection(
                      title: section.title,
                      collapsed:
                          !searching && _collapsed.contains(section.title),
                      minColumns: widget.minColumns,
                      onToggle: () => _toggle(section.title),
                      children: [
                        for (final asset in section.assets)
                          _AssetTile(
                            asset: asset,
                            feedbackSide: widget.feedbackSide,
                            onDragStarted: widget.onDragStarted,
                          ),
                      ],
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _toggle(String title) {
    setState(() {
      if (!_collapsed.remove(title)) _collapsed.add(title);
    });
  }
}

class _DrawerSection extends StatelessWidget {
  const _DrawerSection({
    required this.title,
    required this.collapsed,
    required this.onToggle,
    required this.children,
    required this.minColumns,
  });

  final String title;
  final int minColumns;
  final bool collapsed;
  final VoidCallback onToggle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: QBSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            expanded: !collapsed,
            button: true,
            // Sinon le rayon entier se lit d'un bloc : « Personnages, Joueur
            // rouge, Joueur rouge… » au lieu d'un titre qu'on peut replier.
            container: true,
            child: GestureDetector(
              onTap: onToggle,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: QBSpace.s2),
                child: Row(
                  children: [
                    Icon(
                      collapsed
                          ? LucideIcons.chevronRight
                          : LucideIcons.chevronDown,
                      size: 15,
                      color: QBColors.leather800,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        title,
                        style: QBType.game().copyWith(
                          fontWeight: QBType.weightSemibold,
                          fontSize: 11,
                          letterSpacing: 11 * QBType.trackingWide,
                          color: QBColors.leather800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!collapsed)
            LayoutBuilder(
              builder: (context, constraints) {
                // Deux vignettes par ligne au minimum : une seule obligeait à
                // dérouler tout le tiroir pour voir quatre pions.
                const gap = QBSpace.s2;
                final columns =
                    math.max(minColumns, (constraints.maxWidth / 150).floor());
                final side =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;

                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final child in children)
                      SizedBox(width: side, child: child),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: QBSpace.s4),
      child: Text(
        text,
        style: QBType.body().copyWith(
          fontSize: QBType.xs,
          color: QBColors.ink600,
        ),
      ),
    );
  }
}

class _MapTile extends StatelessWidget {
  const _MapTile({
    required this.map,
    required this.selected,
    required this.onTap,
  });

  final BoardMap map;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      container: true,
      excludeSemantics: true,
      label: 'Carte ${map.label}',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: QBColors.paper50,
            // Épaisseur constante : la faire grossir à la sélection raccourcit
            // la vignette d'un point et fait tressauter la ligne entière.
            border: Border.all(
              color: selected ? QBColors.gold500 : QBColors.borderDefault,
              width: 3,
            ),
            borderRadius: BorderRadius.circular(QBRadius.md),
          ),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(QBRadius.xs),
                child: BoardMapPreview(map: map),
              ),
              const SizedBox(height: 4),
              _TileLabel(map.label),
            ],
          ),
        ),
      ),
    );
  }
}

/// Le nom d'une vignette, toujours sur la même hauteur.
///
/// Deux lignes réservées, coupées au-delà : sans cela « Manoir dans la
/// clairière » rendait sa vignette plus haute que « Grille vierge » et le
/// tiroir avait l'air bancal.
class _TileLabel extends StatelessWidget {
  const _TileLabel(this.text);

  static const double _lineHeight = 1.2;
  static const double _height = QBType.xs * _lineHeight * 2;

  final String text;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _height,
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: QBType.body().copyWith(
          fontSize: QBType.xs,
          height: _lineHeight,
          color: QBColors.ink700,
        ),
      ),
    );
  }
}

class _AssetTile extends StatelessWidget {
  const _AssetTile({
    required this.asset,
    required this.feedbackSide,
    this.onDragStarted,
  });

  static const _investigatorFill = Color(0xFFFFE89A);
  static const _npcFill = Color(0xFFF8C4C2);

  final BoardAsset asset;
  final double feedbackSide;
  final VoidCallback? onDragStarted;

  @override
  Widget build(BuildContext context) {
    final preview = BoardTokenView.ofAsset(asset);

    return Draggable<BoardAsset>(
      data: asset,
      onDragStarted: onDragStarted,
      // L'aperçu se centre sous le doigt, sinon le MJ vise un endroit et le
      // pion se pose à côté.
      dragAnchorStrategy: (_, _, _) =>
          Offset(feedbackSide / 2, feedbackSide / 2),
      feedback: SizedBox(
        width: feedbackSide,
        height: feedbackSide,
        child: Opacity(opacity: 0.85, child: preview),
      ),
      child: Semantics(
        container: true,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: QBSpace.s2,
            vertical: QBSpace.s3,
          ),
          // Jaune pour un investigateur, rouge pour un PNJ : le même pion
          // figure aussi dessous, anonyme, et c'est le fond qui les distingue.
          decoration: BoxDecoration(
            color: switch (asset.character?.kind) {
              BoardCharacterKind.investigator => _investigatorFill,
              BoardCharacterKind.npc => _npcFill,
              null => QBColors.paper50,
            },
            border: Border.all(
              color: switch (asset.character?.kind) {
                BoardCharacterKind.investigator => QBColors.juicyGoldBottom,
                BoardCharacterKind.npc => QBColors.juicyRedBottom,
                null => QBColors.borderDefault,
              },
            ),
            borderRadius: BorderRadius.circular(QBRadius.md),
          ),
          child: Column(
            children: [
              SizedBox(width: 34, height: 34, child: preview),
              const SizedBox(height: QBSpace.s2),
              _TileLabel(asset.name),
            ],
          ),
        ),
      ),
    );
  }
}
