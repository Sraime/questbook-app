import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:questbook/app/remote_providers.dart';
import 'package:questbook/data/remote/api_exception.dart';
import 'package:questbook/data/remote/remote_scenario.dart';
import 'package:questbook/data/remote/remote_shop_item.dart';
import 'package:questbook/data/remote/shop_api.dart';
import 'package:questbook/design_system/components/qb_button.dart';
import 'package:questbook/design_system/components/qb_chip.dart';
import 'package:questbook/design_system/components/qb_icon_button.dart';
import 'package:questbook/design_system/components/qb_search_field.dart';
import 'package:questbook/features/scenarios/providers/scenario_providers.dart';
import 'package:questbook/features/tables/providers/table_providers.dart';
import 'package:questbook/features/shop/shop_item_screen.dart';
import 'package:questbook/features/shop/shop_screen.dart';

/// Stands in for the API so the shop can be exercised without a server. The
/// purchase flips `owned`, exactly as the real one does.
class _FakeShopApi implements ShopApi {
  _FakeShopApi(this._items);

  List<RemoteShopItemDetail> _items;
  int purchases = 0;
  ApiException? failPurchaseWith;

  /// Ce qui est a la une. Tout, faute de mieux : la plupart des tests parlent
  /// de l'article, pas du rayon ou il se trouve.
  Set<String>? pinned;

  /// Les cles d'asset que le serveur sait etre des cartes.
  Set<String> mapKeys = {};

  final browsed = <({ShopCategory category, String query, int offset})>[];

  @override
  Future<ShopPage> browse(
    ShopCategory category, {
    String query = '',
    int offset = 0,
    int limit = ShopApi.pageSize,
  }) async {
    browsed.add((category: category, query: query, offset: offset));
    bool isMap(RemoteShopItem item) => mapKeys.contains(item.assetKey);
    final needle = _fold(query);
    final shelf = _items.where((item) {
      final inCategory = switch (category) {
        ShopCategory.featured => pinned?.contains(item.id) ?? true,
        ShopCategory.token => item.type == ShopItemType.asset && !isMap(item),
        ShopCategory.map => item.type == ShopItemType.asset && isMap(item),
        ShopCategory.scenario => item.type == ShopItemType.scenario,
        ShopCategory.bundle => item.type == ShopItemType.bundle,
      };
      return inCategory &&
          (category == ShopCategory.featured ||
              _fold(item.title).contains(needle));
    }).toList();
    final end = offset + limit;
    return ShopPage(
      items: shelf.skip(offset).take(limit).toList(),
      total: shelf.length,
      nextOffset: end < shelf.length ? end : null,
    );
  }

  static String _fold(String text) => text
      .toLowerCase()
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[àâ]'), 'a')
      .trim();

  @override
  Future<dynamic> listRaw() async => {'items': const []};

  @override
  Future<RemoteShopItemDetail> get(String id) async =>
      _items.firstWhere((item) => item.id == id);

  @override
  Future<Uint8List> image(String id) async => Uint8List(0);

  @override
  Future<RemoteShopItemDetail> purchase(String id) async {
    purchases++;
    if (failPurchaseWith case final failure?) throw failure;

    _items = [
      for (final item in _items)
        if (item.id == id) _ownedCopy(item) else item,
    ];
    return _items.firstWhere((item) => item.id == id);
  }

  /// The code each coupon answers to, and the article it gives.
  final coupons = <String, String>{};
  ApiException? failRedeemWith;
  final redeemedCodes = <String>[];

  @override
  Future<RedeemedCoupon> redeemCoupon(String code) async {
    redeemedCodes.add(code);
    if (failRedeemWith case final failure?) throw failure;

    final id = coupons[code]!;
    final alreadyOwned = _items.firstWhere((item) => item.id == id).owned;
    _items = [
      for (final item in _items)
        if (item.id == id) _ownedCopy(item) else item,
    ];
    return RedeemedCoupon(
      item: _items.firstWhere((item) => item.id == id),
      alreadyOwned: alreadyOwned,
    );
  }
}

