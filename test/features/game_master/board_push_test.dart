import 'dart:async';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:questbook/app/remote_providers.dart';
import 'package:questbook/data/auth/auth_repository.dart';
import 'package:questbook/data/local/database.dart';
import 'package:questbook/data/local/session_board_dao.dart';
import 'package:questbook/data/remote/api_exception.dart';
import 'package:questbook/data/remote/auth_tokens.dart';
import 'package:questbook/data/remote/remote_table.dart';
import 'package:questbook/data/remote/session_api.dart';
import 'package:questbook/features/assets/providers/owned_assets_provider.dart';
import 'package:questbook/features/game_master/game_master_screen.dart';
import 'package:questbook/features/game_master/models/board_catalog.dart';
import 'package:questbook/features/game_master/models/board_set.dart';
import 'package:questbook/features/game_master/panels/board_panel.dart';
import 'package:questbook/features/game_master/providers/game_master_providers.dart';
import 'package:questbook/features/tables/providers/table_providers.dart';

const _account = AuthUser(
  id: 'gm-1',
  email: 'marie@example.com',
  displayName: 'Marie',
  pictureUrl: null,
);

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<AuthUser?> restoreSession() async => _account;

  @override
  Future<AuthUser> signInWithGoogle() async => _account;

  @override
  Future<AuthUser> signInWithApple() async => _account;

  @override
  Future<AuthUser> signInWithDemo(String login, String password) async =>
      _account;

  @override
  Future<AuthUser> rename(String displayName) async => _account;

  @override
  Future<void> deleteAccount() async {}

  @override
  Future<AuthUser> acceptTerms() async => throw UnimplementedError();

  @override
  Future<void> signOut() async {}
}

/// Note ce que le MJ remonte. `noSuchMethod` laisse le reste de l'API de
/// côté : ce test ne parle que du plateau, et tout autre appel doit échouer
/// bruyamment plutôt que de rendre une valeur inventée.
class _RecordingSessionApi implements SessionApi {
  final List<RemoteBoardSet> pushes = [];
  bool offline = false;

  /// Ce que le serveur tient a l'ouverture, ecrit par un autre appareil.
  RemoteBoardSet? stored;

  static const _noNetwork = ApiException(
    code: 'NETWORK',
    message: 'Pas de réseau',
    statusCode: null,
  );

  @override
  Future<RemoteBoardSet> boardSet(String sessionId) async {
    if (offline) throw _noNetwork;
    return stored ??
        const RemoteBoardSet(
          boards: [
            RemoteBoardEntry(
              id: 'principal',
              name: 'Plateau principal',
              tokens: '[]',
              mapId: null,
            ),
          ],
          currentBoardId: 'principal',
          revision: 0,
        );
  }

