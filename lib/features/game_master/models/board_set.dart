import 'dart:convert';

import '../../../data/remote/remote_table.dart';
import 'board_token.dart';

/// Le plateau unique d'avant, celui qu'une app sans plateaux multiples a
/// range et pousse. Le serveur le nomme de la meme facon : converti ici, il
/// se retrouve sous le meme id au lieu de se dedoubler.
const legacyBoardId = 'principal';
const legacyBoardName = 'Plateau principal';

/// Un des plateaux que le MJ prepare : une carte, ses pions, et un nom pour
/// s'y retrouver. Le nom ne quitte jamais le MJ.
class BoardEntry {
  const BoardEntry({
    required this.id,
    required this.name,
    this.tokens = const [],
    this.mapId,
  });

  factory BoardEntry.fromJson(Map<String, dynamic> json) => BoardEntry(
        id: json['id'] as String,
        name: json['name'] as String,
        tokens: BoardToken.decode(json['tokens'] as String? ?? '[]'),
        mapId: json['mapId'] as String?,
      );

  final String id;
  final String name;
  final List<BoardToken> tokens;

  /// Nul tant que le MJ n'a pas choisi : c'est au catalogue de decider du
  /// fond de carte par defaut.
  final String? mapId;

  BoardEntry copyWith({String? name, List<BoardToken>? tokens, String? mapId}) =>
      BoardEntry(
        id: id,
        name: name ?? this.name,
        tokens: tokens ?? this.tokens,
        mapId: mapId ?? this.mapId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'tokens': BoardToken.encode(tokens),
        'mapId': mapId,
      };
}

/// Tous les plateaux d'une suite de seances, et celui que la table regarde.
///
/// Range d'un bloc sur l'appareil et pousse d'un bloc au serveur, comme
/// l'etait le plateau seul : l'appareil du MJ en detient la verite, et une
/// difference perdue en route laisserait les deux s'ecarter.
class BoardSet {
  const BoardSet({
    required this.boards,
    required this.currentId,
    this.revision = 0,
    this.pending = false,
  }) : assert(boards.length > 0);

  /// Ce que rangeait l'appareil avant les plateaux multiples.
  factory BoardSet.legacy({String tokens = '[]', String? mapId}) => BoardSet(
        boards: [
          BoardEntry(
            id: legacyBoardId,
            name: legacyBoardName,
            tokens: BoardToken.decode(tokens),
            mapId: mapId,
          ),
        ],
        currentId: legacyBoardId,
      );

  factory BoardSet.fromRemote(RemoteBoardSet remote) => BoardSet(
        boards: [
          for (final board in remote.boards)
            BoardEntry(
              id: board.id,
              name: board.name,
              tokens: BoardToken.decode(board.tokens),
              mapId: board.mapId,
            ),
        ],
        currentId: remote.currentBoardId,
        revision: remote.revision,
      );

  /// Nul pour un texte qu'on ne sait pas relire : l'appelant retombe alors
  /// sur le plateau d'avant, plutot que sur rien.
  static BoardSet? decode(String? payload) {
    if (payload == null) return null;
    try {
      final json = jsonDecode(payload) as Map<String, dynamic>;
      final boards = [
        for (final board in json['boards'] as List<dynamic>)
          BoardEntry.fromJson((board as Map).cast<String, dynamic>()),
      ];
      if (boards.isEmpty) return null;
      return BoardSet(
        boards: boards,
        currentId: json['currentId'] as String,
        revision: json['revision'] as int? ?? 0,
        pending: json['pending'] as bool? ?? false,
      );
    } catch (_) {
      return null;
    }
  }

  final List<BoardEntry> boards;

  /// Le plateau que voient les joueurs et l'ecran de projection.
  final String currentId;

  /// La derniere ecriture que le serveur a confirmee, ou dont on a recu la
  /// nouvelle. Un message plus ancien que ce que l'on tient est ignore.
  final int revision;

  /// Vrai tant qu'un changement fait sur cet appareil n'a pas ete accepte
  /// par le serveur. Il prime alors sur ce qui en arrive.
  final bool pending;

  BoardEntry get current => byId(currentId) ?? boards.first;

  BoardEntry? byId(String id) =>
      boards.where((board) => board.id == id).firstOrNull;

  BoardSet _with({List<BoardEntry>? boards, String? currentId}) => BoardSet(
        boards: boards ?? this.boards,
        currentId: currentId ?? this.currentId,
        revision: revision,
        pending: pending,
      );

  BoardSet replace(BoardEntry entry) => _with(boards: [
        for (final board in boards) board.id == entry.id ? entry : board,
      ]);

  /// Le plateau ajoute devient le courant : le MJ le regarde pour le
  /// preparer, et la table voit ce que regarde le MJ.
  BoardSet add(BoardEntry entry) =>
      _with(boards: [...boards, entry], currentId: entry.id);

  /// Le dernier plateau ne s'enleve pas. Enlever le courant passe la table
  /// a son voisin de gauche, ou de droite s'il etait le premier.
  BoardSet remove(String id) {
    final index = boards.indexWhere((board) => board.id == id);
    if (index < 0 || boards.length == 1) return this;
    final rest = [...boards]..removeAt(index);
    return _with(
      boards: rest,
      currentId: id == currentId ? rest[index == 0 ? 0 : index - 1].id : null,
    );
  }

  BoardSet show(String id) => byId(id) == null ? this : _with(currentId: id);

  BoardSet markPending() => BoardSet(
        boards: boards,
        currentId: currentId,
        revision: revision,
        pending: true,
      );

  /// Le serveur a pris une ecriture. Elle n'efface l'attente que si rien n'a
  /// change depuis son envoi : sinon il reste ce changement-la a pousser.
  BoardSet confirmed(int revision, {bool stillPending = false}) => BoardSet(
        boards: boards,
        currentId: currentId,
        revision: revision,
        pending: stillPending,
      );

  /// « Plateau 2 », « Plateau 3 »… le premier nom libre.
  String nextName() {
    final names = {for (final board in boards) board.name};
    var index = boards.length + 1;
    while (names.contains('Plateau $index')) {
      index++;
    }
    return 'Plateau $index';
  }

  String encode() => jsonEncode({
        'boards': [for (final board in boards) board.toJson()],
        'currentId': currentId,
        'revision': revision,
        'pending': pending,
      });

  RemoteBoardSet toRemote() => RemoteBoardSet(
        boards: [
          for (final board in boards)
            RemoteBoardEntry(
              id: board.id,
              name: board.name,
              tokens: BoardToken.encode(board.tokens),
              mapId: board.mapId,
            ),
        ],
        currentBoardId: currentId,
        revision: revision,
      );
}
