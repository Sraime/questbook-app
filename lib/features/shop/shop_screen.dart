import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/remote_providers.dart';
import '../../data/remote/api_exception.dart';
import '../../data/remote/remote_shop_item.dart';
import '../../design_system/components/qb_icon_button.dart';
import '../../design_system/components/qb_page_background.dart';
import '../../design_system/components/qb_toast.dart';
import '../../design_system/tokens/colors.dart';
import '../../design_system/tokens/spacing.dart';
import '../../design_system/tokens/typography.dart';
import '../assets/providers/hosted_assets_provider.dart';
import '../tables/providers/table_providers.dart';
import 'providers/shop_providers.dart';
import 'shop_artwork.dart';
import 'widgets/coupon_dialog.dart';

class ShopScreen extends ConsumerWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return QBPageBackground(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => refreshShop(ref),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 24, 18, 90),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Boutique',
                      style: QBType.game().copyWith(
                        fontWeight: QBType.weightBold,
                        fontSize: 22,
                        color: QBColors.ink900,
                      ),
                    ),
                  ),
                  if (ref.watch(isSignedInProvider))
                    QBIconButton(
                      icon: const Icon(LucideIcons.ticket, size: 16),
                      label: 'Utiliser un coupon',
                      size: 36,
                      variant: QBIconButtonVariant.outline,
                      onPressed: ref.watch(canWriteProvider)
                          ? () => _useCoupon(context)
                          : null,
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Cartes, pions et scénarios à ajouter à ta collection.',
                style: QBType.body().copyWith(
                  fontSize: QBType.sm,
                  color: QBColors.textMuted,
                ),
              ),
              const SizedBox(height: QBSpace.s5),
              if (!ref.watch(isSignedInProvider))
                Text(
                  'Connecte-toi pour voir la boutique.',
                  style: QBType.body().copyWith(
                    fontSize: QBType.sm,
                    color: QBColors.textMuted,
                  ),
                )
              else
                ref.watch(shopCatalogueProvider).when(
                  data: (items) => _Catalogue(items: items),
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (error, _) => Text(
                    error is ApiException
                        ? error.message
                        : 'Boutique indisponible.',
                    style: QBType.body().copyWith(
                      fontSize: QBType.sm,
                      color: QBColors.semanticDanger,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// L'article obtenu s'ouvre aussitot : c'est la qu'on le telecharge, ou
  /// qu'on decouvre ce qu'un bundle contenait.
  Future<void> _useCoupon(BuildContext context) async {
    final redeemed = await showCouponDialog(context);
    if (redeemed == null || !context.mounted) return;
    final title = redeemed.item.title;
    showQBToast(
      context,
      redeemed.alreadyOwned
          ? 'Tu possèdes déjà « $title ».'
          : 'Coupon validé : « $title » est à toi.',
      tone: redeemed.alreadyOwned ? QBTone.info : QBTone.success,
    );
    context.go('/boutique/${redeemed.item.id}');
  }
}

/// Le rayon, en deux sections. Un pion se reconnaît à son dessin et se range
/// en grille ; une aventure ne se juge que sur ce qu'elle raconte, et une
/// vignette de cent points n'en dit rien. Les deux ne se montrent donc pas
/// de la même façon, et les mêler les aurait obligés à un compromis qui
/// n'aurait servi ni l'un ni l'autre.
class _Catalogue extends ConsumerWidget {
  const _Catalogue({required this.items});

  final List<RemoteShopItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (items.isEmpty) {
      return Text(
        'Rien en rayon pour le moment.',
        style: QBType.body().copyWith(
          fontSize: QBType.sm,
          color: QBColors.textMuted,
        ),
      );
    }

    final scenarios = items
        .where((item) => item.type == ShopItemType.scenario)
        .toList();
    final bundles =
        items.where((item) => item.type == ShopItemType.bundle).toList();
    // L'article ne dit pas s'il vend une carte ou un pion ; la liste des
    // assets hébergés, si. Tant qu'elle n'est pas là, une carte attend
    // parmi les pions plutôt que de faire patienter tout le rayon.
    final mapKeys =
        ref.watch(hostedMapsProvider).value?.keys.toSet() ?? const <String>{};
    final rest = items
        .where((item) =>
            item.type != ShopItemType.scenario &&
            item.type != ShopItemType.bundle)
        .toList();
    final maps =
        rest.where((item) => mapKeys.contains(item.assetKey)).toList();
    final tokens =
        rest.where((item) => !mapKeys.contains(item.assetKey)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // En tête : un bundle donne de quoi préparer toute une partie, et
        // se montre comme une aventure, sur ce qu'il raconte.
        if (bundles.isNotEmpty) ...[
          const _SectionTitle('Bundles'),
          const SizedBox(height: QBSpace.s3),
          for (final item in bundles) ...[
            _WideRow(item: item, artwork: 56),
            const SizedBox(height: QBSpace.s3),
          ],
          const SizedBox(height: QBSpace.s3),
        ],
        if (maps.isNotEmpty) ...[
          const _SectionTitle('Cartes'),
          const SizedBox(height: QBSpace.s3),
          _Tiles(items: maps),
          const SizedBox(height: QBSpace.s6),
        ],
        if (tokens.isNotEmpty) ...[
          const _SectionTitle('Pions'),
          const SizedBox(height: QBSpace.s3),
          _Tiles(items: tokens),
        ],
        if (scenarios.isNotEmpty) ...[
          if (rest.isNotEmpty) const SizedBox(height: QBSpace.s6),
          // Le même mot que l'écran où on les retrouve ensuite. « Aventure »
          // explique ce qu'est un scénario, il ne le remplace pas.
          const _SectionTitle('Scénarios'),
          const SizedBox(height: QBSpace.s3),
          for (final item in scenarios) ...[
            _WideRow(item: item),
            const SizedBox(height: QBSpace.s3),
          ],
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: QBType.game().copyWith(
        fontWeight: QBType.weightSemibold,
        fontSize: 15,
        color: QBColors.ink900,
      ),
    );
  }
}

class _Tiles extends StatelessWidget {
  const _Tiles({required this.items});

  final List<RemoteShopItem> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Trois par ligne au minimum, davantage dès qu'il y a la place. Un
        // article porte un titre entier là où un pion n'a qu'un nom : à
        // quatre, « Le Grand Ancien » se coupait au milieu.
        const gap = QBSpace.s2;
        final columns = math.max(3, (constraints.maxWidth / 150).floor());
        final side = (constraints.maxWidth - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in items)
              SizedBox(width: side, child: _ItemTile(item: item)),
          ],
        );
      },
    );
  }
}

