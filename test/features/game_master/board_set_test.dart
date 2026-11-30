import 'package:flutter_test/flutter_test.dart';
import 'package:questbook/features/game_master/models/board_set.dart';

void main() {
  const crypt = BoardEntry(id: 'crypte', name: 'La crypte', mapId: 'cave');

  test('le plateau d’avant devient le plateau principal, et courant', () {
    final set = BoardSet.legacy(
      tokens: '[{"id":"a","kind":"character","color":"red","x":0.5,"y":0.5}]',
      mapId: 'grille',
    );

    expect(set.boards.single.id, legacyBoardId);
    expect(set.current.name, 'Plateau principal');
    expect(set.current.mapId, 'grille');
    expect(set.current.tokens, hasLength(1));
  });

  test('se relit tel qu’il a été rangé, attente comprise', () {
    final set = BoardSet.legacy().add(crypt).show('crypte').markPending();

    final read = BoardSet.decode(set.encode())!;

    expect(read.boards.map((b) => b.name), ['Plateau principal', 'La crypte']);
    expect(read.currentId, 'crypte');
    expect(read.current.mapId, 'cave');
    expect(read.pending, isTrue);
  });

  test('un texte illisible rend nul, pas un plateau vide', () {
    expect(BoardSet.decode(null), isNull);
    expect(BoardSet.decode('pas du json'), isNull);
    expect(BoardSet.decode('{"boards":[],"currentId":"x"}'), isNull);
  });

  test('un plateau ajouté devient celui que voit la table', () {
    expect(BoardSet.legacy().add(crypt).currentId, 'crypte');
  });

  test('supprimer le plateau courant montre son voisin, jamais le dernier', () {
    final set = BoardSet.legacy().add(crypt);

    final withoutCrypt = set.remove('crypte');
    expect(withoutCrypt.boards, hasLength(1));
    expect(withoutCrypt.currentId, legacyBoardId);

    final withoutFirst = set.show(legacyBoardId).remove(legacyBoardId);
    expect(withoutFirst.currentId, 'crypte');

    expect(BoardSet.legacy().remove(legacyBoardId).boards, hasLength(1));
  });

  test('propose le premier nom libre', () {
    final set = BoardSet.legacy().add(
      const BoardEntry(id: 'b', name: 'Plateau 2'),
    );

    expect(set.nextName(), 'Plateau 3');
  });

  test('une confirmation n’efface l’attente que si rien n’a changé depuis', () {
    final pending = BoardSet.legacy().markPending();

    expect(pending.confirmed(4).pending, isFalse);
    expect(pending.confirmed(4, stillPending: true).pending, isTrue);
    expect(pending.confirmed(4).revision, 4);
  });
}
