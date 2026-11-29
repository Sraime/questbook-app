import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:questbook/design_system/components/qb_icon_button.dart';
import 'package:questbook/features/assets/providers/owned_assets_provider.dart';
import 'package:questbook/features/game_master/models/board_catalog.dart';
import 'package:questbook/features/game_master/models/board_token.dart';
import 'package:questbook/features/game_master/panels/board_panel.dart';
import 'board_test_session.dart';
import 'package:questbook/features/game_master/widgets/board_token_view.dart';

/// Un pion posé au milieu d'un plateau vide.
const _token = BoardToken(
  id: 'pion-1',
  kind: BoardTokenKind.character,
  color: BoardTokenColor.red,
  x: 0.5,
  y: 0.5,
);

void main() {
  late List<List<BoardToken>> saved;

  setUp(() => saved = []);

  /// Le mode MJ tourne sur une tablette : on lui en donne une.
  Future<void> pumpBoard(
    WidgetTester tester, {
    BoardToken token = _token,
  }) async {
    tester.view.physicalSize = const Size(2000, 1300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          boardTestNpcs(),
          boardCatalogueProvider.overrideWithValue(boardAssetSections),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: BoardPanel(
              session: boardTestSession(),
              initialTokens: [token],
              initialMapId: 'grille',
              onTokensPersisted: saved.add,
              onMapPersisted: (_) {},
            ),
          ),
        ),
      ),
    );
  }

  /// Le centre du pion à l'écran, d'où partent tous les gestes.
  Offset tokenCentre(WidgetTester tester, [BoardToken token = _token]) {
    final board = tester.getRect(find.byType(DragTarget<BoardAsset>).first);
    return board.topLeft +
        Offset(board.width * token.x, board.height * token.y);
  }

  /// La poignée de rotation, et non le bouton de la barre qui porte la même
  /// icône.
  final rotationHandle = find.byElementPredicate(
    (element) =>
        element.widget is Icon &&
        (element.widget as Icon).icon == LucideIcons.rotateCw &&
        element.findAncestorWidgetOfExactType<QBIconButton>() == null,
  );

  testWidgets('un pion du plateau répond au doigt qui le touche',
      (tester) async {
    await pumpBoard(tester);

    final remove = find.bySemanticsLabel('Retirer le pion du plateau');
    expect(remove, findsNothing);

    await tester.tapAt(tokenCentre(tester));
    await tester.pump();

    expect(remove, findsOneWidget);
  });

  testWidgets('un pion du plateau suit le doigt qui le traîne',
      (tester) async {
    await pumpBoard(tester);

    // Le pion dessiné sur la carte, pas les vignettes du tiroir.
    final drawn = find.descendant(
      of: find.byType(DragTarget<BoardAsset>),
      matching: find.byType(BoardTokenView),
    );
    final start = tester.getCenter(drawn);

    final gesture = await tester.startGesture(start);
    await tester.pump();

    // Le premier pas paie le seuil de déclenchement : c'est à partir du
    // deuxième que le pion doit coller au doigt.
    await gesture.moveBy(const Offset(20, 10));
    await tester.pump();
    final anchor = tester.getCenter(drawn);

    for (var i = 0; i < 5; i++) {
      await gesture.moveBy(const Offset(20, 10));
      await tester.pump();
    }

    // Il a suivi au point près, avant même qu'on relâche, et rien n'a encore
    // été écrit sur le disque.
    final travelled = tester.getCenter(drawn) - anchor;
    expect(travelled.dx, moreOrLessEquals(100, epsilon: 0.5));
    expect(travelled.dy, moreOrLessEquals(50, epsilon: 0.5));
    expect(saved, isEmpty);

    await gesture.up();
    await tester.pump();

    expect(saved, hasLength(1));
    final token = saved.single.single;
    expect(token.x, greaterThan(_token.x));
    expect(token.y, greaterThan(_token.y));
  });

  testWidgets('toucher la carte à côté repose le pion', (tester) async {
    await pumpBoard(tester);

    await tester.tapAt(tokenCentre(tester));
    await tester.pump();
    expect(find.bySemanticsLabel('Retirer le pion du plateau'), findsOneWidget);

    final board = tester.getRect(find.byType(DragTarget<BoardAsset>).first);
    await tester.tapAt(board.topLeft + const Offset(12, 12));
    await tester.pump();

    expect(find.bySemanticsLabel('Retirer le pion du plateau'), findsNothing);
  });

  testWidgets('la poignée fait pivoter le pion, et le geste s’enregistre',
      (tester) async {
    await pumpBoard(tester);

    await tester.tapAt(tokenCentre(tester));
    await tester.pump();
    expect(rotationHandle, findsNothing);

    await tester.tap(find.bySemanticsLabel('Faire pivoter le pion'));
    await tester.pump();
    expect(rotationHandle, findsOneWidget);

    // Un quart de tour dans le sens des aiguilles d'une montre, la poignée
    // partant de sous le pion pour finir à sa gauche.
    final centre = tokenCentre(tester);
    final start = tester.getCenter(rotationHandle);
    final radius = (start - centre).distance;
    final gesture = await tester.startGesture(start);
    for (var i = 1; i <= 12; i++) {
      final angle = math.pi + i * (math.pi / 2) / 12;
      await gesture.moveTo(
        centre + Offset(math.sin(angle), -math.cos(angle)) * radius,
      );
      await tester.pump();
    }
    expect(saved, isEmpty);

    await gesture.up();
    await tester.pump();

    expect(saved, hasLength(1));
    expect(saved.single.single.rotation, 90);

    final drawn = find.descendant(
      of: find.byType(DragTarget<BoardAsset>),
      matching: find.byType(BoardTokenView),
    );
    final turn = tester.widget<Transform>(
      find.ancestor(of: drawn, matching: find.byType(Transform)).first,
    );
    // sin(90°) : le pion dessiné a bien tourné d'un quart de tour.
    expect(turn.transform.storage[1], moreOrLessEquals(1, epsilon: 1e-9));
  });

  testWidgets('au bord de la carte, la poignée reste sur la carte',
      (tester) async {
    const bottom = BoardToken(
      id: 'pion-1',
      kind: BoardTokenKind.character,
      color: BoardTokenColor.red,
      x: 0.5,
      y: 0.97,
    );
    await pumpBoard(tester, token: bottom);

    await tester.tapAt(tokenCentre(tester, bottom));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Faire pivoter le pion'));
    await tester.pump();

    final board = tester.getRect(find.byType(DragTarget<BoardAsset>).first);
    final handle = tester.getRect(rotationHandle);
    expect(board.contains(handle.topLeft), isTrue);
    expect(board.contains(handle.bottomRight), isTrue);
  });

  testWidgets('retirer un pion le fait disparaître et l’enregistre',
      (tester) async {
    await pumpBoard(tester);

    await tester.tapAt(tokenCentre(tester));
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Retirer le pion du plateau'));
    await tester.pump();

    expect(saved, hasLength(1));
    expect(saved.single, isEmpty);
  });
}