RemoteShopItemDetail _item({
  String id = 'item-1',
  String title = 'Le Grand Ancien',
  ShopItemType type = ShopItemType.asset,
  int priceCents = 0,
  bool owned = false,
}) {
  return RemoteShopItemDetail(
    id: id,
    title: title,
    type: type,
    priceCents: priceCents,
    imageKey: 'logo_mark',
    assetKey: 'grand_ancien',
    owned: owned,
    description: 'Le pion qui porte l’emblème de Questbook.',
    scenarioId: null,
  );
}

RemoteShopItemDetail _scenarioItem({
  String id = 'item-2',
  String title = 'Le Dernier Train de Nuit',
  bool owned = false,
}) {
  return RemoteShopItemDetail(
    id: id,
    title: title,
    type: ShopItemType.scenario,
    priceCents: 0,
    imageKey: 'scroll',
    assetKey: null,
    owned: owned,
    description: 'Un wagon-lit entre Paris et Marseille, une porte fermée de '
        'l’intérieur, et un passager qui n’est jamais descendu.',
    scenarioId: 'sc-1',
  );
}

const _downloaded = RemoteScenarioDetail(
  id: 'sc-1',
  title: 'Le Dernier Train de Nuit',
  description: 'Un wagon-lit entre Paris et Marseille.',
  minRecommendedPlayers: 3,
  maxRecommendedPlayers: 5,
  averageDurationMinutes: 210,
  context: 'Gare de Lyon, novembre 1926.',
  rundownMarkdown: '## Mise en place',
  npcs: [],
  clues: [],
);

RemoteShopItemDetail _ownedCopy(RemoteShopItemDetail item) =>
    RemoteShopItemDetail(
      id: item.id,
      title: item.title,
      type: item.type,
      priceCents: item.priceCents,
      imageKey: item.imageKey,
      assetKey: item.assetKey,
      owned: true,
      description: item.description,
      scenarioId: item.scenarioId,
      contents: [
        for (final entry in item.contents)
          RemoteBundleEntry(
            isScenario: entry.isScenario,
            title: entry.title,
            itemId: entry.itemId,
            assetKey: entry.assetKey,
            scenarioId: entry.scenarioId,
            owned: true,
          ),
      ],
    );

/// Deux scénarios et un pion, dont un scénario que le lecteur a déjà.
RemoteShopItemDetail _bundle({bool owned = false}) {
  return RemoteShopItemDetail(
    id: 'bundle-1',
    title: 'Le Phare, au complet',
    type: ShopItemType.bundle,
    priceCents: 0,
    imageKey: 'bundle',
    assetKey: null,
    owned: owned,
    description: 'Le scénario, sa suite et le gardien du phare.',
    scenarioId: null,
    contents: [
      const RemoteBundleEntry(
        isScenario: false,
        title: 'Le gardien',
        itemId: 'item-gardien',
        assetKey: 'gardien',
        scenarioId: null,
        owned: false,
      ),
      RemoteBundleEntry(
        isScenario: true,
        title: 'Le Phare de Kerloc’h',
        itemId: null,
        assetKey: null,
        scenarioId: 'sc-phare',
        owned: owned,
      ),
      const RemoteBundleEntry(
        isScenario: true,
        title: 'Le Retour du gardien',
        itemId: null,
        assetKey: null,
        scenarioId: 'sc-retour',
        owned: true,
      ),
    ],
  );
}