/// Une aventure ou un bundle, pleine largeur : son titre, son prix, et assez
/// de lignes pour donner envie de l'ouvrir. On n'achète pas un scénario sur
/// un dessin.
class _WideRow extends StatelessWidget {
  const _WideRow({required this.item, this.artwork = 34});

  final RemoteShopItem item;

  /// Le côté de l'image : un glyphe tient dans peu, l'illustration d'un
  /// bundle demande à être vue.
  final double artwork;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.go('/boutique/${item.id}'),
      behavior: HitTestBehavior.opaque,
      child: Semantics(
        container: true,
        child: Container(
          padding: const EdgeInsets.all(QBSpace.s3),
          decoration: BoxDecoration(
            color: QBColors.paper50,
            border: Border.all(color: QBColors.borderDefault),
            borderRadius: BorderRadius.circular(QBRadius.md),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: artwork,
                height: artwork,
                child: ShopArtwork.of(item),
              ),
              const SizedBox(width: QBSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: QBType.game().copyWith(
                              fontWeight: QBType.weightBold,
                              fontSize: 14,
                              color: QBColors.ink900,
                            ),
                          ),
                        ),
                        const SizedBox(width: QBSpace.s2),
                        Text(
                          item.owned ? 'Possédé' : item.priceLabel,
                          style: QBType.mono().copyWith(
                            fontSize: QBType.xs,
                            fontWeight: QBType.weightBold,
                            color: item.owned
                                ? QBColors.semanticSuccess
                                : QBColors.leather700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: QBSpace.s2),
                    Text(
                      item.description,
                      // Quelques lignes, pas le pitch entier : le reste
                      // attend sur la page de l'article, où il y a la place
                      // de le lire.
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: QBType.body().copyWith(
                        fontSize: QBType.xs,
                        height: 1.45,
                        color: QBColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Une vignette dit les quatre choses du rayon — image, type, titre, prix —
/// et rien de plus. Ce qu'est vraiment l'article appartient à sa page, où il
/// y a la place de le lire.
///
/// Même chrome que les pions du tiroir du mode MJ : on y prend et on y repose
/// les mêmes objets, les montrer autrement ici laisserait croire à deux
/// catalogues sans rapport.
class _ItemTile extends ConsumerWidget {
  const _ItemTile({required this.item});

  final RemoteShopItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () => context.go('/boutique/${item.id}'),
      behavior: HitTestBehavior.opaque,
      child: Semantics(
        container: true,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: QBSpace.s2,
            vertical: QBSpace.s3,
          ),
          decoration: BoxDecoration(
            color: QBColors.paper50,
            border: Border.all(color: QBColors.borderDefault),
            borderRadius: BorderRadius.circular(QBRadius.md),
          ),
          child: Column(
            children: [
              // Hauteur fixe plutôt qu'un carré : l'image suivrait sinon la
              // largeur de la vignette, et une rangée de trois serait plus
              // haute qu'une rangée de quatre sans rien montrer de plus.
              SizedBox(
                height: 68,
                child: ShopArtwork.of(item),
              ),
              const SizedBox(height: QBSpace.s2),
              Text(
                shopItemTypeLabel(ref, item.type, item.assetKey),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: QBType.mono().copyWith(
                  fontSize: QBType.xs,
                  color: QBColors.textMuted,
                ),
              ),
              _TileTitle(item.title),
              const SizedBox(height: QBSpace.s1),
              // Possédé l'emporte sur le prix : ce qu'il coûtait n'intéresse
              // plus personne une fois qu'il est à vous. En toutes lettres et
              // non en pastille — à quatre par ligne, une pastille tient plus
              // de place que la vignette n'en a.
              Text(
                item.owned ? 'Possédé' : item.priceLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: QBType.mono().copyWith(
                  fontSize: QBType.xs,
                  fontWeight: QBType.weightBold,
                  color: item.owned
                      ? QBColors.semanticSuccess
                      : QBColors.leather700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Le titre d'un article, toujours sur la même hauteur : deux lignes
/// réservées, sinon « Le Grand Ancien » et « Pack » ne poseraient pas leur
/// prix au même niveau dans une même rangée.
class _TileTitle extends StatelessWidget {
  const _TileTitle(this.text);

  static const double _lineHeight = 1.2;
  static const double _height = 13 * _lineHeight * 2;

  final String text;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _height,
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: QBType.game().copyWith(
          fontWeight: QBType.weightBold,
          fontSize: 13,
          height: _lineHeight,
          color: QBColors.ink900,
        ),
      ),
    );
  }
}
