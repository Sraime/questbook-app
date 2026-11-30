import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/remote_providers.dart';
import '../../../config/app_config.dart';
import '../../../data/local/session_board_dao.dart';
import '../../../data/remote/api_exception.dart';
import '../../../data/remote/board_live_client.dart';
import '../../../data/remote/remote_table.dart';

final sessionBoardDaoProvider = Provider<SessionBoardDao>(
  (ref) => SessionBoardDao(ref.watch(appDatabaseProvider)),
);

/// Les personnages non-joueurs d'une session.
///
/// Rien n'en est gardé sur l'appareil, contrairement au plateau et aux notes :
/// ils vivent sur le serveur pour suivre le MJ d'un appareil à l'autre. Sans
/// réseau, le volet le dit plutôt que de faire semblant.
final sessionNpcsProvider =
    FutureProvider.family<List<RemoteNpc>, String>((ref, sessionId) {
  return ref.watch(sessionApiProvider).listNpcs(sessionId);
});

/// Les indices d'une session, avec leurs destinataires. Vue du MJ, et refusée
/// à un joueur : la liste entière dirait ce qu'il n'a pas reçu.
///
/// Rien n'en est gardé sur l'appareil, pour la même raison que les PNJ.
final sessionCluesProvider =
    FutureProvider.family<List<RemoteClue>, String>((ref, sessionId) {
  return ref.watch(sessionApiProvider).listClues(sessionId);
});

/// Les indices qu'on a ouverts au joueur qui regarde, et eux seuls.
///
/// Rechargé à l'ouverture du volet plutôt que poussé en direct : autour d'une
/// table, le MJ dit à voix haute qu'il vient de transmettre quelque chose.
///
/// D'où `autoDispose`, qui n'est pas ici un soin de mémoire mais toute la
/// mécanique : gardée en vie, la liste serait celle de l'arrivée du joueur, et
/// ce que le MJ transmet pendant la partie n'apparaîtrait jamais.
final myCluesProvider = FutureProvider.autoDispose
    .family<List<RemoteSharedClue>, String>((ref, sessionId) {
  return ref.watch(sessionApiProvider).myClues(sessionId);
});

final boardLiveClientProvider = Provider<BoardLiveClient>(
  (ref) => BoardLiveClient(origin: AppConfig.apiBaseUrl),
);

/// Le plateau d'une session, tel que le MJ le dispose en ce moment.
///
/// Ce que regarde un joueur venu participer. Deux sources pour un seul flux :
///
/// 1. **Un appel HTTP d'abord.** Il donne un plateau à montrer tout de suite,
///    et surtout il rafraîchit le jeton si besoin — la poignée de main d'un
///    socket n'a pas d'intercepteur pour le faire à sa place. Si le canal
///    temps réel est bloqué par un réseau d'entreprise, le joueur voit au
///    moins le plateau de son arrivée.
/// 2. **Le canal ensuite**, qui renvoie le plateau entier puis chaque
///    poussée.
///
/// `autoDispose` : le socket se ferme en quittant le volet. Personne ne
/// regarde un plateau depuis un écran qu'il a fermé.
final liveSessionBoardProvider = StreamProvider.autoDispose
    .family<RemoteSessionBoard, String>((ref, sessionId) async* {
  final api = ref.watch(sessionApiProvider);

  try {
    yield await api.board(sessionId);
  } on ApiException catch (error) {
    // Un refus définitif — pas membre, session disparue — n'a pas à être
    // retenté par le socket juste après.
    if (!error.isRetryable) rethrow;
  }

  yield* ref.watch(boardLiveClientProvider).watch(
        sessionId,
        accessToken: () async =>
            (await ref.read(tokenStoreProvider).read())?.accessToken,
      );
});

/// Tous les plateaux tels que les autres appareils du MJ les ecrivent. Rien
/// avant le canal, contrairement a [liveSessionBoardProvider] : l'ecran du MJ
/// a deja les siens sous la main, et c'est un changement qu'il attend.
///
/// Les coupures se lisent en erreur, et l'ecran les ignore : il garde ses
/// plateaux, et le canal rouvert renvoie l'etat entier.
final liveBoardSetProvider = StreamProvider.autoDispose
    .family<RemoteBoardSet, String>((ref, sessionId) {
  return ref.watch(boardLiveClientProvider).watchSet(
        sessionId,
        accessToken: () async =>
            (await ref.read(tokenStoreProvider).read())?.accessToken,
      );
});

/// Remonte tous les plateaux au serveur : le courant pour les joueurs, tous
/// pour les autres appareils du MJ.
///
/// Rend la reponse du serveur, ou nul s'il ne l'a pas prise. Un echec n'est
/// pas une panne : **l'appareil du MJ garde la verite**, il a deja ecrit en
/// local, et une soiree dans une cave sans reseau doit continuer de marcher.
/// L'appelant garde les plateaux en attente et reessaie au retour du reseau.
Future<RemoteBoardSet?> pushBoardSet(
  WidgetRef ref, {
  required String sessionId,
  required RemoteBoardSet set,
}) async {
  // Sans compte, personne a qui montrer le plateau : l'app tourne hors ligne.
  if (ref.read(authControllerProvider).value == null) return null;

  try {
    return await ref.read(sessionApiProvider).pushBoardSet(sessionId, set);
  } on ApiException {
    return null;
  }
}

/// Ce que le serveur tient pour le MJ, ou nul sans reseau ni compte.
Future<RemoteBoardSet?> fetchBoardSet(WidgetRef ref, String sessionId) async {
  if (ref.read(authControllerProvider).value == null) return null;

  try {
    return await ref.read(sessionApiProvider).boardSet(sessionId);
  } on ApiException {
    return null;
  }
}