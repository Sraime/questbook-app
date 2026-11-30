import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

@DataClassName('GameSystemRow')
class GameSystems extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// JSON-encoded `List<String>` of suggested occupations for this system.
  TextColumn get occupationSuggestions => text().withDefault(const Constant('[]'))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CharacterRow')
class Characters extends Table {
  TextColumn get id => text()();
  TextColumn get systemId => text().references(GameSystems, #id)();
  TextColumn get name => text()();
  TextColumn get occupation => text().nullable()();
  TextColumn get description => text().nullable()();
  IntColumn get level => integer().withDefault(const Constant(1))();
  DateTimeColumn get createdAt => dateTime()();

  /// Drives last-write-wins against the API: every local mutation bumps it,
  /// and the server keeps whichever side carries the later value.
  /// The epoch default only exists so the v1 → v2 `ALTER TABLE ADD COLUMN`
  /// stays a constant expression; the migration immediately backfills it
  /// from [createdAt].
  DateTimeColumn get updatedAt =>
      dateTime().withDefault(Constant(DateTime.fromMillisecondsSinceEpoch(0)))();

  /// Tombstone. Rows are kept after a delete so the deletion can be pushed to
  /// the API and replicated to the user's other devices.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// Set on every local write, cleared once the API has acknowledged the push.
  /// Defaults to true so characters created before this feature existed are
  /// uploaded on the first sign-in.
  BoolColumn get needsSync => boolean().withDefault(const Constant(true))();

  /// Counts local writes, and nothing else. Never sent anywhere.
  ///
  /// It answers one question, asked once the server has acknowledged a push:
  /// *has the player edited this sheet since I read it?* [updatedAt] cannot
  /// answer it — Drift stores a date to the second, and two taps on a gauge
  /// land in the same one. Clearing the flag on that basis would strand the
  /// second tap on the device until some later edit happened to push it.
  IntColumn get revision => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Small key/value store for synchronisation bookkeeping: the incremental pull
/// cursor and the id of the account the local data belongs to.
@DataClassName('SyncMetadataRow')
class SyncMetadata extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// The last answer the API gave for a given request, kept so the tables tab
/// still has something to show without a network.
///
/// Deliberately opaque: the payload is the raw JSON envelope, replayed through
/// the very same `fromJson` the live path uses. Mirroring the server's shape
/// into columns would mean migrating this table every time the API grows a
/// field, for a cache that is only ever read.
@DataClassName('RemoteCacheRow')
class RemoteCache extends Table {
  TextColumn get key => text()();

  /// The account the entry belongs to. Another user signing in on the device
  /// must never be shown the previous one's tables.
  TextColumn get accountId => text()();
  TextColumn get payload => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Stores 'characteristic' or 'skill' — see domain/models/character_stat.dart's
/// StatKind, mapped to/from this text value in LocalCharacterRepository.
@DataClassName('CharacterStatRow')
class CharacterStats extends Table {
  TextColumn get id => text()();
  TextColumn get characterId =>
      text().references(Characters, #id, onDelete: KeyAction.cascade)();
  TextColumn get kind => text()();
  TextColumn get key => text()();
  TextColumn get label => text()();
  IntColumn get value => integer()();
  TextColumn get base => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Stores the resource's tone as text ('neutral'/'danger'/…) — see
/// domain/models/tone.dart's Tone, mapped in LocalCharacterRepository.
@DataClassName('CharacterResourceRow')
class CharacterResources extends Table {
  TextColumn get id => text()();
  TextColumn get characterId =>
      text().references(Characters, #id, onDelete: KeyAction.cascade)();
  TextColumn get key => text()();
  TextColumn get label => text()();
  IntColumn get current => integer()();
  IntColumn get max => integer()();
  TextColumn get tone => text().withDefault(const Constant('neutral'))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('InventoryItemRow')
class InventoryItems extends Table {
  TextColumn get id => text()();
  TextColumn get characterId =>
      text().references(Characters, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  IntColumn get qty => integer().withDefault(const Constant(1))();
  TextColumn get weight => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Full copy of a scenario the user asked to keep on the device, so the
/// rundown and annexes stay readable without a network.
@DataClassName('DownloadedScenarioRow')
class DownloadedScenarios extends Table {
  TextColumn get scenarioId => text()();
  TextColumn get accountId => text()();
  TextColumn get payload => text()();
  DateTimeColumn get downloadedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {scenarioId, accountId};
}

/// Ce que le MJ a posé sur le plateau d'une session, et ce qu'il s'est noté.
///
/// Reste sur l'appareil : le plateau se manipule pion par pion pendant la
/// partie, souvent loin d'un réseau fiable, et il ne regarde que le MJ. Le
/// jour où un joueur devra le voir, il faudra le faire remonter à l'API.
@DataClassName('SessionBoardRow')
class SessionBoards extends Table {
  TextColumn get sessionId => text()();

  /// Le compte à qui appartient le plateau. Un autre MJ qui se connecte sur
  /// la même tablette ne doit pas hériter de ses pions ni de ses notes.
  TextColumn get accountId => text()();

  /// Les pions, encodés par [BoardToken.encode].
  TextColumn get tokens => text().withDefault(const Constant('[]'))();
  TextColumn get notes => text().withDefault(const Constant(''))();

  /// Le fond de carte choisi. Nul tant que le MJ n'a rien changé : le
  /// catalogue décide alors du défaut, et renommer une carte ne laisse pas
  /// une session devant un plateau vide.
  TextColumn get mapId => text().nullable()();

  /// Tous les plateaux de la suite, encodes par `BoardSet.encode`. Nul tant
  /// que le MJ n'a connu qu'un plateau : `tokens` et `mapId` le portent alors,
  /// et l'ecran les convertit a la premiere ouverture.
  TextColumn get boards => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {sessionId, accountId};
}

@DriftDatabase(
  tables: [
    GameSystems,
    Characters,
    CharacterStats,
    CharacterResources,
    InventoryItems,
    SyncMetadata,
    RemoteCache,
    DownloadedScenarios,
    SessionBoards,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(driftDatabase(name: 'questbook'));

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 9;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(characters, characters.updatedAt);
            await m.addColumn(characters, characters.deletedAt);
            await m.addColumn(characters, characters.needsSync);
            await m.createTable(syncMetadata);
            // Characters that predate synchronisation have never been edited
            // as far as the API is concerned, so their creation date is the
            // most honest "last modified" value available.
            await customStatement(
              'UPDATE characters SET updated_at = created_at',
            );
          }
          if (from < 3) {
            // Tables became a shared, server-owned feature: they are no longer
            // stored on the device at all. The rows held nothing but a local
            // mockup, so there is nothing to migrate out of them.
            await m.deleteTable('game_tables');
          }
          if (from < 4) {
            // Tables come back to the device, but as a read-only copy of what
            // the server last said — not as the local mockup dropped in v3.
            await m.createTable(remoteCache);
          }
          if (from < 5) {
            await m.createTable(downloadedScenarios);
          }
          if (from < 6) {
            await m.createTable(sessionBoards);
          }
          // Seulement pour qui a déjà la table : la créer ci-dessus la dote
          // de la colonne, et l'ajouter une seconde fois échouerait.
          if (from == 6) {
            await m.addColumn(sessionBoards, sessionBoards.mapId);
          }
          if (from < 8) {
            // Toutes les fiches repartent de zéro : le compteur ne vaut que
            // comparé à lui-même, et rien n'est en vol pendant une migration.
            await m.addColumn(characters, characters.revision);
          }
          // Meme precaution que pour `mapId` : une table creee plus haut a
          // deja la colonne.
          if (from >= 6 && from < 9) {
            await m.addColumn(sessionBoards, sessionBoards.boards);
          }
        },
      );
}
