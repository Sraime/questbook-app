import 'package:flutter_test/flutter_test.dart';
import 'package:questbook/data/remote/remote_table.dart';
import 'package:questbook/features/tables/widgets/session_form.dart';

/// Ce que le formulaire propose de poursuivre : la dernière soirée jouée de
/// chaque suite, et rien d'autre.
void main() {
  final now = DateTime(2026, 11, 29, 22);

  RemoteGameSession at(
    String id, {
    required int daysAgo,
    String? seriesId,
    String status = 'scheduled',
  }) =>
      RemoteGameSession(
        id: id,
        tableId: 'table-1',
        title: id,
        description: null,
        startsAt: now.subtract(Duration(days: daysAgo)),
        location: 'Chez Marie',
        status: status,
        attendances: const [],
        myStatus: null,
        myCharacter: null,
        seriesId: seriesId,
      );

  test('ne propose rien à une table qui n’a encore rien joué', () {
    expect(continuableSessions([at('demain', daysAgo: -1)], now: now), isEmpty);
  });

  test('propose la plus récente de chaque suite, la plus récente d’abord', () {
    final picked = continuableSessions(
      [
        at('a1', daysAgo: 30),
        at('a2', daysAgo: 20, seriesId: 'a1'),
        at('a3', daysAgo: -5, seriesId: 'a1'),
        at('b1', daysAgo: 10),
        at('annulee', daysAgo: 2, status: 'cancelled'),
      ],
      now: now,
    );

    expect(picked.map((s) => s.id), ['b1', 'a2']);
  });
}