  @override
  Future<RemoteBoardSet> pushBoardSet(
    String sessionId,
    RemoteBoardSet set,
  ) async {
    if (offline) throw _noNetwork;

    pushes.add(set);
    return RemoteBoardSet(
      boards: set.boards,
      currentBoardId: set.currentBoardId,
      revision: 100 + pushes.length,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final now = DateTime.utc(2026, 9, 19);

  final table = RemoteGameTable(
    id: 'table-1',
    title: 'Les ombres d’Arkham',
    ownerId: 'gm-1',
    role: TableRole.gameMaster,
    createdAt: now,
    updatedAt: now,
    members: const [],
    pendingInvitations: const [],
    nextSessionAt: null,
  );

  final session = RemoteGameSession(
    id: 'session-1',
    tableId: 'table-1',
    title: 'Chapitre III — Les ruines',
    description: null,
    startsAt: now.add(const Duration(days: 2)),
    location: 'Chez Marie',
    status: 'scheduled',
    attendances: const [],
    myStatus: null,
    myCharacter: null,
    scenarioId: null,
    scenario: null,
  );

  late AppDatabase db;
  late StreamController<RemoteBoardSet> otherDevices;

  Future<_RecordingSessionApi> pumpGameMaster(
    WidgetTester tester, {
    List<RemoteGameSession>? sessions,
    String sessionId = 'session-1',
    Future<void> Function(SessionBoardDao dao)? before,
    RemoteBoardSet? stored,
  }) async {
    final api = _RecordingSessionApi()..stored = stored;
    otherDevices = StreamController<RemoteBoardSet>.broadcast();
    addTearDown(otherDevices.close);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await before?.call(SessionBoardDao(db));

    // Une tablette : le mode MJ y déploie son rail, et le plateau y a la
    // place qu'un glissement demande.
    tester.view.physicalSize = const Size(2000, 1300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
        sessionApiProvider.overrideWithValue(api),
        liveBoardSetProvider.overrideWith((ref, _) => otherDevices.stream),
        sessionBoardDaoProvider.overrideWithValue(SessionBoardDao(db)),
        boardCatalogueProvider.overrideWithValue(boardAssetSections),
        canWriteProvider.overrideWithValue(true),
        tableDetailProvider.overrideWith(
          (ref, tableId) async =>
              TableDetail(table: table, sessions: sessions ?? [session]),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authControllerProvider.future);
    container.read(authControllerProvider.notifier).state =
        const AsyncValue.data(_account);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: GameMasterScreen(tableId: 'table-1', sessionId: sessionId),
        ),
      ),
    );
    await tester.pumpAndSettle();

    return api;
  }

  /// Ouvre le volet du plateau, qui n'est pas celui d'accueil.
  Future<void> openBoard(WidgetTester tester) async {
    await tester.tap(find.text('Plateau').first);
    await tester.pumpAndSettle();
    expect(find.byType(BoardPanel), findsOneWidget);
  }

