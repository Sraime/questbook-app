import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../data/remote/remote_shop_item.dart';
import '../../design_system/tokens/colors.dart';
import '../../design_system/tokens/spacing.dart';
import '../assets/providers/hosted_assets_provider.dart';
import '../game_master/models/board_catalog.dart';
import '../game_master/models/board_token.dart';
import 'providers/shop_providers.dart';

/// The nature of the asset an article sells, as the reader names it.
///
/// An `asset` article does not say what it sells; the hosted catalogues do,
/// and the bundled one for the tokens drawn into the app. `null` until they
/// have answered, or for a key none of them knows: better no tag than a
/// wrong one.
String? shopAssetKindLabel(WidgetRef ref, String? assetKey) {
  if (assetKey == null) return null;
  if (ref.watch(hostedMapsProvider).value?.containsKey(assetKey) ?? false) {
    return 'Carte';
  }
  final kind = (ref.watch(hostedAssetsProvider).value?[assetKey] ??
          purchasableBoardAssets[assetKey])
      ?.kind;
  return switch (kind) {
    BoardTokenKind.character => 'Personnage',
    BoardTokenKind.environment => 'Environnement',
    BoardTokenKind.effect => 'Effet',
    _ => null,
  };
}

/// The picture of an article.
///
/// An asset added from the backoffice is pictured by the image the server
/// hosts, found through its [assetKey]. Everything else sends a key, not a
/// URL, and the mapping to a bundled image lives here, on the side that
/// draws. A key this version does not know falls back to a neutral mark
/// rather than a broken frame: the catalogue may grow before the app is
/// updated, and an article one cannot picture is still an article one can
/// read about and buy.
class ShopArtwork extends ConsumerWidget {
  const ShopArtwork({
    super.key,
    required this.imageKey,
    this.assetKey,
    this.itemId,
    this.imageHash,
  });

  /// L'image d'un article, quelle qu'en soit la source.
  factory ShopArtwork.of(RemoteShopItem item) => ShopArtwork(
        imageKey: item.imageKey,
        assetKey: item.assetKey,
        itemId: item.id,
        imageHash: item.imageHash,
      );

  final String imageKey;
  final String? assetKey;

  /// L'article et le hash de son image propre, quand le serveur en héberge
  /// une — celle d'un bundle.
  final String? itemId;
  final String? imageHash;

  static const _assets = {
    'logo_mark': 'assets/brand/logo-mark.png',
  };

  /// Les clés qu'aucune image n'illustre encore, mais qu'un glyphe dit mieux
  /// que le colis du repli : une aventure n'est pas un article inconnu.
  static const _glyphs = {
    'scroll': LucideIcons.scrollText,
    'bundle': LucideIcons.package,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cover = switch ((itemId, imageHash)) {
      (final String id, final String hash) =>
        ref.watch(shopCoverProvider((id: id, hash: hash))).value,
      _ => null,
    };
    final hosted = cover ??
        (assetKey == null
            ? null
            : ref.watch(hostedAssetsProvider).value?[assetKey]?.imageFile ??
                ref.watch(hostedMapsProvider).value?[assetKey]?.file);
    final asset = _assets[imageKey];
    final glyph = _glyphs[imageKey];

    // Sans fond, comme les pions du plateau : une image d'article se montre
    // telle qu'elle est, et l'enfermer dans une alvéole la ferait passer pour
    // une vignette de plus.
    return Padding(
      padding: const EdgeInsets.all(QBSpace.s2),
      child: hosted != null
          ? Image.file(File(hosted), fit: BoxFit.contain)
          : asset != null
          ? Image.asset(asset, fit: BoxFit.contain)
          : LayoutBuilder(
              builder: (context, constraints) => Center(
                child: Icon(
                  glyph ?? LucideIcons.package,
                  // Un glyphe suit la place qu'on lui donne, là où une image
                  // s'y adapte d'elle-même : sans cela, la même icône
                  // occuperait la vignette du rayon et se perdrait sur la
                  // page de l'article.
                  size: math.min(constraints.biggest.shortestSide, 64),
                  color: QBColors.textMuted,
                ),
              ),
            ),
    );
  }
}
