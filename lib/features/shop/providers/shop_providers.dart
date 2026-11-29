import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/remote_providers.dart';
import '../../../data/remote/api_exception.dart';
import '../../../data/remote/remote_shop_item.dart';
import '../../assets/providers/hosted_assets_provider.dart';
import '../../assets/providers/owned_assets_provider.dart';
import '../../scenarios/providers/scenario_providers.dart';

/// Ce que l'ecran de la boutique montre : un rayon, et ce qu'on y cherche.
typedef ShopShelfQuery = ({ShopCategory category, String query});

/// Les pages d'un rayon deja descendues, mises bout a bout.
class ShopShelf {
  const ShopShelf({
    required this.items,
    required this.total,
    required this.nextOffset,
    this.loadingMore = false,
    this.moreFailed = false,
  });

  final List<RemoteShopItem> items;
  final int total;
  final int? nextOffset;
  final bool loadingMore;

  /// La page suivante n'a pas pu descendre : l'ecran propose de reessayer
  /// plutot que de laisser croire que le rayon s'arrete la.
  final bool moreFailed;

  bool get hasMore => nextOffset != null;

  ShopShelf copyWith({bool? loadingMore, bool? moreFailed}) => ShopShelf(
    items: items,
    total: total,
    nextOffset: nextOffset,
    loadingMore: loadingMore ?? this.loadingMore,
    moreFailed: moreFailed ?? this.moreFailed,
  );
}

/// Un rayon de la boutique, page par page, articles possedes compris — une
/// boutique qui cacherait ce qu'on a deja n'aurait rien a vendre.
///
/// Rien n'est garde pour le hors-ligne, contrairement aux tables et aux
/// scenarios : sans reseau il n'y a rien a faire ici, obtenir etant une
/// ecriture. Le bandeau hors ligne et le bouton grise le disent d'eux-memes.
final shopShelfProvider = AsyncNotifierProvider.autoDispose
    .family<ShopShelfController, ShopShelf, ShopShelfQuery>(
      ShopShelfController.new,
    );

class ShopShelfController extends AsyncNotifier<ShopShelf> {
  ShopShelfController(this.shelf);

  final ShopShelfQuery shelf;

  @override
  Future<ShopShelf> build() async {
    // Relu quand le compte change : `owned` appartient a quelqu'un, et le
    // rayon de la session precedente offrirait ce qui est deja possede.
    ref.watch(authControllerProvider.select((auth) => auth.value?.id));
    final page = await ref
        .watch(shopApiProvider)
        .browse(shelf.category, query: shelf.query);
    return ShopShelf(
      items: page.items,
      total: page.total,
      nextOffset: page.nextOffset,
    );
  }

  /// Ajoute la page suivante. Sans effet tant qu'une autre descend, ou une
  /// fois le rayon epuise : le defilement en demande plusieurs d'affilee.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;

    state = AsyncData(current.copyWith(loadingMore: true, moreFailed: false));
    try {
      final page = await ref
          .read(shopApiProvider)
          .browse(
            shelf.category,
            query: shelf.query,
            offset: current.nextOffset!,
          );
      if (!ref.mounted) return;
      state = AsyncData(
        ShopShelf(
          items: [...current.items, ...page.items],
          total: page.total,
          nextOffset: page.nextOffset,
        ),
      );
    } on ApiException {
      if (!ref.mounted) return;
      state = AsyncData(current.copyWith(loadingMore: false, moreFailed: true));
    }
  }
}

final shopItemProvider =
    FutureProvider.family<RemoteShopItemDetail, String>((ref, id) async {
  return ref.watch(shopApiProvider).get(id);
});

/// L'image propre d'un article — celle d'un bundle — gardée sur l'appareil à
/// côté de celles des pions, sous `cover-<id>-<hash>`. Une clé d'asset ne
/// contient jamais de tiret : les deux ne peuvent pas se confondre.
///
/// `null` tant qu'elle n'a pas pu descendre : la vignette garde son repli.
final shopCoverProvider =
    FutureProvider.family<String?, ({String id, String hash})>((ref, cover) async {
  final files = await ref.watch(hostedAssetFilesProvider.future);
  final key = 'cover-${cover.id}';
  final file = files.fileFor(key, cover.hash);
  if (!await file.exists()) {
    try {
      await files.save(key, cover.hash, await ref.read(shopApiProvider).image(cover.id));
    } on ApiException {
      return null;
    }
  }
  return file.path;
});

/// Relit aussi les assets hébergés : un pion ou une carte ajouté au
/// backoffice pendant que l'app tournait doit avoir son image et son rayon
/// dans la boutique, sans relancer. C'est la source qu'on invalide, pas une
/// de ses vues, qui ne ferait que relire l'ancienne liste.
///
/// Le rayon repart de sa premiere page : un article ajoute ou retire
/// decalerait sinon tout ce qui suit.
Future<void> refreshShop(WidgetRef ref, ShopShelfQuery shelf) async {
  ref.invalidate(shopShelfProvider);
  ref.invalidate(hostedDownloadsProvider);
  await ref.read(shopShelfProvider(shelf).future);
}

/// Buys the article and returns it owned.
///
/// Both the list and the article's own page are invalidated, so the buy
/// button disappears wherever it is showing rather than only where it was
/// pressed. So is the owned asset list: a piece bought during a session has
/// to turn up in the drawer without signing out and back in. And the
/// scenario list, which a bundle fills as much as a scenario article does.
Future<RemoteShopItemDetail> purchaseShopItem(WidgetRef ref, String id) async {
  final bought = await ref.read(shopApiProvider).purchase(id);
  _acquired(ref, id);
  return bought;
}

/// Echange un code de coupon contre son article. Comme un achat, ce qui
/// montre ce qu'on possede est relu partout.
Future<RedeemedCoupon> redeemCoupon(WidgetRef ref, String code) async {
  final redeemed = await ref.read(shopApiProvider).redeemCoupon(code);
  _acquired(ref, redeemed.item.id);
  return redeemed;
}

void _acquired(WidgetRef ref, String id) {
  ref.invalidate(shopShelfProvider);
  ref.invalidate(shopItemProvider(id));
  ref.invalidate(ownedAssetKeysProvider);
  ref.invalidate(hostedDownloadsProvider);
  ref.invalidate(scenariosOverviewProvider);
}