/// La pastille d'un rayon : la une en reprend les mots dans ses titres de
/// section.
Finder _chip(String label) => find.widgetWithText(QBChip, label);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<_FakeShopApi> pumpShop(
    WidgetTester tester, {
    required List<RemoteShopItemDetail> items,
    bool online = true,
    String at = '/boutique',
    RemoteScenarioDetail? onDevice,
    Set<String>? pinned,
  }) async {
    final api = _FakeShopApi(items)..pinned = pinned;

    // Scaffold comme dans la coquille de l'app : sans lui le toast n'a pas de
    // messager à qui se confier, et l'achat lèverait une erreur ici alors
    // qu'il passe en vrai.
    final router = GoRouter(
      initialLocation: at,
      routes: [
          GoRoute(
          path: '/boutique',
          builder: (context, state) => const Scaffold(body: ShopScreen()),
          routes: [
            GoRoute(
              path: ':id',
              builder: (context, state) => Scaffold(
                body: ShopItemScreen(itemId: state.pathParameters['id']!),
              ),
            ),
          ],
        ),
        GoRoute(
          path: '/scenarios/:id',
          builder: (context, state) => const Scaffold(body: Text('Le déroulé')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          shopApiProvider.overrideWithValue(api),
          isSignedInProvider.overrideWithValue(true),
          canWriteProvider.overrideWithValue(online),
          // Ce qui est déjà sur l'appareil, sans base locale : le téléchargement
          // écrit ailleurs, et c'est l'état affiché qui se vérifie ici.
          downloadedScenarioProvider.overrideWith((ref, id) async => onDevice),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    return api;
  }

  testWidgets('a card shows the picture, title and price — no more',
      (tester) async {
    await pumpShop(tester, items: [_item()]);

    expect(find.text('Le Grand Ancien'), findsOneWidget);
    expect(find.text('0 €'), findsOneWidget);
    // Le rayon dit déjà ce qu'on regarde : la nature attend la page.
    expect(find.text('Asset'), findsNothing);
    expect(find.text('Personnage'), findsNothing);
    // La description appartient à la page de l'article, où il y a la place
    // de la lire.
    expect(find.textContaining('emblème'), findsNothing);
  });

  testWidgets('says so rather than showing an empty shelf', (tester) async {
    await pumpShop(tester, items: []);

    expect(
      find.text('Rien à la une pour le moment : parcours les rayons ci-dessus.'),
      findsOneWidget,
    );

    await tester.tap(_chip('Pions'));
    await tester.pumpAndSettle();

    expect(find.text('Rien en rayon pour le moment.'), findsOneWidget);
  });

  group('rayons', () {
    final items = [
      _item(id: 'ancien', title: 'Le Grand Ancien'),
      _item(id: 'goule', title: 'Une goule'),
      _item(id: 'clairiere', title: 'La Clairière'),
      _scenarioItem(),
      _bundle(),
    ];

    testWidgets('la boutique s’ouvre sur la une, sans champ de recherche',
        (tester) async {
      final api = await pumpShop(
        tester,
        items: items,
        pinned: {'goule', 'item-2'},
      );

      expect(api.browsed.single.category, ShopCategory.featured);
      expect(find.text('Une goule'), findsOneWidget);
      expect(find.text('Le Dernier Train de Nuit'), findsOneWidget);
      expect(find.text('Le Grand Ancien'), findsNothing);
      expect(find.text('Le Phare, au complet'), findsNothing);
      expect(find.byType(QBSearchField), findsNothing);
    });

    testWidgets('un rayon ne montre que sa nature, et se fouille',
        (tester) async {
      final api = await pumpShop(tester, items: items, pinned: {});

      await tester.tap(_chip('Pions'));
      await tester.pumpAndSettle();

      expect(find.text('Le Grand Ancien'), findsOneWidget);
      expect(find.text('Une goule'), findsOneWidget);
      expect(find.text('Le Dernier Train de Nuit'), findsNothing);
      expect(find.byType(QBSearchField), findsOneWidget);

      await tester.enterText(find.byType(QBSearchField), 'clairiere');
      // Rien ne part tant qu'on tape.
      await tester.pump(const Duration(milliseconds: 100));
      expect(api.browsed.last.query, '');
      await tester.pumpAndSettle(const Duration(milliseconds: 400));

      expect(api.browsed.last, (
        category: ShopCategory.token,
        query: 'clairiere',
        offset: 0,
      ));
      expect(find.text('La Clairière'), findsOneWidget);
      expect(find.text('Le Grand Ancien'), findsNothing);
      expect(find.text('1 article'), findsOneWidget);
    });

    testWidgets('une recherche vide le dit', (tester) async {
      await pumpShop(tester, items: items, pinned: {});

      await tester.tap(_chip('Scénarios'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(QBSearchField), 'vampire');
      await tester.pumpAndSettle(const Duration(milliseconds: 400));

      expect(
        find.text('Aucun article ne correspond à « vampire ».'),
        findsOneWidget,
      );
    });

    testWidgets('revenir à la une oublie la recherche, sans l’effacer',
        (tester) async {
      final api = await pumpShop(tester, items: items, pinned: {'goule'});

      await tester.tap(_chip('Pions'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(QBSearchField), 'ancien');
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      await tester.tap(_chip('À la une'));
      await tester.pumpAndSettle();

      expect(api.browsed.last.category, ShopCategory.featured);
      expect(find.text('Une goule'), findsOneWidget);

      await tester.tap(_chip('Pions'));
      await tester.pumpAndSettle();
      expect(find.text('Le Grand Ancien'), findsOneWidget);
      expect(find.text('Une goule'), findsNothing);
    });

    testWidgets('les cartes ont leur rayon, que le serveur distingue',
        (tester) async {
      final api = await pumpShop(tester, items: items, pinned: {});
      api.mapKeys = {'grand_ancien'};

      await tester.tap(_chip('Cartes'));
      await tester.pumpAndSettle();

      // Le faux donne la même clé à tous les pions : tous passent pour des
      // cartes, ce qui suffit à voir que l'écran affiche ce qu'on lui rend.
      expect(api.browsed.last.category, ShopCategory.map);
      expect(find.text('Le Grand Ancien'), findsOneWidget);
      expect(find.text('Le Dernier Train de Nuit'), findsNothing);
    });

    testWidgets('un long rayon se charge page par page', (tester) async {
      final many = [
        for (var i = 0; i < ShopApi.pageSize + 5; i++)
          _item(id: 'pion-$i', title: 'Pion ${i.toString().padLeft(2, '0')}'),
      ];
      final api = await pumpShop(tester, items: many, pinned: {});

      await tester.tap(_chip('Pions'));
      await tester.pumpAndSettle();
      expect(
        api.browsed.where((call) => call.category == ShopCategory.token),
        hasLength(1),
      );

      await tester.scrollUntilVisible(
        find.text('Pion ${ShopApi.pageSize + 4}'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(api.browsed.last, (
        category: ShopCategory.token,
        query: '',
        offset: ShopApi.pageSize,
      ));
      expect(find.text('Voir plus'), findsNothing);
    });
  });

  testWidgets('opening an article tells the rest', (tester) async {
    await pumpShop(tester, items: [_item()]);

    await tester.tap(find.text('Le Grand Ancien'));
    await tester.pumpAndSettle();

    expect(find.textContaining('emblème'), findsOneWidget);
    expect(find.text('Obtenir'), findsOneWidget);
  });

  testWidgets('buying marks it owned, withdraws the offer and says so',
      (tester) async {
    final api = await pumpShop(
      tester,
      items: [_item()],
      at: '/boutique/item-1',
    );

    await tester.tap(find.text('Obtenir'));
    await tester.pumpAndSettle();

    expect(api.purchases, 1);
    expect(find.text('Possédé'), findsOneWidget);
    expect(find.text('Obtenir'), findsNothing);
    expect(find.textContaining('est à toi'), findsWidgets);
  });

  testWidgets('an article already held is not offered again', (tester) async {
    await pumpShop(
      tester,
      items: [_item(owned: true)],
      at: '/boutique/item-1',
    );

    expect(find.text('Possédé'), findsOneWidget);
    expect(find.text('Obtenir'), findsNothing);
    // Ce qu'il coûtait n'intéresse plus personne une fois qu'il est à vous.
    expect(find.text('0 €'), findsNothing);
  });

  testWidgets('offline, the offer waits like every other write',
      (tester) async {
    await pumpShop(
      tester,
      items: [_item()],
      online: false,
      at: '/boutique/item-1',
    );

    final button = find.text('Obtenir');
    expect(button, findsOneWidget);

    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.text('Possédé'), findsNothing);
  });

  testWidgets('a refused purchase surfaces the reason', (tester) async {
    final api = await pumpShop(
      tester,
      items: [_item(priceCents: 499)],
      at: '/boutique/item-1',
    );
    api.failPurchaseWith = const ApiException(
      code: 'BAD_REQUEST',
      message: 'Payment is not available yet',
      statusCode: 400,
    );

    await tester.tap(find.text('Obtenir'));
    await tester.pumpAndSettle();

    expect(find.text('Payment is not available yet'), findsOneWidget);
    expect(find.text('Possédé'), findsNothing);
  });

  group('coupon', () {
    final couponButton = find.byWidgetPredicate(
      (widget) => widget is QBIconButton && widget.label == 'Utiliser un coupon',
    );

    Future<void> typeCoupon(WidgetTester tester, String code) async {
      await tester.tap(couponButton);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), code);
      await tester.tap(find.text('Valider'));
      await tester.pumpAndSettle();
    }

    testWidgets('gives the article, says so, and opens its page',
        (tester) async {
      final api = await pumpShop(
        tester,
        items: [_item(priceCents: 499), _scenarioItem()],
      );
      api.coupons['NOEL-2026'] = 'item-2';

      await typeCoupon(tester, ' NOEL-2026 ');

      expect(api.redeemedCodes, ['NOEL-2026']);
      expect(find.text('Utiliser un coupon'), findsNothing);
      expect(
        find.text('Coupon validé : « Le Dernier Train de Nuit » est à toi.'),
        findsOneWidget,
      );
      // La page de l'article, où l'aventure se télécharge.
      expect(find.text('Possédé'), findsOneWidget);
      expect(find.text('Télécharger'), findsOneWidget);
    });

    testWidgets('keeps the dialog open on a refusal, with the reason',
        (tester) async {
      final api = await pumpShop(tester, items: [_item()]);
      api.failRedeemWith = const ApiException(
        code: 'CONFLICT',
        message: 'Ce coupon a expiré.',
        statusCode: 409,
      );

      await typeCoupon(tester, 'NOEL-2025');

      expect(find.text('Ce coupon a expiré.'), findsOneWidget);
      expect(find.text('Utiliser un coupon'), findsWidgets);
      expect(find.text('Valider'), findsOneWidget);
    });

    testWidgets('asks for a code rather than sending an empty one',
        (tester) async {
      final api = await pumpShop(tester, items: [_item()]);

      await typeCoupon(tester, '   ');

      expect(find.text('Saisis le code de ton coupon.'), findsOneWidget);
      expect(api.redeemedCodes, isEmpty);
    });

    testWidgets('an article already owned is shown, not obtained twice',
        (tester) async {
      final api = await pumpShop(tester, items: [_item(owned: true)]);
      api.coupons['NOEL-2026'] = 'item-1';

      await typeCoupon(tester, 'NOEL-2026');

      expect(find.text('Tu possèdes déjà « Le Grand Ancien ».'), findsOneWidget);
      expect(find.text('Possédé'), findsOneWidget);
    });

    testWidgets('cannot be used offline', (tester) async {
      await pumpShop(tester, items: [_item()], online: false);

      await tester.tap(couponButton);
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsNothing);
    });
  });

  testWidgets('a price is written in euros, never as bare cents',
      (tester) async {
    await pumpShop(tester, items: [_item(priceCents: 499)]);

    expect(find.text('4,99 €'), findsOneWidget);
  });

  testWidgets('a round price drops the centimes', (tester) async {
    await pumpShop(tester, items: [_item(priceCents: 500)]);

    expect(find.text('5 €'), findsOneWidget);
  });

  testWidgets('les pions et les scénarios ont chacun leur rayon',
      (tester) async {
    await pumpShop(tester, items: [_item(), _scenarioItem()]);

    // Une fois en pastille, une fois en titre de section sur la une.
    expect(find.text('Pions'), findsNWidgets(2));
    // Le mot du produit, et celui de l'écran où on les retrouve : on
    // n'achète pas une « aventure » pour la relire sous « Scénarios ».
    expect(find.text('Scénarios'), findsNWidgets(2));
    expect(find.text('Aventures'), findsNothing);
  });

  testWidgets('un scénario se lit en rayon, un pion ne se lit pas',
      (tester) async {
    // On n'achète pas un scénario sur un dessin : sa rangée dit de quoi il
    // parle, là où une vignette de pion garde sa description pour sa page.
    await pumpShop(tester, items: [_item(), _scenarioItem()]);

    expect(find.textContaining('un passager qui n’est jamais descendu'),
        findsOneWidget);
    expect(find.textContaining('emblème'), findsNothing);
  });

  testWidgets('un scénario prend toute la largeur, un pion un tiers',
      (tester) async {
    await pumpShop(tester, items: [_item(), _scenarioItem()]);

    final row = tester.getRect(find.text('Le Dernier Train de Nuit'));
    final tile = tester.getRect(find.text('Le Grand Ancien'));

    expect(row.width, greaterThan(tile.width * 2));
  });

  testWidgets('acheter un scénario laisse place à son téléchargement',
      (tester) async {
    // Pour éviter au joueur d'aller la chercher dans le menu des scénarios.
    final api = await pumpShop(
      tester,
      items: [_scenarioItem()],
      at: '/boutique/item-2',
    );

    await tester.tap(find.text('Obtenir'));
    await tester.pumpAndSettle();

    expect(api.purchases, 1);
    expect(find.text('Obtenir'), findsNothing);
    expect(find.widgetWithText(QBButton, 'Télécharger'), findsOneWidget);
    // Le texte des assets n'a rien à faire là : un scénario ne se retrouve
    // pas parmi les pions.
    expect(find.textContaining('parmi tes assets'), findsNothing);
  });

  testWidgets('un scénario déjà sur l’appareil s’ouvre depuis la boutique',
      (tester) async {
    await pumpShop(
      tester,
      items: [_scenarioItem(owned: true)],
      at: '/boutique/item-2',
      onDevice: _downloaded,
    );

    expect(find.widgetWithText(QBButton, 'Télécharger'), findsNothing);

    await tester.tap(find.widgetWithText(QBButton, 'Ouvrir'));
    await tester.pumpAndSettle();

    expect(find.text('Le déroulé'), findsOneWidget);
  });

  testWidgets('hors ligne, le téléchargement reste offert comme dans Scénarios',
      (tester) async {
    // La même action refusée d'un côté et offerte de l'autre ferait passer
    // l'un des deux écrans pour cassé.
    await pumpShop(
      tester,
      items: [_scenarioItem(owned: true)],
      at: '/boutique/item-2',
      online: false,
    );

    final button = tester.widget<QBButton>(
      find.widgetWithText(QBButton, 'Télécharger'),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('les bundles ont leur rayon, en pleine largeur', (tester) async {
    await pumpShop(tester, items: [_item(), _scenarioItem(), _bundle()]);

    expect(find.text('Bundles'), findsNWidgets(2));
    expect(find.textContaining('sa suite et le gardien'), findsOneWidget);
    // Un bundle n'est pas un pion de plus.
    final pions = tester.getTopLeft(find.text('Pions').last);
    final bundle = tester.getTopLeft(find.text('Le Phare, au complet'));
    expect(bundle.dy, lessThan(pions.dy));
  });

  testWidgets('un bundle dit ce qu’il contient, et ce qu’on a déjà',
      (tester) async {
    await pumpShop(tester, items: [_bundle()], at: '/boutique/bundle-1');

    expect(find.text('Contenu'), findsOneWidget);
    expect(find.text('Le gardien', findRichText: true), findsOneWidget);
    expect(find.text('Le Phare de Kerloc’h', findRichText: true), findsOneWidget);
    // Seul le scénario déjà possédé le dit, à la suite de son nom.
    expect(
      find.text('Le Retour du gardien (possédé)', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('(possédé)', findRichText: true), findsOneWidget);
    expect(find.text('Obtenir'), findsOneWidget);
  });

  testWidgets('obtenir un bundle propose d’en télécharger les scénarios',
      (tester) async {
    final api = await pumpShop(
      tester,
      items: [_bundle()],
      at: '/boutique/bundle-1',
    );

    await tester.tap(find.text('Obtenir'));
    await tester.pumpAndSettle();

    expect(api.purchases, 1);
    expect(
      find.widgetWithText(QBButton, 'Télécharger les 2 scénarios'),
      findsOneWidget,
    );
  });

  testWidgets('un pion possédé renvoie toujours vers les assets',
      (tester) async {
    await pumpShop(
      tester,
      items: [_item(owned: true)],
      at: '/boutique/item-1',
    );

    expect(find.textContaining('parmi tes assets'), findsOneWidget);
    expect(find.widgetWithText(QBButton, 'Télécharger'), findsNothing);
  });

  testWidgets('la page d’un pion dit que c’est un asset, et de quelle nature',
      (tester) async {
    await pumpShop(
      tester,
      items: [_item(owned: true)],
      at: '/boutique/item-1',
    );

    expect(find.text('Asset'), findsOneWidget);
    expect(find.text('Personnage'), findsOneWidget);
    expect(find.text('Possédé'), findsOneWidget);
  });
}
