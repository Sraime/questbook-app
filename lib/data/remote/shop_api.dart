import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'api_client.dart';
import 'remote_shop_item.dart';

class ShopApi {
  ShopApi(this._client);

  final ApiClient _client;

  /// Tout le catalogue d'un coup, possede ou non. L'ecran de la boutique lit
  /// [browse] ; cette liste sert a savoir quels pions un compte peut poser.
  Future<dynamic> listRaw() {
    return _client.send(
      (dio) => dio.get<dynamic>('/shop/items'),
      parse: (data) => data,
    );
  }

  static List<RemoteShopItem> parseList(Object? data) {
    final items = (data as Map)['items'];
    if (items is! List) return const <RemoteShopItem>[];
    return items
        .whereType<Map>()
        .map((entry) => RemoteShopItem.fromJson(entry.cast<String, dynamic>()))
        .toList(growable: false);
  }

  /// Une page d'un rayon, filtree sur le titre. `query` est ignore sur la
  /// une, comme le fait le serveur.
  Future<ShopPage> browse(
    ShopCategory category, {
    String query = '',
    int offset = 0,
    int limit = pageSize,
  }) {
    return _client.send(
      (dio) => dio.get<dynamic>(
        '/shop/catalogue',
        queryParameters: {
          'category': category.wire,
          if (category.searchable && query.isNotEmpty) 'q': query,
          'offset': offset,
          'limit': limit,
        },
      ),
      parse: (data) => ShopPage.fromJson((data as Map).cast<String, dynamic>()),
    );
  }

  /// Huit rangees de trois vignettes : de quoi depasser l'ecran d'un
  /// telephone, donc declencher la page suivante en defilant.
  static const pageSize = 24;

  Future<RemoteShopItemDetail> get(String id) {
    return _client.send(
      (dio) => dio.get<dynamic>('/shop/items/$id'),
      parse: (data) => RemoteShopItemDetail.fromJson(
        (data as Map).cast<String, dynamic>(),
      ),
    );
  }

  /// L'image propre d'un article, celle d'un bundle.
  Future<Uint8List> image(String id) {
    return _client.send(
      (dio) => dio.get<List<int>>(
        '/shop/items/$id/image',
        options: Options(responseType: ResponseType.bytes),
      ),
      parse: (data) => Uint8List.fromList(data as List<int>),
    );
  }

  /// Hands the article over and returns it owned. Safe to call twice: the
  /// server treats a repeat as the same purchase rather than an error.
  Future<RemoteShopItemDetail> purchase(String id) {
    return _client.send(
      (dio) => dio.post<dynamic>('/shop/items/$id/purchase'),
      parse: (data) => RemoteShopItemDetail.fromJson(
        (data as Map).cast<String, dynamic>(),
      ),
    );
  }

  /// Echange un code contre l'article qu'il donne. Le serveur refuse un code
  /// inconnu, expire ou epuise avec un message pret a afficher.
  Future<RedeemedCoupon> redeemCoupon(String code) {
    return _client.send(
      (dio) => dio.post<dynamic>('/shop/coupons/redeem', data: {'code': code}),
      parse: (data) => RedeemedCoupon.fromJson(
        (data as Map).cast<String, dynamic>(),
      ),
    );
  }
}
