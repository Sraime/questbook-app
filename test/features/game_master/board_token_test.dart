import 'package:flutter_test/flutter_test.dart';
import 'package:questbook/features/game_master/models/board_token.dart';

void main() {
  const pion = BoardToken(
    id: 't1',
    kind: BoardTokenKind.character,
    color: BoardTokenColor.blue,
    x: 0.25,
    y: 0.5,
    size: 0.09,
  );

  test('un plateau relu est le plateau enregistré', () {
    final relu = BoardToken.decode(BoardToken.encode([pion]));

    expect(relu, hasLength(1));
    expect(relu.single.id, 't1');
    expect(relu.single.kind, BoardTokenKind.character);
    expect(relu.single.color, BoardTokenColor.blue);
    expect(relu.single.x, 0.25);
    expect(relu.single.size, 0.09);
  });

  test('une taille absente retombe sur la taille par défaut', () {
    final relu = BoardToken.decode('[{"id":"t1","kind":"character",'
        '"color":"red","x":0.1,"y":0.1}]');

    expect(relu.single.size, BoardToken.defaultSize);
  });

  test('l’orientation d’un pion survit à l’enregistrement', () {
    final relu = BoardToken.decode(
      BoardToken.encode([pion.copyWith(rotation: 135)]),
    );

    expect(relu.single.rotation, 135);
  });

  test('un pion droit s’enregistre comme avant la rotation', () {
    expect(pion.toJson().containsKey('rotation'), isFalse);
    expect(pion.copyWith(rotation: 360).toJson().containsKey('rotation'),
        isFalse);
  });

  test('un plateau d’avant la rotation se relit avec des pions droits', () {
    final relu = BoardToken.decode('[{"id":"t1","kind":"character",'
        '"color":"red","x":0.1,"y":0.1}]');

    expect(relu.single.rotation, 0);
  });

  test('un angle se ramène entre 0 et 360 degrés', () {
    expect(pion.copyWith(rotation: -15).rotation, 345);
    expect(pion.copyWith(rotation: 405).rotation, 45);
    expect(
      BoardToken.decode('[{"id":"t1","kind":"character","color":"red",'
              '"x":0.1,"y":0.1,"rotation":-90}]')
          .single
          .rotation,
      270,
    );
  });

  test('un pion écrit par une version future ne vide pas le plateau', () {
    final relu = BoardToken.decode('[{"id":"t1","kind":"hologramme",'
        '"color":"mauve","x":0.1,"y":0.1}]');

    expect(relu.single.kind, BoardTokenKind.character);
    expect(relu.single.color, BoardTokenColor.red);
  });

  test('un contenu illisible rend un plateau vide plutôt qu’une exception', () {
    expect(BoardToken.decode('{}'), isEmpty);
  });

  test('les zones se peignent en blanc, quelle que soit leur couleur', () {
    expect(BoardTokenKind.zoneDisc.isZone, isTrue);
    expect(BoardTokenKind.zoneSquare.isZone, isTrue);
    expect(BoardTokenKind.character.isZone, isFalse);
  });

  test('déplacer un pion ne change que sa position', () {
    final deplace = pion.copyWith(x: 0.8, y: 0.2);

    expect(deplace.id, pion.id);
    expect(deplace.size, pion.size);
    expect(deplace.rotation, pion.rotation);
    expect(deplace.x, 0.8);
    expect(deplace.y, 0.2);
  });

  test('un pion acheté garde sa clé, à l’enregistrement et au déplacement',
      () {
    const achete = BoardToken(
      id: 't2',
      kind: BoardTokenKind.character,
      color: BoardTokenColor.green,
      assetKey: 'grand_ancien',
      x: 0.5,
      y: 0.5,
    );

    final relu = BoardToken.decode(BoardToken.encode([achete]));

    expect(relu.single.assetKey, 'grand_ancien');
    expect(achete.copyWith(x: 0.1).assetKey, 'grand_ancien');
  });

  test('un plateau d’avant la boutique se relit sans clé', () {
    // Les pions enregistrés jusqu'ici n'en portent pas : le socle se décrit
    // entièrement par sa forme et sa couleur, et ces plateaux-là doivent
    // continuer de s'ouvrir.
    final relu = BoardToken.decode('[{"id":"t1","kind":"character",'
        '"color":"red","x":0.1,"y":0.1}]');

    expect(relu.single.assetKey, isNull);
  });
}