  /// Fait glisser le premier pion du tiroir au centre de la carte.
  Future<void> dropToken(WidgetTester tester) async {
    final drawn = find.byType(Draggable<BoardAsset>).first;
    final board = tester.getRect(find.byType(DragTarget<BoardAsset>).first);

    final gesture = await tester.startGesture(tester.getCenter(drawn));
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.moveTo(board.center);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('poser un pion le montre aussi aux joueurs', (tester) async {
    final api = await pumpGameMaster(tester);
    await openBoard(tester);

    expect(api.pushes, isEmpty);

    await dropToken(tester);

    expect(api.pushes, hasLength(1));
    // Le plateau entier, et non ce qui vient de changer : l'appareil du MJ
    // détient la vérité complète.
    expect(api.pushes.single.boards.single.tokens, startsWith('[{'));
  });

  testWidgets('changer de carte se voit aussi', (tester) async {
    final api = await pumpGameMaster(tester);
    await openBoard(tester);

    await tester.tap(find.text('Grille vierge').first);
    await tester.pumpAndSettle();

    expect(api.pushes, isNotEmpty);
    expect(api.pushes.last.boards.single.mapId, 'grille');
  });

  testWidgets('sans réseau, le plateau reste jouable', (tester) async {
    // L'appareil du MJ garde la vérité : une soirée dans une cave doit
    // continuer de marcher, et un plateau qui demanderait le réseau pour
    // déplacer un pion serait inutile là où on l'utilise.
    final api = await pumpGameMaster(tester);
    api.offline = true;
    await openBoard(tester);

    await dropToken(tester);

    expect(api.pushes, isEmpty);
    // Le pion est bien sur la carte malgré le refus du serveur.
    expect(find.byType(BoardPanel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('le réseau qui revient rattrape ce qui s’est joué sans lui',
      (tester) async {
    // Sinon un MJ ayant déplacé ses pions hors couverture les verrait figés
    // chez ses joueurs jusqu'à son geste suivant, qui peut ne jamais venir.
    final api = await pumpGameMaster(tester);
    api.offline = true;
    await openBoard(tester);
    await dropToken(tester);
    expect(api.pushes, isEmpty);

    api.offline = false;
    final container = ProviderScope.containerOf(
      tester.element(find.byType(BoardPanel)),
    );
    container.read(connectivityProvider.notifier).report(reachable: false);
    await tester.pump();
    container.read(connectivityProvider.notifier).report(reachable: true);
    await tester.pumpAndSettle();

    expect(api.pushes, hasLength(1));
  });

  testWidgets('une suite reprend le plateau de la séance qu’elle poursuit',
      (tester) async {
    final next = RemoteGameSession(
      id: 'session-2',
      tableId: 'table-1',
      title: 'Chapitre IV — La crypte',
      description: null,
      startsAt: now.add(const Duration(days: 9)),
      location: 'Chez Marie',
      status: 'scheduled',
      attendances: const [],
      myStatus: null,
      myCharacter: null,
      seriesId: 'session-1',
    );

    final api = await pumpGameMaster(
      tester,
      sessions: [session, next],
      sessionId: 'session-2',
      before: (dao) => dao.saveMap('gm-1', 'session-1', 'cave'),
    );
    await openBoard(tester);
    await dropToken(tester);

    final dao = SessionBoardDao(db);
    final series = BoardSet.decode((await dao.read('gm-1', 'session-1')).boards)!;
    expect(series.current.mapId, 'cave');
    expect(series.current.tokens, isNotEmpty);
    expect((await dao.read('gm-1', 'session-2')).boards, isNull);
    expect(api.pushes.single.boards.single.mapId, 'cave');
  });

  String? shownBoard(WidgetTester tester) => tester
      .widget<DropdownButton<String>>(find.byType(DropdownButton<String>))
      .value;

  Future<void> createBoard(WidgetTester tester, String name) async {
    await tester.tap(find.bySemanticsLabel('Nouveau plateau'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, name);
    await tester.tap(find.text('Créer'));
    await tester.pumpAndSettle();
  }

  testWidgets('un nouveau plateau est aussitôt celui que voit la table',
      (tester) async {
    final api = await pumpGameMaster(tester);
    await openBoard(tester);

    await createBoard(tester, 'La crypte');
    await dropToken(tester);

    final last = api.pushes.last;
    expect(last.boards.map((b) => b.name), ['Plateau principal', 'La crypte']);
    expect(last.boards[0].tokens, '[]');
    expect(last.boards[1].tokens, startsWith('[{'));
    expect(last.currentBoardId, last.boards[1].id);
  });

  testWidgets('choisir un plateau le montre à la table', (tester) async {
    final api = await pumpGameMaster(tester);
    await openBoard(tester);
    await createBoard(tester, 'La crypte');

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plateau principal').last);
    await tester.pumpAndSettle();

    expect(api.pushes.last.currentBoardId, 'principal');
    expect(shownBoard(tester), 'principal');
  });

  testWidgets('un plateau montré depuis un autre appareil est montré ici aussi',
      (tester) async {
    await pumpGameMaster(tester);
    await openBoard(tester);

    otherDevices.add(const RemoteBoardSet(
      boards: [
        RemoteBoardEntry(
          id: 'principal',
          name: 'Plateau principal',
          tokens: '[]',
          mapId: null,
        ),
        RemoteBoardEntry(
          id: 'crypte',
          name: 'La crypte',
          tokens: '[]',
          mapId: 'cave',
        ),
      ],
      currentBoardId: 'crypte',
      revision: 7,
    ));
    await tester.pumpAndSettle();

    expect(shownBoard(tester), 'crypte');
  });

  testWidgets('un appareil en retard reprend les plateaux du serveur',
      (tester) async {
    final api = await pumpGameMaster(
      tester,
      stored: const RemoteBoardSet(
        boards: [
          RemoteBoardEntry(
            id: 'manoir',
            name: 'Le manoir',
            tokens: '[]',
            mapId: null,
          ),
        ],
        currentBoardId: 'manoir',
        revision: 3,
      ),
    );
    await openBoard(tester);

    expect(find.text('Le manoir'), findsOneWidget);
    expect(find.text('Plateau principal'), findsNothing);
    expect(api.pushes, isEmpty);
  });
}
