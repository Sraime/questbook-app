# Questbook

Questbook est une application Flutter de compagnon de jeu de rôle sur table : création et suivi de personnages, gestion des jets de dés, et organisation de tables de jeu. Le premier système supporté (« seedé ») est **L'Appel de Cthulhu, 7e édition**, mais l'architecture est pensée pour accueillir d'autres systèmes sans réécrire l'app.

> Ce que désignent **table**, **session**, **scénario**, **plateau**, **asset** ou **boutique** est défini une fois pour toutes dans le [lexique](../questbook-ia/LEXIQUE.md), commun à l'app et à l'API. Ce README décrit comment c'est fait ; le lexique dit ce que c'est.

## Sommaire

- [Aperçu fonctionnel](#aperçu-fonctionnel)
- [Stack technique](#stack-technique)
- [Architecture](#architecture)
  - [Arborescence](#arborescence)
  - [Couches applicatives](#couches-applicatives)
  - [Modèle de données](#modèle-de-données)
  - [Univers et mode de création](#univers-et-mode-de-création)
  - [Configuration d'un univers (`assets/universes/universe_*.json`)](#configuration-dun-univers-assetsuniversesuniverse_json)
  - [Configuration d'un mode de création (`assets/universes/*.json`)](#configuration-dun-mode-de-création-assetsuniversesjson)
  - [Extensibilité multi-système](#extensibilité-multi-système)
  - [Navigation](#navigation)
- [Prérequis](#prérequis)
- [Installation](#installation)
- [Génération de code](#génération-de-code)
- [Exécution](#exécution)
- [Compte et synchronisation](#compte-et-synchronisation)
  - [Supprimer son compte](#supprimer-son-compte)
  - [Configuration de build (`--dart-define`)](#configuration-de-build---dart-define)
  - [Lancer contre le backend local](#lancer-contre-le-backend-local)
  - [Comment la synchronisation fonctionne](#comment-la-synchronisation-fonctionne)
    - [Une fiche modifiée part tout de suite](#une-fiche-modifiée-part-tout-de-suite)
  - [Tables : le choix inverse](#tables--le-choix-inverse)
  - [Le lien d'invitation](#le-lien-dinvitation)
  - [Consultation seule (hors ligne)](#consultation-seule-hors-ligne)
- [Tests](#tests)
- [Workflow git (branches)](#workflow-git-branches)
- [Distribution (signature, Firebase, CI/CD)](#distribution-signature-firebase-cicd)
  - [Vue d'ensemble](#vue-densemble)
  - [Icône de l'application](#icône-de-lapplication)
  - [Numéro de version](#numéro-de-version)
  - [Signature de release Android](#signature-de-release-android)
  - [Signature de release iOS](#signature-de-release-ios)
  - [Firebase App Distribution](#firebase-app-distribution)
  - [CI GitHub Actions](#ci-github-actions)
  - [Publication sur les stores](#publication-sur-les-stores)
  - [Déployer manuellement (sans la CI)](#déployer-manuellement-sans-la-ci)
  - [Reprendre ce setup sur une nouvelle machine](#reprendre-ce-setup-sur-une-nouvelle-machine)
- [Limitations connues](#limitations-connues)

## Aperçu fonctionnel

> **Le produit dit « investigateur », le code dit `Character`.** L'app ne parle que de l'Appel de Cthulhu, où le personnage d'un joueur est un investigateur : garder les deux mots à l'écran faisait croire à deux notions. Ce qui s'affiche a donc été renommé, pas le code — `Character`, `characterListProvider`, `/perso` sont inchangés, et ce README continue de les nommer ainsi quand il parle d'eux. Le PNJ, lui, reste un personnage non-joueur : c'est le terme du jeu de rôle, et il désigne justement ce qui n'est pas un investigateur. Voir le lexique dans `questbook-ia/LEXIQUE.md`.

- **Accueil (`/perso`)** : liste des investigateurs créés, avec un badge de points de vie et un accès rapide à la fiche. Tant qu'il n'y en a aucun, l'écran explique ce qu'est un investigateur au lieu de constater qu'il n'y en a pas : pour beaucoup, c'est le premier écran de leur première partie, et le mot vient de l'univers.
- **Création d'un investigateur (`/perso/create`)** : choix du mode de création, nom/occupation/description, tirage des caractéristiques (3d6 × 5, façon CdC v7), répartition des points de compétence personnels et — si l'occupation choisie en définit — de son propre budget de points de compétence d'occupation.
- **Fiche d'un investigateur (`/perso/:id`)** : caractéristiques, compétences, ressources (PV/SAN/PM), inventaire, jets de compétence (1d100) et édition rapide des ressources.
- **Tables (`/tables`)** : liste des tables de jeu dont on est membre, invitations reçues à accepter ou décliner, et création d'une table (un titre, rien d'autre). Le créateur en devient le maître du jeu.
- **Scénarios (`/scenarios`, depuis le menu du burger)** : les scénarios possédés, listés par titre et description. Le contenu complet — contexte, déroulé markdown, **PNJ et indices de l'aventure** — se télécharge sur l'appareil pour la lecture hors ligne. Un utilisateur ne crée pas de scénario : le catalogue vient du serveur. Quelques-uns sont donnés à la connexion pour que la liste ne soit pas vide, les autres s'achètent à la boutique.
- **Détail d'une table (`/tables/:id`)** : joueurs, invitations en attente, sessions à venir et passées. Le MJ y invite par adresse e-mail — le joueur reçoit un lien à usage unique, valable quel que soit son compte (voir [Le lien d'invitation](#le-lien-dinvitation)) —, propose les sessions — et peut y rattacher un scénario déjà téléchargé — et peut confier la table à un joueur. Chaque joueur y confirme ou décline sa participation, et peut changer d'avis jusqu'à la fermeture des inscriptions. Voir [Ce que l'écran met en avant](#ce-que-lécran-dune-table-met-en-avant).
- **Carte d'une session** : pour le MJ, un bouton pleine largeur mène à l'écran de la séance — **Préparer** avant l'heure, **Animer** une fois commencée ; pour un joueur qui en est, **Participer** une fois commencée. Corriger la session ou l'annuler s'y fait ensuite, dans le volet Détails. L'angle de son titre ne porte qu'une chose, et pour un joueur seulement : les trois points qui mènent à **Signaler cette séance**. C'est la révision d'une règle plus ancienne — l'angle était resté vide parce que trois cibles de 32 points côte à côte se visaient mal — et une cible seule, discrète, n'est pas ce cas-là. Le MJ, lui, a écrit cette séance : rien ne s'y affiche pour lui. Le bouton occupe la place qu'ont « Je viens » et « Je passe » chez le joueur : la carte entière y menait, mais un geste qu'aucun mot n'annonce ne se devine pas. Côté joueur, ces deux boutons tiennent jusqu'à la fermeture des inscriptions ; ils cèdent ensuite la place soit à **Participer** s'il en est, soit à un rappel de ce qu'il avait répondu — plutôt qu'à rien. Voir [Les deux bornes d'une séance](#les-deux-bornes-dune-séance).
- **Nouvelle session (`/tables/:id/sessions/new`)** : titre, lieu, date et heure, puis description. Une page plutôt qu'une fenêtre modale — cinq champs et un clavier virtuel ne tiennent pas dans une fenêtre centrée sur un téléphone, et faire défiler à l'intérieur d'une modale est un mauvais compromis. Les mêmes champs servent à la corriger depuis le mode MJ : c'est un seul widget, `tables/widgets/session_form.dart`, que ses deux hôtes se partagent.
- **Participer avec un investigateur** : « Je viens » ouvre la fenêtre du choix, et c'est le choix qui répond — **on ne confirme pas sans dire avec qui**. Une chaise sans fiche ne sert ni le MJ, qui ne sait pas qui il a en face, ni le joueur, qui ne pourrait pas participer à la séance. Refermer la fenêtre revient à ne pas avoir répondu ; « Je passe », lui, ne demande personne. En changer reste possible jusqu'à la fin de la séance, là où répondre ferme au début : un investigateur meurt et un autre le remplace en pleine partie. Les autres membres peuvent consulter sa fiche en lecture seule, depuis la liste des présents.
- **Participer à la séance en cours** : une fois la partie commencée, les boutons de réponse cèdent la place à **Participer**, qui ouvre l'écran de la séance — le même que celui du MJ, restreint au plateau qu'on regarde, aux investigateurs de la table et aux indices qu'on lui a transmis. Voir [Le même écran, vu d'une chaise de joueur](#le-même-écran-vu-dune-chaise-de-joueur).

> Le MJ n'est pas un participant : il anime la séance, il n'a donc rien à confirmer et n'apparaît pas parmi les joueurs attendus.
- **Écran de la séance (`/tables/:id/sessions/:sessionId/mj`)** : la route est celle du mode MJ, et les joueurs la partagent — c'est le siège, lu sur la table, qui décide de ce qu'on y voit. Pour le maître du jeu, sept volets, dans un rail à gauche sur tablette et dans une barre d'onglets sur téléphone, **ouvert sur le premier** : **Détails** (les champs de la session, un bouton pour enregistrer, un autre pour l'annuler), **Plateau** (un fond de carte à choisir, un tiroir de pions nommés — repliables par rayon et cherchables — à faire glisser dessus, puis à déplacer, redimensionner ou retirer), **Personnages** (les **Investigateurs** des joueurs qui viennent, puis les **PNJ** que le MJ prépare pour cette séance — le volet garde son nom parce qu'il tient les deux), **Règles** (le même contenu que `/regles`, déplié), **Scénario** (le document téléchargé, rattaché à la session), **Indices** (ce qu'il prépare pour le partager, et à qui) et **Notes** (un carnet libre). Voir [Mode MJ](#mode-mj-tablette-et-téléphone).
- **Assets (`/assets`, depuis le menu du burger)** : la vitrine des cartes et des pions qu'un MJ peut poser sur un plateau — les cartes en tête, offertes ou achetées, puis les pions rangés par rayon (Personnages, Environnement, Effets, Zones) — les pions achetés en boutique s'y rangent avec les autres, d'après leur nature, et non dans une rubrique à part. Le tiroir du mode MJ montre exactement les mêmes, mais seulement une fois la session ouverte : on ne pouvait pas savoir avant de s'asseoir à la table ce qu'on aurait sous la main. Les deux écrans lisent `boardCatalogueProvider` (`features/assets/providers/owned_assets_provider.dart`) et ne redéclarent rien — un pion ajouté au socle ou acheté en boutique apparaît des deux côtés sans qu'on y pense, et des tests l'exigent. Voir [Les pions achetés](#les-pions-achetés).
- **Boutique (`/boutique`)** : elle s'ouvre sur **À la une**, les articles qu'un administrateur a épinglés depuis le backoffice. Des pastilles mènent aux autres rayons — **Pions**, **Scénarios**, **Cartes**, **Bundles** — où un champ cherche dans les titres, et chaque rayon se charge page par page. Possédé ou non, tout y figure : une boutique qui cacherait ce qu'on n'a pas acheté n'aurait rien à vendre. Pions et cartes en grille, scénarios et bundles en liste. Un article déjà détenu porte « Possédé » à la place de son prix — ce qu'il coûtait n'intéresse plus personne une fois qu'il est à vous. Voir [Les rayons de la boutique](#les-rayons-de-la-boutique).
- **Notifications (`/notifications`)** : historique des invitations, sessions et réponses. Doublé de notifications push (Firebase Cloud Messaging).
- **Profil (`/profil`)** : le compte connecté, son pseudo et l'état de la synchronisation. Le pseudo est la seule chose qui s'y modifie — l'adresse et la photo appartiennent à Google, et le serveur a cessé de recopier le nom Google à chaque connexion pour ne pas défaire ce choix. Tout en bas, et nulle part ailleurs, la suppression du compte : voir [Supprimer son compte](#supprimer-son-compte).
- **Livre de règle (`/regles`)** : les cinq chapitres de l'écran du gardien (Tests, Combat, Santé, Folie, Poursuites), en sommaire puis en chapitre.

- **Connexion (obligatoire)** : l'app démarre sur l'écran de connexion Google tant qu'aucun compte n'a été utilisé sur l'appareil. Il n'y a plus de « Continuer hors ligne ».

> **Sans réseau, l'app passe en consultation seule.** Investigateurs et tables restent lisibles — les seconds depuis la dernière réponse du serveur, datée à l'écran — mais rien ne peut être modifié tant que le serveur ne répond pas. Voir [Consultation seule](#consultation-seule-hors-ligne).

Toute l'interface utilise un design system interne « juicy » (boutons/cartes/dés avec relief, ombres et dégradés) inspiré d'une maquette produit, situé dans `lib/design_system/`.

### Navigation

Deux barres de chrome cuir encadrent chaque écran une fois connecté, et une seule règle les départage : **le bas est pour les endroits où l'on travaille, le haut pour tout le reste.**

- **En bas**, les trois onglets persistants : Investigateurs, Tables et Boutique. Le plus long des trois tient dans son tiers d'écran par un `FittedBox` : « Investigateurs » fait quatorze lettres là où « Perso » en faisait cinq, et un téléphone de 320 points le réduirait plutôt que de le laisser déborder sur ses voisins. Chacun garde sa pile — revenir à Tables retrouve la table qu'on lisait, pas la liste. C'est aussi ce qui a permis de retirer les flèches de retour en haut du détail d'une table et du formulaire d'une session : l'onglet ramène à la liste, en grand et toujours au même endroit, là où une flèche de 36 points se visait mal. Renoncer à une session se dit plutôt en toutes lettres, par un bouton « Annuler » sous celui qui enregistre.
- **En haut**, le burger à gauche, le sigle au centre, la cloche des notifications à droite avec son sceau de non-lus.

Le volet du burger tient ce qui ne mérite pas un onglet : le compte connecté, Scénarios, Assets, Livre de règle, Profil, et la déconnexion en bas du panneau.

**Scénarios a quitté la barre du bas** pour ce volet. On y va préparer une partie avant qu'elle existe, pas pendant qu'on joue : ce n'est pas un endroit où l'on travaille en allers-retours, et lui garder un tiers de la barre disait le contraire. Le voisinage du Livre de règle est plus juste — deux lectures qu'on ouvre, pas deux chantiers qu'on reprend.

**La Boutique a pris la place laissée libre.** On la parcourt par allers-retours — une carte, son article, retour au rayon — et ce qu'on y obtient doit rester à portée sans rouvrir un menu. C'est bien un endroit où l'on travaille, au sens de la règle ci-dessus.

Trois conséquences valent d'être notées, parce que ce sont elles qui ont dicté la structure du routeur :

- **Les notifications ne sont plus rangées sous `/tables`.** La cloche est visible depuis partout ; ouvrir l'historique depuis une fiche de personnage allumait l'onglet Tables et faisait perdre sa place au lecteur. Une invitation arrive d'ailleurs avant qu'aucune table n'existe.
- Notifications, Scénarios, Assets, Profil et Livre de règle vivent donc dans une **branche sans onglet** (`StatefulShellBranch`), la dernière : aucun onglet ne s'allume pendant qu'elles sont à l'écran, ce qui est la vérité — elles n'appartiennent à aucun. Son index n'est pas écrit en dur dans `AppShell` mais lu sur `qbNavTabs.length`, pour que déplacer une destination dans la barre ou l'en sortir ne puisse pas laisser les deux en désaccord.
- **La cloche est une bascule.** L'écran des notifications n'a pas de bouton retour : la toucher une seconde fois referme l'historique et rend **l'onglet qu'on a quitté** (`lastTabProvider`), pas un écran choisi d'avance — renvoyer tout le monde vers les personnages aurait égaré celui qui venait d'une table. Un aller-retour sur la même cible, plutôt qu'une flèche à viser ailleurs.
- Le compteur de non-lus a quitté l'onglet Tables : la cloche le porte désormais, et l'afficher aux deux bouts de l'écran ne disait rien de plus.

L'`AccountBar` qui coiffait la liste des investigateurs a disparu : le compte est passé dans le volet, son état de synchronisation dans Profil. Le bouton « Synchroniser » n'a pas été déplacé, il a été **supprimé** — une passe part déjà à la connexion et à chaque retour au premier plan, si bien que le bouton n'offrait qu'une illusion de contrôle, et laissait croire que ce qu'on n'avait pas pressé n'était pas enregistré.

### Ce que l'écran d'une table met en avant

Une table, la plupart du temps, se consulte : on regarde quand est la prochaine séance et qui vient. Tout le reste — proposer, inviter, retirer, dissoudre — est occasionnel, et se peignait pourtant en aussi gros que le contenu. La hiérarchie a été refaite dans ce sens, sans qu'aucune action ne disparaisse.

- **Proposer et Inviter sont passés en sourdine** (`QBButtonVariant.ghost`, taille `sm`) : ils coiffent toujours leur section, mais deux pavés dorés en haut de page criaient plus fort que ce qu'ils annoncent.
- **Un filet sépare chaque section**, et chaque joueur du suivant. Le dernier de la liste n'en porte pas : celui de la section suit vingt points plus bas, et deux traits si proches se lisent comme une rature.
- **Chaque joueur porte une pastille**, un livre pour celui qui mène, une silhouette pour les autres. La liste se lit d'un coup d'œil, sans avoir à repérer lequel des noms traîne un « Maître du jeu » en petit.
- **Les actions sur un joueur tiennent derrière trois points.** « Confier la table » et « Retirer » étaient deux boutons jumeaux de 32 points côte à côte, et se pressaient l'un pour l'autre ; le menu les nomme en toutes lettres et éloigne le geste destructeur, peint en rouge.
- **Dissoudre la table est devenu un lien discret**, centré sous la liste. C'est le geste le plus rare de l'écran et le plus définitif : le peindre en pavé rouge pleine largeur le mettait sur le chemin de tous les autres, et donnait à une table paisible des airs d'avertissement. La confirmation, elle, n'a pas bougé.

## Stack technique

| Domaine | Choix |
| --- | --- |
| Framework | Flutter (SDK Dart `^3.12.2`, canal stable) |
| État / DI | [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) (`Notifier`, `Provider`, `FutureProvider`) |
| Navigation | [`go_router`](https://pub.dev/packages/go_router) (`StatefulShellRoute` : trois onglets, plus une branche sans onglet pour ce qu'ouvre la barre haute) |
| Persistance locale | [`drift`](https://pub.dev/packages/drift) + [`drift_flutter`](https://pub.dev/packages/drift_flutter) (SQLite embarqué) |
| Modèles immuables | [`freezed`](https://pub.dev/packages/freezed) / `freezed_annotation` |
| Sérialisation | `json_annotation` / `json_serializable` |
| UI | Design system maison (`qb_*` widgets), `google_fonts`, `lucide_icons_flutter` |
| Génération de code | `build_runner` (`drift_dev`, `freezed`, `json_serializable`) |

## Architecture

Le projet suit une architecture en couches façon *clean architecture* simplifiée : `domain` ne dépend de rien d'autre dans `lib/`, `data` implémente les interfaces de `domain`, et `features`/`design_system` consomment le tout via Riverpod.

### Arborescence

```
assets/
├── board/                      # Fonds de carte du mode MJ (JPEG : l'illustration est
│                               # photographique, le PNG d'origine pesait huit fois plus)
├── brand/                      # logo-mark.png (le sigle découpé, porté par la barre
│                               # haute et la carte de connexion) et app-icon.png
│                               # (le badge opaque, lu uniquement par
│                               # flutter_launcher_icons)
└── universes/                  # Un fichier universe_<id>.json par univers (métadonnées +
                                 # tronc commun general_configuration + index des modes)
                                 # et un fichier de surcharges par mode de création qu'il
                                 # référence (ex. call_of_cthulhu_classique.json…)
lib/
├── app/                       # Bootstrap : router, thème, providers racine
│   ├── router.dart            # Déclaration des routes go_router
│   ├── providers.dart         # DB, repositories, moteur de règles (DI)
│   └── theme.dart             # ThemeData Material basé sur les tokens du design system
├── domain/                    # Cœur métier, indépendant de Flutter/Drift
│   ├── models/                # Character, CharacterStat, CharacterResource,
│   │                          # GameSystem, InventoryItem, Tone,
│   │                          # CreationModeConfig (parsing des configs de
│   │                          # mode de création), UniverseConfig (parsing
│   │                          # des métadonnées d'univers)
│   ├── repositories/          # Interfaces abstraites (Character/GameSystem)
│   └── rules/                 # RulesEngine (interface) + ConfigRulesEngine
│                               # (implémentation générique) + FormulaEvaluator
├── data/
│   ├── universe/               # Découverte + chargement des configs de mode
│   │                            # de création et d'univers (assets JSON)
│   ├── local/
│   │   ├── database.dart      # Schéma Drift (tables SQLite) + AppDatabase
│   │   ├── local_*_repository.dart  # Implémentations locales des repositories
│   │   └── seed/               # seedDatabase() — insère le GameSystem de
│   │                            # chaque mode de création bundlé
│   ├── remote/                 # DTO et clients HTTP de l'API (auth, personnages,
│   │                            # tables, sessions, notifications)
│   ├── sync/                   # SyncService : push/pull des personnages
│   └── push/                   # PushMessaging : jeton FCM et messages entrants
├── design_system/
│   ├── tokens/                # colors, spacing, typography, effects (constantes de design)
│   └── components/            # Widgets réutilisables préfixés qb_ (bouton, carte, dés, etc.)
├── features/                   # Un dossier par écran/flux, avec ses providers Riverpod locaux
│   ├── home/                   # Écran « Mes investigateurs »
│   ├── character_creation/     # Création de personnage + modale de jet de caractéristique
│   ├── character_sheet/        # Fiche de personnage + modales (jet de compétence, ressource)
│   ├── tables/                  # « Mes tables », détail d'une table, formulaire de
│   │                            # session, notifications
│   ├── game_master/             # Mode MJ : plein écran hors du shell, six
│   │                            # volets (détails, plateau, investigateurs,
│   │                            # règles, scénario, notes) en rail ou onglets
│   ├── assets/                  # Vitrine des pions du plateau, hors partie ;
│   │                            # lit le catalogue de game_master
│   ├── shop/                    # Boutique : catalogue, page d'un article,
│   │                            # achat ; les clés d'image se résolvent ici
│   ├── profile/                 # Compte connecté et état de la synchronisation
│   ├── rulebook/                # Livre de règle : sommaire + chapitres
│   │                            # (7e éd. Cthulhu : Tests, Combat, Santé,
│   │                            # Folie, Poursuites)
│   ├── auth/                    # Écran de connexion Google
│   └── shell/                   # AppShell : les deux barres de chrome (haut et bas)
│                                # (StatefulShellRoute), le volet du burger,
│                                # le bandeau hors ligne et l'onglet d'où l'on vient
├── services/
│   └── dice_service.dart       # Primitives de lancer de dés (dNombre, dPourcent), testable isolément
└── main.dart                    # Point d'entrée : ProviderScope + MaterialApp.router
```

### Couches applicatives

1. **`domain`** définit *quoi* (modèles + contrats de repository) et *comment calculer* (interface `RulesEngine`), sans savoir comment c'est stocké ni affiché.
2. **`data/local`** persiste ces modèles dans SQLite via Drift (`AppDatabase`), et traduit entre les lignes Drift générées (`*Row`) et les modèles `domain` dans les `Local*Repository`. **`data/universe`** découvre et parse tous les fichiers JSON sous `assets/universes/` en deux listes distinctes (par préfixe de nom de fichier) : les modes de création (`CreationModeConfig`) et les univers (`UniverseConfig`).
3. **`app/providers.dart`** est le point de câblage (DI) : il expose `appDatabaseProvider`, `availableCreationModesProvider`/`availableUniversesProvider` (les listes complètes, injectées depuis `main.dart` au démarrage), `selectedCreationModeProvider`/`selectedCreationModeIdProvider`/`selectedUniverseProvider` (le mode de création choisi par le joueur en cours de création de personnage, et l'univers qui va avec — que le joueur, lui, ne choisit pas), un provider par repository, et `rulesEngineProvider`. C'est le seul endroit à modifier pour brancher un futur backend distant (`Remote*Repository`) à la place du local.
4. **`features/*`** contient un `Notifier`/`AsyncNotifier` Riverpod par écran (ex. `CharacterCreationNotifier`, `CharacterListProvider`) qui lit les repositories/le rules engine, et les widgets d'écran qui les consomment via `ConsumerWidget`/`ConsumerStatefulWidget`.
5. **`design_system`** ne connaît ni Riverpod ni le domaine métier : ce sont des widgets purs paramétrés par variant/label/callback, réutilisés à l'identique entre les écrans.

### Modèle de données

Schéma Drift (`lib/data/local/database.dart`), modélisant un système de jeu générique :

- `GameSystems` — un mode de création (ex. `call_of_cthulhu_classique`) avec ses suggestions d'occupation.
- `Characters` — rattaché à un `GameSystem`, avec nom/occupation/description.
- `CharacterStats` — caractéristiques **et** compétences d'un personnage (`kind` distingue les deux), génériques sur `key`/`label`/`value` pour rester agnostiques du système.
- `CharacterResources` — ressources consommables (PV, SAN, PM…) avec valeur courante/max et un `tone` d'affichage.
- `InventoryItems` — objets possédés par un personnage.
- `SyncMetadata` — curseur de synchronisation et identifiant du compte auquel appartiennent les données locales.

> `Characters` porte, depuis la v8, une colonne `revision` purement locale : elle compte les écritures faites sur l'appareil, et sert à savoir si une fiche a bougé pendant que le serveur répondait. Elle n'est jamais envoyée.
- `RemoteCache` — la dernière réponse de l'API pour quelques lectures (tables, sessions), conservée telle quelle pour que l'onglet Tables reste lisible sans réseau. Voir [Consultation seule](#consultation-seule-hors-ligne).

Les tables de jeu **ne sont pas modélisées ici** : elles sont partagées entre plusieurs comptes et le serveur en reste la source de vérité. La table Drift `GameTables` de la maquette locale a été supprimée par la migration v2 → v3 ; ce que la v4 réintroduit est une copie en lecture seule, pas un modèle.

Ce schéma générique (`kind`/`key`/`label`/`value`) permet d'ajouter un nouveau système de jeu sans migration : seul un nouveau fichier de config JSON de mode de création (voir ci-dessous) change.

### Univers et mode de création

**L'univers ne se choisit plus : l'application est dédiée à l'Appel de Cthulhu.** Le multi-JDR dans une seule appli est trop coûteux pour le moment, donc aucun écran ne demande ni n'affiche d'univers — ni la création de personnage, ni celle d'une table. Ce qui suit décrit la mécanique interne, qui elle n'a pas bougé : le jour où un second univers arrive, il suffira de remettre un sélecteur dans `CharacterCreationScreen`.

Un **univers** (ex. "Call of Cthulhu") peut avoir plusieurs **modes de création** : des variantes de règles pour construire un personnage dans cet univers. Aujourd'hui, Call of Cthulhu en a deux : "Classique" (jets de dés) et "Simplifié" (caractéristiques choisies dans une liste de valeurs proposées plutôt que tirées aux dés) — un futur mode suivrait le même schéma. Un univers **structure** tout ce qui est commun à ses modes (caractéristiques, compétences, occupations, ressources, attributs globaux — voir [Configuration d'un univers](#configuration-dun-univers-assetsuniversesuniverse_json) juste après) ; chaque mode de création est un second fichier JSON qui ne porte que ce qui *diffère* réellement de ce tronc commun (voir [Configuration d'un mode de création](#configuration-dun-mode-de-création-assetsuniverses) ensuite).

Au démarrage, `main.dart` charge d'abord tous les univers (`loadAllUniverseConfigs()`), puis résout chaque mode de création qu'ils indexent (`loadAllCreationModeConfigs(universes)`) en fusionnant le tronc commun de son univers avec son propre fichier de surcharge (voir `lib/data/universe/universe_assets_loader.dart`, basé sur `AssetManifest` pour la découverte des `universe_*.json` — pas de liste codée en dur), puis les injecte via `availableCreationModesProvider`/`availableUniversesProvider`. Dans l'écran de création (`CharacterCreationScreen`), le joueur ne choisit que son "Mode de création", en bas de la même section que le nom et la description du personnage ; l'univers, lui, est celui du mode retenu. Ce choix pilote `selectedCreationModeIdProvider`/`selectedCreationModeProvider`/`selectedUniverseProvider`, dont dépend tout le reste du formulaire (occupations, caractéristiques, compétences…) — changer de sélection réinitialise le brouillon en cours. Chaque personnage garde une référence immuable vers le mode de création qui l'a vu naître via `Character.systemId` (voir `creationModeByIdProvider`, utilisé par la fiche de personnage pour toujours l'interpréter avec le bon jeu de règles, même si d'autres modes sont ajoutés plus tard).

### Configuration d'un univers (`assets/universes/universe_*.json`)

Un fichier `assets/universes/universe_<id>.json` porte trois choses :

1. Les **métadonnées/constantes** partagées par tous les modes de création de cet univers — nom, description, lien vers le livre de règles, seuils de réussite/échec critique.
2. L'**index `creation_modes`** : la liste des modes de création de cet univers, chacun avec son identité (`id`/`name`/`description`) et le nom du fichier JSON (`configuration_file`, relatif au même dossier) qui porte ses propres règles.
3. Le **`general_configuration`** : le tronc commun — même forme qu'un `character_sheet` de mode de création (`global_attributes`/`characteristics`/`resources`/`skills`/`occupations`) — que chaque mode de création vient ensuite compléter/surcharger.

```jsonc
{
  "id": "call_of_cthulhu",
  "name": "Call of Cthulhu",
  "description": "L'Appel de Cthulhu est un jeu de rôle d'horreur basé sur les récits de H. P. Lovecraft…",
  "rulebook_pdf_url": "https://www.chaosium.com/wp-content/uploads/2023/04/Call-of-Cthulhu-7th-Edition-Rulebook.pdf",
  "critical_success_max": 5,
  "critical_failure_min": 96,
  "creation_modes": [
    { "id": "call_of_cthulhu_classique", "name": "Classique",
      "description": "Lancez vos dés pour déterminer les valeurs de vos caractéristiques.",
      "configuration_file": "call_of_cthulhu_classique.json" },
    { "id": "call_of_cthulhu_simplifie", "name": "Simplifié",
      "description": "Affectez les valeurs 40, 50, 50, 50, 60, 60, 70 et 80 aux huit caractéristiques dans l'ordre de votre choix.",
      "configuration_file": "call_of_cthulhu_simplifie.json" }
  ],
  "general_configuration": {
    "global_attributes": [
      { "key": "age", "name": "Âge", "type": "integer" },
      { "key": "fortune", "name": "Fortune", "type": "choice",
        "choices": ["Indigent", "Pauvre", "Moyen", "Aisé", "Riche", "Richissime"] }
    ],
    "characteristics": [
      { "key": "FOR", "name": "Force", "description": "Puissance physique brute…", "type": "integer", "min": 0, "max": 100 }
    ],
    "skills": [
      { "key": "bibliotheque", "name": "Bibliothèque", "description": "Trouver une information…", "base_value": 20, "max": 100 }
    ],
    "occupations": [
      { "key": "medecin", "name": "Médecin", "description": "Praticien de la médecine…",
        "occupation_skill_points_formula": "EDU * 4",
        "occupation_skills": ["medecine", "premiers_soins", "psychologie", "sciences", "bibliotheque", "persuasion"],
        "occupation_skill_choices": 1 }
    ],
    "resources": [
      { "key": "PV", "label": "PV", "description": "Points de vie…", "type": "integer", "min": 0, "max": 100, "tone": "danger" }
    ]
  }
}
```

Le champ `name` est ce que `CreationModeConfig.universe_name` doit matcher exactement pour rattacher un mode de création à cet univers (voir `universeByNameProvider`). `critical_success_max`/`critical_failure_min` sont lus par `ConfigRulesEngine.rollSkillCheck` — un jet ≤ au premier est toujours une réussite critique, un jet ≥ au second toujours un échec critique, quelle que soit la compétence visée. Notez ce qui *manque* volontairement au `general_configuration` ci-dessus : ni `calculation_method`/`calculation_formula` sur une caractéristique, ni `formula` sur une ressource — c'est justement ce qui varie entre "Classique" et "Simplifié", donc ça vit dans les fichiers de mode plutôt qu'ici. `type`/`min`/`max` (sur les caractéristiques, ressources, attributs globaux) documentent le format attendu de la valeur ; ils ne sont pour l'instant pas exploités par le code Dart (pas de validation de saisie), c'est une réserve pour un usage futur.

### Configuration d'un mode de création (`assets/universes/*.json`)

Un fichier de mode de création (celui référencé par `configuration_file` dans l'index `creation_modes` de son univers) ne porte **que** les différences avec le `general_configuration` de son univers — pas d'`id`/`name`/`description` (déjà dans l'index), juste un `character_sheet` :

```jsonc
{
  "character_sheet": {
    "personal_skill_points": "INT * 2",
    "global_attributes": [],
    "characteristics": [
      { "key": "FOR", "calculation_method": "roll", "calculation_formula": "3D6*5" },
      { "key": "ESQ", "calculation_method": "derived", "calculation_formula": "DEX / 2" },
      { "key": "MVT", "calculation_method": "derived",
        "condition_table": [
          { "condition": "FOR > TAI && DEX > TAI", "value": 9 },
          { "condition": "true", "value": 8 }
        ] }
    ],
    "resources": [
      { "key": "PV", "formula": "(CON + TAI) / 10" }
    ],
    "skills": [
      { "key": "mythe_de_cthulhu", "name": "Mythe de Cthulhu", "description": "Connaissance interdite du Mythe…", "base_value": 0 }
    ],
    "occupations": []
  }
}
```

`CharacterSheetConfig.merge` (`lib/domain/models/creation_mode_config.dart`) combine ce fichier avec le `general_configuration` de son univers, liste par liste, **fusionnées par `key`** (`_mergeEntriesByKey`) :
- une entrée présente des deux côtés (ex. `FOR` ci-dessus) est fusionnée champ par champ — le mode ne redéfinit que ce qui change (`calculation_method`/`calculation_formula`) et hérite le reste (`name`, `description`, `type`…) du `general_configuration` ;
- une entrée présente seulement dans le fichier de mode (ex. `mythe_de_cthulhu`, une compétence propre à "Classique") s'ajoute au catalogue commun, sans toucher aux autres modes ;
- une entrée présente seulement dans le `general_configuration` (l'immense majorité des compétences/occupations) est héritée sans changement.

`personal_skill_points` est un simple scalaire : la valeur du fichier de mode si elle existe, sinon celle du `general_configuration`, sinon `"0"`. Voir `buildCreationModeConfig` (`lib/data/universe/universe_assets_loader.dart`) pour l'assemblage complet id/nom/description (venant de l'entrée `creation_modes` de l'univers) + `character_sheet` fusionné, et les tests `test/domain/models/creation_mode_config_test.dart`/`call_of_cthulhu_simplifie_test.dart` qui exercent cette fusion sur les vrais fichiers shippés (ex. "Classique" surcharge la base de Baratin à 10 alors que le tronc commun la fixe à 5).

Les chaînes `calculation_formula`/`condition_table[].condition`/`condition_table[].value`/`personal_skill_points`/`occupations[].occupation_skill_points_formula`/`resources[].formula`/`skills[].base_formula` sont interprétées par un petit évaluateur (`lib/domain/rules/formula_evaluator.dart`) qui supporte les dés (`3D6`, `d6`), l'arithmétique (`+ - * /`, parenthèses, `Floor()`, `Max(a, b, ...)`), et les conditions (`>= <= == != > <`, `&& ||`). C'est ce même évaluateur — pas de code Dart spécifique à Cthulhu — qui calcule les jets, les stats dérivées, les budgets de points de compétence et les ressources.

**Points de compétence personnels (`personal_skill_points`)** : chaque jeu définit sa propre règle pour le nombre de points que le joueur répartit librement sur *n'importe quelle* compétence à la création (CdC v7 : `INT * 2`, les « points d'intérêt personnel », ex. Nager).

Le schéma prévoit aussi `occupations[].skills_bonus` : un bonus fixe, automatique et non réparti par le joueur, qu'une occupation accorderait à des compétences précises (en pourcentage). CdC v7 n'en donne plus aucun exemple depuis l'introduction des points de compétence d'occupation ci-dessous, qui couvrent le même besoin de façon plus flexible — le champ reste disponible dans le schéma pour un futur système qui en aurait besoin.

**Points de compétence d'occupation (`occupations[].occupation_skill_points_formula`)** : en plus du crédit personnel ci-dessus, chaque occupation a son propre budget de points (CdC v7 : ex. `EDU * 4`, ou `EDU * 2 + Max(FOR, DEX) * 2` pour une occupation physique), dépensable **uniquement** sur la liste de compétences listées dans `occupations[].occupation_skills` (typiquement 5-7 compétences). `occupation_skill_choices` (souvent `1`) donne au joueur un nombre de créneaux « Compétence d'occupation bonus » : il choisit alors lui-même quelle compétence supplémentaire devient éligible à ce budget. Ce crédit est totalement séparé du pool `personal_skill_points` — les deux se cumulent sur une même compétence si le joueur le souhaite. Voir `CharacterCreationState.occupationSkillAllocated`/`occupationSkillChoiceSelections` (`lib/features/character_creation/providers/character_creation_provider.dart`) pour la logique, et la carte « Compétences » de l'écran de création pour l'UI.

**Caractéristique à choix (`calculation_method: "choice"`)** : pour une caractéristique qui n'est ni tirée aux dés ni calculée, mais choisie par le joueur dans une liste fixe d'options numériques (`choices`, ex. `["40", "50", "60", "70", "80"]`). Le mode "Simplifié" de CdC v7 assigne ainsi FOR/DEX/CON/POU/APP/ÉDU/INT/TAI — ce sont des caractéristiques primaires comme les autres, donc elles apparaissent comme un cercle tap-to-open dans la carte « Caractéristiques » de l'écran de création, au même endroit et avec le même style que les caractéristiques tirées aux dés. Le cercle ouvre `CharacteristicChoiceDialog` (`lib/features/character_creation/widgets/characteristic_choice_dialog.dart`) — la même coquille de popup que `CharacteristicRollDialog`, mais avec une liste de valeurs à choisir plutôt que des dés à lancer ; sélectionner une valeur met à jour le cercle immédiatement, avant même de valider. Elles alimentent normalement toutes les formules (stats dérivées, bases de compétence, ressources, budgets de points…) via `CharacteristicConfig.choiceValueAt`/`CharacterCreationState.resolvedCharacteristics`. La valeur stockée/persistée est la vraie valeur numérique choisie (pas son index), donc elles s'affichent sur la fiche comme un cadran numérique classique. (`choice` accepte aussi des options textuelles en théorie — voir `CharacteristicConfig.isNumericChoice` — mais CdC v7 n'en a plus d'exemple depuis que Fortune a été déplacée vers `global_attributes` ci-dessous ; à réserver à une caractéristique qui reste alimentée par des formules malgré des options textuelles.)

**Attributs globaux (`global_attributes`)** : informations propres à cet univers mais qui ne sont ni tirées, ni calculées, ni jamais lues par une formule — juste enregistrées et affichées (contrairement à une caractéristique à choix numérique, qui peut nourrir des formules). C'est la différence avec le nom/la description du personnage, communs à tout univers et donc gérés hors de ce fichier : un attribut global est spécifique à *cet* univers-ci. CdC v7 en a deux : l'âge (`"type": "integer"`, saisi en texte libre) et Fortune (`"type": "choice"`, paliers "Indigent" à "Richissime", remplaçant l'ancienne compétence Crédit). `GlobalAttributeConfig` (`lib/domain/models/creation_mode_config.dart`) porte `key`/`name`/`description`/`type`/`choices` ; pour un attribut `choice`, la valeur stockée/persistée est l'index dans `choices` (même convention qu'un choix de caractéristique), pour un `integer` c'est le nombre saisi tel quel. Persisté comme `CharacterStat` avec `kind: StatKind.attribute` (troisième valeur de l'enum, à côté de `characteristic`/`skill`) — d'où une lecture par `Character.attributes`. Dans l'écran de création, ces champs apparaissent dans la carte « Occupation », juste après le sélecteur d'occupation (un `QBSelect` pour `choice`, un `QBInput` numérique pour `integer` — pas de popup, contrairement aux caractéristiques à choix numérique ci-dessus). Sur la fiche de personnage, ils s'affichent en badge texte sous les cadrans de caractéristiques (`_attributeValueLabel` mappe l'index vers son libellé pour un `choice`).

### Extensibilité multi-système

`RulesEngine` (`lib/domain/rules/rules_engine.dart`) isole toute la mécanique spécifique à un système :

```dart
abstract interface class RulesEngine {
  String get systemId;
  CharacteristicRoll rollCharacteristic(String characteristicKey, {int bonus = 0, Random? random});
  Map<String, int> computeDerivedCharacteristics(Map<String, int> primary);
  SkillCheckResult rollSkillCheck(int targetValue, {Random? random});
}
```

`ConfigRulesEngine` (`lib/domain/rules/config_rules_engine.dart`) en est l'implémentation : générique, elle interprète n'importe quel `CreationModeConfig` (plus le `UniverseConfig` de son univers, pour les seuils de critique) plutôt que de coder en dur les règles d'un seul système. Ajouter un système (D&D 5e, Vampire…) ou une variante de règles (un futur mode "Débutant"…) qui reste décrivable par le schéma JSON ci-dessus consiste simplement à :
1. si c'est un nouvel univers, écrire son fichier `assets/universes/universe_<id>.json` avec son `general_configuration` (voir [Configuration d'un univers](#configuration-dun-univers-assetsuniversesuniverse_json)) ;
2. écrire un nouveau fichier de surcharges pour ce mode (juste ce qui diffère du `general_configuration`) et l'ajouter à l'index `creation_modes` de son univers (voir [Configuration d'un mode de création](#configuration-dun-mode-de-création-assetsuniverses)) ;
3. rien de plus — le dossier `assets/universes/` entier est déjà déclaré dans `pubspec.yaml`, `loadAllUniverseConfigs()` découvre tout `universe_*.json` qui y apparaît sans changement de code, et `loadAllCreationModeConfigs()` résout chaque entrée de leurs `creation_modes` en suivant `configuration_file`. Un nouveau mode du même univers apparaît alors automatiquement dans le menu "Mode de création". Un nouvel **univers**, lui, demanderait en plus de rendre au joueur le sélecteur d'univers retiré de `CharacterCreationScreen` : sans lui, ses modes resteraient hors d'atteinte.

Seul un système avec une mécanique réellement inédite (non descriptible en dés/arithmétique/conditions) nécessiterait une nouvelle implémentation de `RulesEngine`, câblée dans `rulesEngineProvider`.

## Prérequis

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (canal stable — projet testé avec Flutter 3.50.x / Dart 3.14.x). Les workflows épinglent `flutter-version: 3.50.1` : la CI, les builds testeurs et les binaires des stores sortent tous de la même version, et en changer est une PR à part.
  - L'interface s'écrit avec `package:material_ui/material_ui.dart`, et non `package:flutter/material.dart` : Material et Cupertino ont quitté le cœur de Flutter après la 3.47, et l'ancien chemin est déprécié.
- Un IDE avec plugin Flutter/Dart (VS Code, Android Studio…) ou juste la CLI.
- Pour lancer sur mobile :
  - **Android** : Android SDK + un émulateur configuré, ou un appareil physique en mode debug USB.
  - **iOS** (macOS uniquement) : Xcode + CocoaPods, ou un simulateur iOS.
- Vérifier l'environnement :
  ```bash
  flutter doctor
  ```

> ℹ️ Seuls les dossiers `android/` et `ios/` sont présents dans ce dépôt : il n'y a pas de support desktop (`windows/`) ni web (`web/`) configuré nativement. Voir [Limitations connues](#limitations-connues).

## Installation

```bash
git clone <url-du-dépôt>
cd questbook
flutter pub get
```

## Génération de code

Le projet utilise `build_runner` pour générer :
- les classes Drift (`*.g.dart`) à partir du schéma dans `database.dart` ;
- les classes `freezed`/`json_serializable` (`*.freezed.dart`, `*.g.dart`) pour les modèles du dossier `domain/models/`.

Les fichiers générés sont déjà commités, mais après toute modification d'un modèle `@freezed` ou du schéma Drift, régénérez-les avec :

```bash
dart run build_runner build --delete-conflicting-outputs
```

(ou `dart run build_runner watch --delete-conflicting-outputs` pendant le développement actif des modèles).

## Exécution

1. Lister les appareils/émulateurs disponibles :
   ```bash
   flutter devices
   flutter emulators
   ```
2. Démarrer un émulateur Android si besoin (remplacez l'id par celui listé ci-dessus, par ex. `questbook_test`) :
   ```bash
   flutter emulators --launch <id_emulateur>
   ```
3. Lancer l'application :
   ```bash
   flutter run -d <id_appareil>
   # ex. flutter run -d emulator-5554
   ```

Au premier lancement, `databaseInitProvider` (voir `lib/app/providers.dart`) crée la base SQLite locale et insère le système « Appel de Cthulhu v7 » (`seedDatabase`) — aucun personnage ni table de démo n'est pré-créé.

### Recharge à chaud

Une fois `flutter run` actif dans un terminal interactif, les commandes clavier standard fonctionnent :
- `r` → hot reload
- `R` → hot restart
- `q` → quitter

### Web / Desktop

Ce dépôt ne contient pas les dossiers `web/` ni `windows/`/`linux/`/`macos/`. `flutter run -d chrome` peut fonctionner en apparence, mais **la persistance Drift (SQLite via IndexedDB/OPFS) nécessite des fichiers `sqlite3.wasm` + un worker JS** qui ne sont générés qu'après `flutter create .` (ce qui ajoute les dossiers de plateforme manquants). Sans cette étape, l'appli peut rester bloquée sur l'écran de chargement/erreur. Si vous avez besoin d'une cible web ou desktop :
```bash
flutter create .
flutter run -d chrome     # ou -d windows / -d linux / -d macos
```

## Compte et synchronisation

L'app peut sauvegarder les personnages sur un compte Questbook — ouvert par
Google ou par Apple — via l'API qui vit dans un dépôt séparé :
[`questbook-back`](https://github.com/Sraime/questbook-back)
(Fastify + Prisma + PostgreSQL). Son README couvre l'installation, les variables
d'environnement et le déploiement.

**La connexion est obligatoire.** Elle a longtemps été facultative, et l'écran
de connexion proposait « Continuer hors ligne ». Ce n'était plus tenable : les
tables sont partagées avec d'autres joueurs, et confirmer sa présence à une
séance suppose d'être quelqu'un que le serveur sait nommer. Un utilisateur
purement local n'avait accès à rien de tout cela.

**Ne pas confondre avec le réseau.** Une fois connecté, perdre le réseau ne
déconnecte pas : l'app bascule en **consultation seule**, décrite plus bas.

### Deux portes, dont une réservée à iOS

L'écran de connexion propose **Google partout**, et **Apple sur iOS
seulement**. Ce n'est pas un confort offert au joueur : la guideline 4.8
d'Apple impose une option de connexion respectueuse de la vie privée dès lors
que le seul login d'une app est un service tiers, et Google Sign-In ne la
satisfait pas — il ne permet pas de masquer son adresse. Sans ce second
bouton, l'app se fait rejeter de l'App Store.

Sur Android, le paquet `sign_in_with_apple` passerait par un détour navigateur
pour répondre à un besoin qui n'existe pas là-bas : le bouton se décide donc
sur `defaultTargetPlatform`, et deux tests (`test/features/auth/
apple_button_test.dart`) tiennent cette condition, qui se perdrait sans bruit
dans un refactor.

**Le bouton est celui du paquet, pas un `QBButton` peint en noir.** Apple
impose son logo, son libellé et un encombrement au moins égal aux autres
boutons de connexion ; un bouton maison qui dérive est un motif de rejet. Seuls
la hauteur et le rayon sont alignés sur le design system.

Le nom est le point qui surprend : **Apple ne le met pas dans le jeton** et ne
le remet au client qu'une seule fois, à la toute première autorisation. Il
voyage donc dans le corps de `POST /auth/apple`, et le serveur ne s'en sert
qu'à la création du compte. Rater cette unique occasion, c'est ne plus jamais
l'avoir — le joueur devra se renommer depuis Profil.

Côté compte, Apple et Google **ne se rejoignent pas** : le relais privé
`@privaterelay.appleid.com` rend les deux adresses étrangères l'une à l'autre,
et la même personne connectée par les deux portes a deux comptes, chacun avec
ses investigateurs. Voir le README de `questbook-back` pour le détail, et le
`409` que renvoie une adresse déjà prise par un compte Google.

Un compte Apple peut aussi **ne partager aucune adresse**. Il se crée quand
même : une table se rejoint par le code du lien d'invitation, pas par
l'adresse (voir [Le lien d'invitation](#le-lien-dinvitation)). L'app affiche
alors son pseudo, ou « Joueur », là où elle aurait montré l'adresse.

Un build iOS exige l'entitlement `com.apple.developer.applesignin`
(`ios/Runner/Runner.entitlements`, référencé par `CODE_SIGN_ENTITLEMENTS` dans
les trois configurations de la cible Runner) **et** la capability
« Sign In with Apple » cochée sur l'App ID `com.questbook.questbook`. Sans
elle, la signature échoue ; le profil de provisioning, lui, n'a rien à faire à
la main puisque `fastlane` le régénère à chaque build.

### Le compte de démonstration

Sous les boutons, un lien discret : « Compte de démonstration ». Il remplace
les boutons de la carte par un identifiant et un mot de passe, pour les
relecteurs des stores — Google bloque la connexion à un compte Google depuis un
lieu inhabituel, et c'est d'où ses relecteurs testent. Un joueur n'a rien à y
faire : **aucun compte ne s'y crée**, ils sont ouverts sur le serveur par un
administrateur (voir le README de `questbook-back`, « Comptes de
démonstration »). La suite est celle de tout nouveau compte : textes, pseudo,
puis l'app.

Le formulaire vit **dans la carte, pas dans un dialogue**. L'écran de connexion
est monté par `AuthGate` à la place du routeur, sans Navigator au-dessus de
lui : un dialogue ne s'y ouvre pas, et un champ de texte n'y trouve pas
l'`Overlay` dont sa sélection a besoin. `GateScreen` donne à chaque écran de la
porte — connexion, textes, pseudo — un Navigator d'une seule page pour cette
raison. Les tests qui montent ces écrans par `home:` ne le voient pas, puisque
`MaterialApp` y fournit le sien : `demo_sign_in_test.dart` les monte par
`builder:`, comme l'app.

Pour la même raison, **se connecter ne passe plus par un état de chargement**
dans `AuthController` : `AuthGate` y montrait l'écran d'attente, et un échec
ramenait un écran de connexion neuf — sans le message, ni ce qui était saisi.

### Supprimer son compte

Tout en bas de `/profil`, dans une carte à part. Le dialogue de confirmation
énumère ce qui disparaît, et **compte les tables que le joueur anime** : elles
seront dissoutes, et disparaîtront aussi pour leurs joueurs. Dire « tes tables
seront supprimées » ne veut rien dire tant qu'on ne sait pas lesquelles.

C'est le serveur qui fait le travail, en une cascade (`DELETE /auth/me`).
L'appareil n'agit qu'ensuite, et seulement si le serveur a accepté : jetons
effacés, puis les personnages, les scénarios téléchargés et les plateaux de
session. La déconnexion, elle, épargne les personnages — ils remonteront à la
prochaine connexion. Ici il n'y a plus rien où les remonter, et les garder
serait conserver ce qu'on a demandé d'effacer.

Si le serveur refuse, rien n'est touché localement et le message s'affiche dans
le dialogue : l'appareil reste connecté à un compte qui existe toujours, ce qui
est la vérité.

### Configuration de build (`--dart-define`)

Rien n'est codé en dur : `lib/config/app_config.dart` lit deux valeurs injectées
au build.

| Define | Rôle | Défaut |
| --- | --- | --- |
| `QUESTBOOK_API_URL` | Base URL de l'API. | `http://10.0.2.2:3000` (le `localhost` de la machine hôte, vu depuis l'émulateur Android) |
| `QUESTBOOK_GOOGLE_SERVER_CLIENT_ID` | Client OAuth **Web** de Google Cloud — c'est l'audience des jetons d'identité que l'API vérifie, pas le client Android. | *(vide)* |

Si `QUESTBOOK_GOOGLE_SERVER_CLIENT_ID` est vide, le build est purement hors
ligne : ni écran de connexion, ni bandeau de compte, plutôt qu'un bouton qui ne
peut pas marcher.

Côté Google Cloud, il faut **trois** clients OAuth dans le même projet :

- un client **Web** (dont l'id est le define ci-dessus, et le seul que l'API
  accepte) ;
- un client **Android** déclarant le `applicationId` et l'empreinte SHA-1 de la
  clé de signature — celle de debug pour `flutter run`, celle du keystore de
  release (voir [Signature de release Android](#signature-de-release-android))
  pour les builds distribués ;
- un client **iOS** déclarant le bundle `com.questbook.questbook`. Son
  identifiant inversé est le schéma d'URL dans `ios/Runner/Info.plist`
  (`GIDClientID` / `CFBundleURLTypes`).

Un SHA-1 Android manquant, ou un schéma d'URL iOS absent, est la cause la plus
fréquente d'une connexion qui échoue avec « Google n'a pas renvoyé de jeton
d'identité ».

### Lancer contre le backend local

Démarrer l'API dans `questbook-back` (`docker compose -f docker-compose.dev.yml up`
puis `npm run dev`), puis :

```bash
flutter run -d emulator-5554 \
  --dart-define=QUESTBOOK_API_URL=http://10.0.2.2:3000 \
  --dart-define=QUESTBOOK_GOOGLE_SERVER_CLIENT_ID=<client-web>.apps.googleusercontent.com
```

Sur un **appareil physique**, `10.0.2.2` ne veut rien dire : utiliser l'adresse
LAN de la machine (`http://192.168.x.x:3000`) et vérifier que le pare-feu Windows
laisse passer le port.

### Comment la synchronisation fonctionne

Drift reste la source de vérité de l'UI : tous les écrans lisent les mêmes
streams locaux, connecté ou non. La synchronisation ne fait que refléter ces
lignes vers le serveur et rapatrier ce que les autres appareils ont changé.

- Chaque écriture locale marque le personnage `needsSync`, avance son
  `updatedAt` et **incrémente son `revision`** ; une suppression laisse une
  **pierre tombale** (`deletedAt`) pour que l'effacement se propage au lieu de
  disparaître silencieusement. C'est aussi elle qui retire l'investigateur
  des séances où il était inscrit : le serveur s'en charge en la recevant
  (voir le README de `questbook-back`). On supprime depuis le bas de la fiche
  `/perso/:id`, jamais depuis celle ouverte en séance.
- **La fiche part aussitôt**, sans attendre la passe suivante : création,
  ressource ajustée, objet ajouté ou retiré appellent
  `SyncController.pushCharacter`, qui envoie cette fiche-là et rien d'autre.
  Voir [Une fiche modifiée part tout de suite](#une-fiche-modifiée-part-tout-de-suite).
- Une passe fait d'abord un *push* puis un *pull*, dans cet ordre — sinon un
  personnage créé hors ligne ressemblerait, vu du pull, à quelque chose à
  supprimer.
- Les conflits se résolvent en **last-write-wins sur le personnage entier**,
  la règle qu'applique aussi l'API, donc les deux côtés désignent toujours le
  même gagnant.
- Une passe complète se déclenche à la connexion et au retour au premier plan.
- Si un **autre compte** se connecte sur l'appareil, les données locales sont
  effacées : les personnages **et** le cache des tables du compte précédent
  ne doivent pas fuiter dans la nouvelle session.

#### Une fiche modifiée part tout de suite

Une fiche n'est pas un brouillon personnel : le MJ la lit **depuis le
serveur**, pendant la partie. Or pendant une partie personne ne quitte
l'application, et les deux seuls déclencheurs d'une passe complète sont la
connexion et le retour au premier plan. Des points de vie perdus à la table
restaient donc sur le téléphone du joueur, parfois jusqu'au lendemain, sans
que rien ne le laisse voir — ni au joueur, qui voyait bien sa jauge bouger, ni
au MJ, qui lisait une valeur périmée sans savoir qu'elle l'était.

L'écriture locale reste première : la jauge bouge sous le doigt quoi que fasse
le réseau. L'envoi la suit dans la foulée, et se contente de cette fiche —
pas de *pull*, qui rapatrierait tout le compte pour une pression sur un
bouton. Un envoi refusé ne coûte rien : la fiche reste marquée, et la
prochaine passe complète la reprend.

Deux détails ont demandé du soin, et les tests de `sync_service_test.dart` les
tiennent :

- **Les envois d'une même fiche font la queue.** Deux pressions à un instant
  d'intervalle partiraient sinon de front, et la plus ancienne reviendrait en
  conflit avec la version du serveur — que l'appareil adopterait, par-dessus
  une troisième pression déjà faite.
- **`revision` existe pour cela.** Une fois le serveur d'accord, il faut
  savoir si le joueur a retouché la fiche entre-temps, sans quoi on baisse le
  drapeau sur une modification jamais envoyée. `updatedAt` ne peut pas
  répondre : **Drift range une date à la seconde**, et deux pressions sur une
  jauge tombent dans la même. Le symptôme était exactement celui qu'on
  cherchait à corriger — l'écran à 11 PV, le serveur à 12 — et il n'apparaît
  qu'à la vitesse d'un vrai doigt. Le compteur, lui, ne se confond pas. Il ne
  quitte jamais l'appareil : le serveur n'en a que faire, c'est `updatedAt`
  qui arbitre entre deux téléphones.

Les personnages créés avant cette fonctionnalité sont poussés tels quels à la
première connexion (migration Drift v1 → v2, voir `lib/data/local/database.dart`).

### Tables : le choix inverse

Les tables ne suivent **pas** ce modèle. Une table est partagée entre plusieurs
comptes qui la modifient en même temps ; en faire une source de vérité locale
obligerait à résoudre des conflits sur des données que l'utilisateur ne
contrôle pas seul. L'onglet Tables lit donc l'API directement (`FutureProvider`
dans `lib/features/tables/providers/`). La maquette locale des débuts a été
supprimée par la migration Drift v2 → v3.

Ce que le téléphone garde, depuis la v4, c'est la **dernière réponse** du
serveur (table `RemoteCache`), et rien de plus : jamais un brouillon, jamais
une modification en attente. Sans réseau, l'onglet rejoue cette copie en
annonçant sa date plutôt que d'afficher une erreur — voir ci-dessous.

L'entrée est volontairement opaque : elle stocke l'enveloppe JSON brute, qui
repasse par le `fromJson` du chemin normal. Recopier la forme du serveur en
colonnes imposerait une migration à chaque champ ajouté à l'API, pour un cache
qu'on ne fait que relire.

### Le lien d'invitation

L'e-mail d'invitation porte un lien `https://questbook.nextuscorp.com/invitations/<code>`.
**Le code est à usage unique, et c'est lui qui fait foi, pas l'adresse** : le
compte connecté dans l'app l'échange contre une place
(`POST /invitations/redeem`), quelle que soit son adresse. C'est ce qui permet
à un compte Apple, dont l'adresse est un relais que le MJ ne connaît pas —
voire aucune —, de rejoindre une table.

Le lien prend l'un de trois chemins :

| Situation | Ce qui se passe |
| --- | --- |
| L'app est installée | Android (App Links) ou iOS (lien universel) ouvre l'app directement. |
| L'app est installée, mais le lien s'ouvre dans le navigateur | La page propose « Rejoindre la table », qui ouvre l'app par `questbook://invitations/<code>` (une URL `intent://` sur Android). |
| L'app n'est pas installée | La même page renvoie vers le Play Store ou l'App Store. Une fois installée et le joueur connecté, il rouvre le lien. |

Côté code, `lib/features/tables/invitation_link.dart` :

- `pendingInvitationProvider` écoute `app_links` dès le premier écran, et garde
  le code tant que personne n'est connecté ou n'a accepté les conditions.
  L'écran de connexion le dit alors au joueur.
- `InvitationLinkHandler`, posé par `AuthGate` dans la seule branche où l'app
  s'affiche, échange le code, ouvre la table et confirme ; ou affiche le refus
  du serveur (déjà utilisée, expirée, déjà à la table).

**La gestion des liens de Flutter est coupée** (`flutter_deeplinking_enabled`
dans le manifeste, `FlutterDeepLinkingEnabled` dans `Info.plist`). Laissée
active, elle enverrait aussi le chemin à go_router, qui n'a pas de route
`/invitations` et afficherait une erreur par-dessus l'échange.

Pour qu'un téléphone ouvre l'app plutôt que le navigateur, il doit croire que
le domaine la revendique. Le serveur publie pour cela
`/.well-known/assetlinks.json` et `/.well-known/apple-app-site-association`
(voir le README de `questbook-back`), et l'app déclare le domaine de son côté :

- **Android** : un `intent-filter` `autoVerify` sur `https`, hôte
  `questbook.nextuscorp.com`, préfixe `/invitations/`. Android vérifie
  `assetlinks.json` à l'installation, qui doit lister l'empreinte du
  certificat qui a signé l'app installée. **Un build de debug n'y figure
  pas** : sur l'émulateur, on approuve le domaine à la main.

  ```powershell
  adb shell pm set-app-links-user-selection --user 0 `
    --package com.questbook.questbook true questbook.nextuscorp.com
  adb shell am start -a android.intent.action.VIEW `
    -c android.intent.category.BROWSABLE `
    -d "https://questbook.nextuscorp.com/invitations/<code>"
  ```

  L'app appelle alors l'API de son build : contre le backend local, un code
  semé dans la base de dev suffit, le domaine du lien n'y change rien.

- **iOS** : l'entitlement `com.apple.developer.associated-domains`
  (`applinks:questbook.nextuscorp.com`), **et** la capability « Associated
  Domains » cochée sur l'App ID `com.questbook.questbook`. Sans elle, la
  signature échoue. Les profils n'ont rien à faire à la main : `fastlane` les
  régénère à chaque build, et ils prennent la capability au passage.

### Consultation seule (hors ligne)

Ce que voit un utilisateur déjà connecté mais sans réseau :

- ses personnages et ses tables, **en lecture** ;
- un bandeau « Hors ligne — consultation seule » en haut de l'app, avec un
  « Réessayer » ;
- la date de la copie affichée sur l'onglet Tables et sur le détail d'une
  table ;
- **aucun bouton d'écriture** : ni création de personnage ou de table, ni
  réponse à une session, ni invitation, ni transmission du MJ. Ils sont retirés
  plutôt que désactivés, et le bandeau dit pourquoi — un bouton grisé sans
  explication se lit comme une panne.

La connectivité est **mesurée, pas déclarée** (`connectivityProvider` dans
`lib/app/remote_providers.dart`) : un téléphone peut afficher quatre barres
derrière un portail captif, donc ce qui compte est de savoir si le serveur
répond. Chaque requête rend son verdict à l'`ApiClient`, et tant que la réponse
est non, une sonde légère (`GET /health`, toutes les 20 s, plus au retour au
premier plan) continue de demander — sinon un utilisateur qui retrouve la 4G
resterait bloqué sur sa copie sans rien pour l'en sortir. Dès que le réseau
revient, les tables sont rechargées.

Un refus du serveur (403, 404…) n'est **pas** un motif de repli sur le cache :
c'est une nouvelle réelle à propos du compte, et afficher les tables d'hier
par-dessus l'enterrerait. Seule une panne réseau déclenche le repli.

Le cache est rattaché à un compte et effacé à la déconnexion : sur un téléphone
partagé, personne ne doit tomber sur les tables du joueur précédent. Android
désactive les sauvegardes (`allowBackup=false`) ; iOS exclut Application
Support d'iCloud. Les jetons et l'email du compte connecté restent dans le
Keystore / Keychain de l'appareil, sans synchronisation iCloud.

Un cas se tient à la frontière des deux modèles : le personnage qu'un joueur
inscrit à une session. Le choix se fait dans une liste lue en local, mais c'est
l'identifiant qui part au serveur, lequel ne connaît que les personnages déjà
synchronisés. Un personnage créé hors-ligne et jamais poussé revient donc en
404, et la boîte de dialogue invite explicitement à synchroniser.

La fiche d'un autre participant, elle, est lue en ligne et n'est jamais écrite
sur l'appareil : elle appartient à quelqu'un d'autre, et c'est à lui de la
changer.

### Mode MJ (tablette et téléphone)

Le mode MJ (`lib/features/game_master/`) est le seul écran déclaré **hors du
`StatefulShellRoute`** : une partie prend l'appareil entier, et la barre
d'onglets n'y mène nulle part. « Quitter le mode MJ » ramène au détail de la
table.

**Aucun écran n'est refusé** : c'est la disposition qui s'adapte, pas l'accès.
`game_master_layout.dart` (`measureGameMasterLayout`) tranche entre deux
présentations du même contenu, à partir de la place disponible — 900 × 560
points, ce qu'il faut pour étaler le rail, la carte et le tiroir de front :

| Disposition | Quand | Ce que ça donne |
| --- | --- | --- |
| `rail` | Tablette en paysage | Rail de sept volets à gauche, tiroir d'assets ouvert à droite de la carte |
| `tabs` | Téléphone, tablette en portrait, fenêtre réduite | Onglets sous l'entête, tiroir en surimpression |

En disposition compacte, les volets tiennent dans une barre d'onglets **en
icônes seules** : sept libellés dans la largeur d'un téléphone seraient
illisibles. Faute de rail, l'entête accueille le nom de la table et le bouton
de sortie.

Ce qui reste aux onglets au repos décide du reste, et `_PanelTabs` a donc
deux seuils plutôt qu'une règle unique :

| Volets | Ce qui est nommé |
| --- | --- |
| Deux | Tous, au repos comme à l'actif |
| Trois à six | Seul l'actif, qui prend la place que les autres ne réclament pas |
| Sept et plus | Aucun : tous se partagent la largeur, le fond doré dit l'actif |

Le troisième cas est né du septième volet. Jusque-là, l'actif se payait un
libellé ; **Détails** s'est alors affiché « Dét… » sur fond doré, et un
libellé tronqué renseigne moins qu'une icône seule tout en salissant la
barre. `test/features/game_master/panel_tabs_test.dart` monte l'écran sur
360 points de large et échoue si un nom de volet apparaît amputé.

#### Le même écran, vu d'une chaise de joueur

Un joueur qui participe ouvre **la même route**, et c'est `SessionSeat`
(`game_master/models/session_seat.dart`) qui décide de ce qu'il y trouve.

**Le rôle se lit sur la table, pas sur la route.** Une restriction posée sur
le chemin se contourne en tapant l'autre adresse ; un rôle déduit de
l'appartenance à la table ne se contourne pas. Tant que la table n'a pas
répondu, on est joueur — ouvrir les volets du MJ pour les refermer ensuite
montrerait une seconde ce qui ne le regarde pas.

| | MJ | Joueur |
| --- | --- | --- |
| Volets | Les sept | **Plateau**, **Investigateurs** et **Indices** |
| Volet d'accueil | Détails | Plateau |
| Plateau | `BoardPanel`, son tiroir et ses gestes | `WatchedBoardPanel`, en lecture |
| Investigateurs | Les fiches, puis les PNJ qu'il prépare | Les fiches seules, la sienne modifiable |
| Indices | `CluesPanel` : ajouter, corriger, partager | `SharedCluesPanel` : lire ce qu'on lui a ouvert |

Ni **Détails** — la séance ne se corrige pas depuis sa chaise, et l'entête en
dit déjà l'heure et le lieu — ni **Scénario**, que le MJ raconte et ne montre
pas, ni **Notes**, qui sont les siennes. Les **Règles** restent à `/regles`
pour tout le monde. Les PNJ portent eux-mêmes la phrase « tes joueurs ne les
voient pas » : le volet s'arrête donc aux investigateurs, et le filet qui les
sépare avec.

Trois volets au lieu de sept changent la barre d'onglets : celui qu'on
regarde a la place d'être **nommé**, là où sept imposent l'icône seule. Un
joueur qui n'a pas l'habitude de l'écran en a besoin.

Le plateau du joueur est **en lecture, pas désactivé** : aucun tiroir, aucune
cible de dépôt, aucune poignée, aucun geste câblé. Il n'y a rien à griser, et
rien qu'un joueur puisse envoyer — le serveur réserve l'écriture au MJ de
toute façon. Le fond de carte est le même des deux côtés (`BoardSurface`), et
un pion acheté par le MJ se dessine chez un joueur qui ne le possède pas :
c'est l'achat qui décide de ce qu'on pose, pas de ce qu'on voit.

Il se branche sur `liveSessionBoardProvider`, qui enchaîne deux sources : un
`GET /sessions/:id/board` pour avoir un plateau tout de suite — et surtout
pour rafraîchir le jeton, la poignée de main d'un socket n'ayant pas
d'intercepteur pour le faire à sa place — puis le canal `wss` qui renvoie le
plateau entier à chaque poussée. Le provider est `autoDispose` : le socket se
ferme en quittant le volet.

**Ce dernier point tient à un détail d'implémentation**, et c'est pourquoi
`socket_lifecycle_test.dart` le fixe : `_panelBody` ne construit qu'un volet à
la fois, si bien que `WatchedBoardPanel` est démonté dès qu'on le quitte. Le
jour où l'on voudra garder l'état d'un volet en le laissant monté, un
`IndexedStack` suffirait à laisser un socket ouvert toute la soirée — rien ne
se verrait à l'écran, et une table de cinq joueurs qui font l'aller-retour
entre les volets ferait tenir au serveur des dizaines de sockets fantômes. Le
MJ, lui, n'en ouvre jamais aucun : il écrit le plateau, c'est le joueur qui
écoute.

**Une coupure ne vide pas la table.** La dernière valeur reste à l'écran et un
bandeau dit qu'elle ne bouge plus ; elle y reste tant que le MJ n'a rien
repoussé, même une fois le canal rebranché. À noter pour les tests : Riverpod
présente cet état tantôt en `AsyncError`, tantôt en `AsyncLoading` selon qu'il
retente déjà, et les deux portent la valeur précédente — le volet lit donc
« ai-je un plateau ? » et « est-ce qu'il bouge encore ? » plutôt que de filtrer
les cas d'`AsyncValue`.

**`BoardLiveClient` annonce la chute avant de retenter**, et c'est ce qui rend
ce bandeau atteignable : il se reconnectait d'abord en silence, si bien que le
flux n'émettait que des plateaux et qu'un joueur regardait une table figée sans
le savoir — il attendait un pion déjà arrivé chez les autres. La chute passe
donc en `BoardInterrupted` dans le flux, puis la boucle reprend ; le plateau que
la reconnexion rapporte efface le bandeau de lui-même.

Le délai de détection n'est pas nul : un réseau qui disparaît sans prévenir
laisse la socket ouverte jusqu'au `pingInterval`, soit vingt secondes. Un
Wi-Fi coupé franchement, lui, ferme la socket tout de suite et le bandeau
apparaît dans la seconde.

#### Les indices, et qui les lit

Le MJ ajoute ses indices en markdown dans le volet **Indices**
(`panels/clues_panel.dart`), les relit rendus plutôt qu'en source — c'est ce
que le joueur lira —, les corrige, les supprime, et coche pour chacun les
joueurs de la table autorisés à le lire. À qui un indice est ouvert se lit
là, cases cochées, et nulle part ailleurs : un compteur sur la carte ne
nommait personne et occupait la ligne.

**Ces cases décident seules de ce qui part.** La liste envoyée est celle des
noms montrés, et non celle que le serveur renvoyait : un destinataire qui
n'est plus joueur de la table n'apparaît sur aucune case, et repartait
pourtant dans l'appel. Le MJ voyait un seul nom coché, validait, et l'indice
restait ouvert à deux personnes.

**La liste ne porte que des titres, et le texte s'ouvre dans une fenêtre**
(`design_system/components/qb_reader_dialog.dart`), la même des deux côtés de
l'écran — et désormais aussi pour un PNJ et pour l'écran d'un scénario, ce qui
l'a fait sortir du mode MJ où elle était née. Seul
le bas change : **tous les gestes du MJ sont là** — Partager, Modifier,
Supprimer — et le joueur n'en a aucun. Ils sont au même endroit parce qu'on
les prend au même moment : on relit l'indice, et on décide alors de le
donner, de le reprendre ou de s'en débarrasser. Le formulaire, lui, ne sait
qu'enregistrer ; la suppression y vivait, ce qui demandait d'ouvrir une
correction pour ne rien corriger.

Partager et Modifier remplacent la fenêtre de lecture au lieu de s'empiler
dessus, deux fenêtres l'une sur l'autre ne laissant plus voir ni l'une ni
l'autre sur un téléphone ; Supprimer se règle sur place, en deux temps. Et
comme `QBDialog` ne fait pas défiler son contenu, le lecteur borne le sien à
60 % de la hauteur de l'écran : un indice n'a pas de longueur convenue.

Le joueur a le même onglet, avec un autre volet (`panels/shared_clues_panel.dart`)
et **un autre appel** : `GET /sessions/:id/clues/mine`, qui ne rend que les
indices ouverts, sans destinataires ni compteur. La liste entière dirait ce
qu'il n'a pas reçu, et deux types distincts (`RemoteClue`, `RemoteSharedClue`)
évitent qu'un champ de trop finisse par voyager vide plutôt qu'absent.

#### Ce que le scénario apporte à la séance

Une séance qui joue un scénario mélange **deux piles** dans ces deux volets :
ce que l'aventure livre, et ce que le MJ a écrit. Le serveur les renvoie dans
le même appel, celles du scénario d'abord, avec un `origin` que
`RemoteNpc.isEditable` et `RemoteClue.isFromScenario` traduisent en gestes.

Ce qui vient de l'aventure appartient à son auteur : un PNJ s'ouvre **en
lecture** au lieu du formulaire, et un indice ne garde que **Partager** — sans
Modifier ni Supprimer, puisque c'est précisément pour être transmis que le
scénario l'a écrit. Chaque carte porte la mention « du scénario » : sans elle,
l'absence des boutons se lirait comme une panne plutôt que comme une règle.

Le volet **Scénario** du mode MJ, lui, ne répète ni les uns ni les autres : ils
ont leurs volets, où le MJ peut s'en servir au lieu de seulement les relire.

L'écran d'un scénario (`features/scenarios/scenario_detail_screen.dart`)
montre les deux de la même façon : des **cartes qu'on touche**, et non de la
prose déroulée. Une aventure en compte une douzaine, et les lire toutes pour
retrouver le pharmacien de Salins revenait à relire le scénario. Le texte
s'ouvre dans la même fenêtre de lecture qu'en séance.

Le même écran porte un **sommaire**, construit sur les titres `##` du déroulé
(`scenario_outline.dart`, testé à part parce que c'est du texte qui entre et
du texte qui sort). Une aventure ajoutée au catalogue a donc son sommaire sans
que personne n'y pense. Deux conséquences dans le code :

- le document défile en `SingleChildScrollView` et non en `ListView` : sauter
  à une section demande que cette section soit **dans l'arbre**, ce qu'une
  liste qui ne construit que le visible ne garantit pas ;
- la ligne de titre reste dans le markdown de sa section — `QBMarkdown` seul
  décide à quoi ressemble un titre, et le découpage ne doit rien y changer.

Un bouton flottant en bas à droite ramène au sommaire, et n'apparaît qu'une
fois celui-ci hors de vue : le proposer à qui le regarde déjà mangerait un
coin d'écran pour rien.

Deux noms à connaître, parce qu'ils changent : les **annexes** d'un scénario
sont devenues ses **indices**. `RemoteScenarioDetail.fromJson` relit encore la
clé `annexes` — un scénario téléchargé avant cette version dort sous cet
intitulé dans la base locale, et il se lit hors ligne : le refuser coûterait sa
soirée à quelqu'un.

#### Rattraper une correction du catalogue

Un scénario téléchargé reste tel qu'il a été reçu : le serveur ne pousse rien,
et une séance en cours ne doit pas voir son déroulé changer sous les yeux du
meneur. C'est donc à l'app de s'apercevoir qu'une correction est passée.
Quand la liste vient du réseau et que la copie gardée est plus ancienne,
**« Mettre à jour » apparaît à côté d'« Ouvrir »** sur la carte du scénario.
Le geste est celui du téléchargement, qui écrase déjà la ligne existante.

La comparaison se fait entre l'`updatedAt` rangé dans la copie locale et celui
que la liste vient de rendre : **deux dates émises par le serveur**. Celle du
téléchargement, qui existait déjà en base (`downloadedAt`), ne servirait pas —
elle vient de l'horloge de l'appareil, qui peut dériver de plusieurs minutes et
ferait alors croire à une copie plus récente que l'original.

`ScenariosOverview.isOutdated` refuse trois fois avant de proposer, et chaque
refus a sa raison : ce qui n'est pas téléchargé n'a rien à mettre à jour ; une
liste qui vient du cache ne peut rien avoir appris, ce qui tient lieu de test
de connexion sans regarder `connectivityProvider` ; et un serveur qui ne date
pas ses aventures ne permet aucune comparaison. Reste le cas d'une copie sans
date, antérieure au mécanisme : rien ne prouve qu'elle soit à jour, donc l'app
propose **une fois**, après quoi la copie porte la sienne.

**Rien n'est poussé en direct.** Un indice transmis pendant que le joueur
regarde ailleurs apparaît **à l'ouverture du volet** : autour d'une table, le
MJ dit à voix haute qu'il vient de transmettre quelque chose. C'est
`myCluesProvider`, en `autoDispose`, qui le permet — pas par souci de
mémoire, mais parce qu'une liste gardée en vie resterait celle de l'arrivée
du joueur.

Le rendu markdown est celui des scénarios : `QBMarkdown`
(`design_system/components/qb_markdown.dart`), sorti de l'écran des scénarios
le jour où il a eu son troisième consommateur.

### Les deux bornes d'une séance

Une séance ne s'éteint pas à l'heure dite : on joue, et la partie déborde
toujours. Le serveur envoie donc deux instants avec chaque session, et l'app
les lit tels quels — la règle lui appartient, et deux implémentations
finiraient par diverger.

| Champ | Ce qu'il vaut | Ce que l'app en fait |
| --- | --- | --- |
| `closesAt` | Début + 24 h | `isPast`, donc le partage entre « Sessions » et « Sessions passées », et l'accès au mode MJ. |
| `answersCloseAt` | Le plus tard entre le début et création + 1 h | `acceptsAnswers`, donc « Je viens » / « Je passe » et le choix du personnage. |

`isUnderway` s'en déduit : commencée, pas encore close. C'est l'état d'une
séance qu'on est en train de jouer, et c'est lui qui choisit le mot du bouton
sur la carte — **Préparer** avant l'heure, **Animer** pendant.

Une réponse mise en cache par une version d'avant la règle n'a ni l'un ni
l'autre ; le constructeur de `RemoteGameSession` retombe alors sur le début de
la séance, et sur la fenêtre de 24 h pour `closesAt`. C'est le seul endroit de
l'app où ces durées sont écrites.

**Le mode MJ s'ouvre sur le volet Détails**, et non sur le plateau : on y
arrive surtout avant la partie, pour vérifier l'heure, le lieu ou le scénario.
Poser des pions est le geste d'un soir ; relire ce qu'est la séance, celui de
tous les jours qui précèdent.

Le volet **Détails** est celui par lequel une session se corrige. Il réutilise
le formulaire de création (`tables/widgets/session_form.dart`) et n'envoie que
les champs qui ont bougé — une date renvoyée telle quelle ressemblerait, vue
du serveur, à un report, et réveillerait toute la table. Enregistrer laisse le
MJ sur place, avec un toast pour toute confirmation : on corrige une heure
sans sortir de la partie en cours. Annuler la session, en revanche, referme le
mode MJ — il n'y a plus rien à y animer.

Le plateau, lui, est le seul volet à ne pas tenir tel quel : la carte et un
tiroir de 280 points ne cohabitent pas sur un téléphone. Le tiroir y **recouvre
la carte** au lieu de la pousser, démarre rangé, et **se range de lui-même dès
qu'on tire un pion** — le garder ouvert reviendrait à viser derrière lui. Une
languette et une bande de carte restent visibles : on voit toujours ce qu'on
recouvre.

La disposition est remesurée à chaque `build` : pivoter l'appareil en pleine
partie bascule du rail aux onglets sans quitter la session.

**L'état du plateau reste sur l'appareil**, dans la table Drift
`session_boards` (clé primaire `{sessionId, accountId}`, voir
`data/local/session_board_dao.dart`). Deux raisons : le plateau se manipule
pion par pion pendant la partie, souvent loin d'un réseau fiable, et il ne
regarde que le MJ. Les pions y sont rangés en JSON opaque — même parti pris que
`remote_cache` : la forme d'un pion peut changer sans migration. Les positions
et les tailles sont des **fractions de la carte**, jamais des pixels, pour que
le plateau se retrouve identique d'un écran à l'autre. Comme le cache et les
scénarios téléchargés, la table est vidée à la déconnexion.

**Le plateau se reconstruit seul.** Pions, sélection et poignées vivent dans
des `ValueNotifier` détenus par le volet, et seule la pile du plateau les
écoute. Un glissement ne repasse donc ni par l'écran MJ ni par le tiroir :
les faire remonter reconstruisait le rail, l'entête et les vignettes à chaque
image, et le pion traînait derrière le doigt. La carte, elle, est isolée dans
un `RepaintBoundary` pour ne pas être repeinte pendant qu'un pion bouge.

Les pions restent des enfants directs de la pile du plateau. Les regrouper
dans une pile à eux, si tentant que ce soit pour la lisibilité, leur fait
perdre le toucher.

Le tiroir tient son catalogue dans `models/board_catalog.dart` : les cartes
d'un côté, les pions rangés par rayon de l'autre, chacun avec un nom. Ajouter
une carte, c'est une image sous `assets/board/` et une entrée dans la liste.
La recherche porte sur ce nom et sur le titre du rayon, sans casse ni accents,
et déplie au passage les rayons repliés.

#### Les pions achetés

Le catalogue n'est plus une constante : c'est la somme d'un socle commun et de
ce que le compte a acheté, assemblée par `boardAssetSectionsFor` et servie par
`boardCatalogueProvider` (`features/assets/providers/owned_assets_provider.dart`)
au tiroir comme à `/assets`.

**Un pion acheté se range dans les rayons existants, d'après sa nature** — le
Grand Ancien est un personnage, il se trouve avec les personnages — et non dans
une vitrine « ma collection » à part. Deux endroits où regarder pour une même
question (« qu'est-ce que je peux poser comme PNJ ? ») se seraient écartés un
peu plus à chaque achat. `boardSectionTitleFor` fait ce rangement à partir du
`BoardTokenKind`, et un test vérifie que le socle lui-même s'y conforme, ce qui
interdit à un rayon de dériver de la nature qu'il affiche. Les achats arrivent
en fin de rayon : repérables, sans déplacer ce que le MJ a l'habitude de
trouver en tête.

La boutique n'envoie qu'une `assetKey`, et le dessin qui lui correspond vient
de l'un de deux endroits :

- **embarqué dans l'app**, dans `purchasableBoardAssets` : le Grand Ancien, et
  tout pion dont l'image est sous `assets/` ;
- **hébergé par le serveur**, pour les pions ajoutés depuis le backoffice, sans
  release : `hostedAssetsProvider`
  (`features/assets/providers/hosted_assets_provider.dart`) lit `GET /assets`
  et descend chaque image une fois.

Une clé connue ni de l'un ni de l'autre est ignorée — le tiroir s'ouvre sans
rubrique vide ni pion sans visage.

Les pions hébergés sont **tous** chargés, possédés ou non, puisqu'un joueur
dessine ceux que pose le MJ ; c'est la possession qui décide de ce que le
tiroir propose, pas de ce que le plateau sait dessiner. Ils tiennent **hors
ligne** : la liste est gardée dans `remote_cache` (`assets.hosted`), les images
sous `hosted_assets/` dans le dossier de support de l'app, nommées
`<clé>-<hash>`. Une image remplacée au backoffice change de hash, descend une
fois, et l'ancienne s'efface ; une image pas encore descendue laisse le pion à
sa forme. Ces fichiers ne dépendent pas du compte et survivent à la
déconnexion — ce sont les mêmes pour tout le monde. La liste se relit au
lancement, en tirant la boutique vers le bas et après un achat.

**Les cartes arrivent par le même chemin.** Un asset de nature `map` n'est pas
un pion : `hostedDownloadsProvider` descend tout, puis `hostedAssetsProvider`
garde les pions et `hostedMapsProvider` les cartes, chacune avec les
proportions que l'API lit dans son image (`width`, `height`). Une carte
possédée rejoint le manoir et la grille dans `boardMapsCatalogueProvider`, que
lisent le volet « Carte » du tiroir et la section « Cartes » de `/assets`.
Le plateau ne retient que son identifiant (`SessionBoard.mapId`, la clé de
l'asset), résolu à chaque dessin parmi **toutes** les cartes hébergées : le
joueur voit celle du MJ sans l'avoir, et une carte dont l'image n'est pas
encore descendue montre la grille. En boutique, un article dont la clé est
celle d'une carte se range dans le rayon **Cartes**.

Un pion posé garde cette clé (`BoardToken.assetKey`, absente des plateaux
enregistrés avant la boutique, et c'est très bien : le socle se décrit
entièrement par sa forme et sa couleur). **Un pion dont le lecteur ne possède
pas l'asset se rend en rond rouge** plutôt que de disparaître : perdre une
position en silence serait pire que l'afficher au mauvais visage. Ce repli n'est
plus théorique depuis que le plateau remonte au serveur : un joueur qui regarde
la séance lit les pions du MJ, et n'a aucune raison de posséder les assets que
celui-ci a achetés.

#### Le pion d'un personnage

Pour une séance, **le MJ** donne un pion à chaque investigateur et à chaque PNJ,
parmi les pions de personnage qu'il possède (`characterTokensOf`). **Le joueur
ne choisit rien** : le plateau est celui du MJ, et la fiche d'un investigateur
ne porte aucun pion. Le choix se fait depuis la pastille de chaque carte du
volet Personnages — investigateurs et PNJ, ceux du scénario compris — que seul
le MJ voit. La référence est `asset:<clé>` pour un pion acheté, `socle:<couleur>`
pour un pion du socle, qui n'a pas de clé ; `boardAssetForRef` la retraduit en
pion. Les deux vivent sur le serveur et pour la séance seulement : celui de
l'investigateur sur sa participation (`PUT /sessions/:id/attendances/:userId/token`,
que le détail de la session renvoie), celui du PNJ à côté de la séance
(`PUT /sessions/:id/npcs/:npcId/token`). Un joueur qui change d'investigateur
perd le pion, choisi pour l'autre.

Le tiroir du plateau place ces personnages **en tête du rayon Personnages**, sous
leur nom : **fond jaune pour un investigateur, rouge pour un PNJ**. Le pion
d'origine reste dessous, anonyme, et se pose toujours seul.

Posé, le pion garde le lien (`BoardToken.character` : `investigator` avec le
joueur, ou `npc`). Sa barre d'actions gagne un bouton qui **ouvre la fiche du
moment** : un PNJ renommé depuis s'ouvre sous son nouveau nom, et un personnage
sorti de la session le dit au lieu d'ouvrir une fiche vide. **Un pion lié se
dessine même quand le lecteur ne possède pas son asset** : c'est le MJ qui l'a
acheté, et le joueur qui regarde le plateau doit voir ce pion, pas un rond rouge.

Les clés possédées viennent de `/shop/items`, dont le résumé porte déjà `owned`
et `assetKey`. Elles sont gardées dans `remote_cache` comme les tables et les
scénarios, alors que la boutique elle-même ne se lit pas hors ligne : il n'y a
rien à acheter sans réseau, mais une partie se joue parfois sans couverture, et
un MJ dont les pions payés disparaîtraient du tiroir à ce moment-là n'aurait
aucun moyen de les retrouver.

L'écriture suit le geste : pendant un glissement l'état ne vit qu'en mémoire,
et il part sur le disque à la fin du geste. Les notes, elles, s'enregistrent
500 ms après la dernière frappe — une transaction SQLite par caractère serait
absurde.

Une limite assumée pour l'instant : les fiches des joueurs viennent de l'API
une par une (`GET /sessions/:id/attendances/:userId/character` est le seul
appel qui les autorise) — le volet Personnages en montre le résumé et ouvre
la fiche entière, la même qu'à la table — et ne sont donc **pas lisibles hors
ligne**.

##### Sa propre fiche se modifie sans quitter la séance

Une partie fait perdre des points de vie, et on les décomptait en sortant de
l'écran de la séance pour y revenir ensuite. Toucher **sa** carte dans le volet
Investigateurs ouvre donc la fiche modifiable — jauges, inventaire, lancer de
dé — et non plus la copie en lecture. Celle d'un camarade reste en lecture, et
le MJ ne modifie celle de personne : c'est `authControllerProvider` qui
tranche, en comparant le compte connecté au `userId` de la présence.

C'est le même écran que sous `/perso/:id`, pas une seconde version qui
dériverait : `CharacterSheetBody` a été extrait de `CharacterSheetScreen` pour
être posé tel quel dans une feuille (`widgets/own_character_sheet.dart`). La
route garde donc un seul corps, et un bouton ajouté à la fiche apparaît des
deux côtés sans y penser.

Ce qui reste en lecture y reste : caractéristiques et compétences ne se
modifient nulle part dans l'application, et la séance n'est pas l'endroit pour
commencer. Le MJ, lui, voit le changement **au rafraîchissement** — la fiche
part au serveur dans le même geste (voir [Une fiche modifiée part tout de
suite](#une-fiche-modifiée-part-tout-de-suite)), mais rien ne la pousse vers
son écran ; seul le plateau a un canal temps réel.

##### Le plateau remonte au serveur

Il ne quittait pas l'appareil. Il remonte depuis que les joueurs doivent le
regarder bouger, par `PUT /sessions/:id/board` après chaque geste terminé —
poser, déplacer, redimensionner, retirer, changer de carte.

**Le local reste la vérité, et l'ordre des deux écritures le dit** : le DAO
d'abord, la poussée ensuite, jamais l'inverse. Une soirée dans une cave sans
couverture continue de marcher, et le MJ n'attend jamais un aller-retour pour
voir son pion se poser — la poussée n'est pas attendue.

Une poussée refusée n'est pas une panne : le plateau est intact sur l'appareil,
ce sont les joueurs qui regardent une copie périmée. L'écran retient qu'il reste
quelque chose à pousser et **réessaie au retour de la connexion**
(`connectivityProvider`). Sans cela, un MJ ayant déplacé ses pions hors
couverture les verrait figés chez ses joueurs jusqu'à son geste suivant, qui
peut ne jamais venir si la partie se termine sur ce plateau.

Un geste terminé vaut une poussée, pas une par image : `BoardPanel` ne remonte
qu'à la fin d'un glissement, et c'est la même frontière qui évitait déjà
soixante écritures SQLite par seconde. Les **notes** ne remontent pas du tout —
ce que le MJ y écrit ne regarde que lui.

Corollaire assumé : un MJ qui change de tablette en pleine partie repart d'une
carte vierge, puisque c'est l'appareil qui sait. Le serveur détient bien la
dernière poussée, mais la relire écraserait le cas inverse — la tablette qui a
joué hors ligne — et il faudrait alors arbitrer entre les deux.

##### Projeter le plateau sur l'écran de la salle

Le bouton de projection, dans l'entête du mode MJ et pour le MJ seul, ouvre
`showProjectionDialog` : il crée un **lien public**, qu'on copie ou qu'on
ouvre, et qui montre le plateau en lecture seule sur une télé ou un
vidéoprojecteur, sans compte. C'est la même poussée qui l'alimente : rien
de plus n'est envoyé par l'app.

Le lien ne vaut que pendant la séance, du début à la clôture vingt-quatre
heures plus tard. « Nouveau lien » et « Arrêter » révoquent le précédent, et
le serveur éteint aussitôt les écrans qu'il avait ouverts.

**L'appareil garde le lien** (`projectionLinkProvider`, dans `remote_cache`,
rattaché au compte et effacé à la déconnexion), parce que le serveur n'en a
que l'empreinte et ne sait pas le redonner. Sans cela, rouvrir l'app en pleine
partie obligerait à en générer un autre, et l'écran de la salle s'éteindrait.
À l'ouverture, `GET /sessions/:id/projection` dit s'il vaut encore : un lien
remplacé depuis un autre appareil ou arrêté disparaît plutôt que d'envoyer la
salle sur une page morte. Hors ligne, celui de l'appareil reste affiché.

La page elle-même, et ce qui la rend inoffensive, vit côté serveur : section
« Le mode projection » du README de `questbook-back`. **Elle redessine le
plateau sans l'app**, en recopiant `watched_board_panel.dart` et
`board_token_view.dart` : changer la forme d'un pion, ou embarquer une carte
ou un pion de plus, demande la même retouche dans
`questbook-back/web/projection/`.

#### Les personnages non-joueurs

Sous les fiches des joueurs, dans le même volet : créatures, indicateurs,
esprits. Un nom, une description libre, et rien d'autre — ce ne sont pas des
fiches de personnage, et leur donner des caractéristiques serait une autre
fonctionnalité. Le MJ en ajoute, en corrige et en retire ; toucher une carte
rouvre le formulaire rempli, pour qu'une coquille ne force pas à tout retaper.

Ils vivent **sur le serveur**, contrairement au plateau et aux notes, et sont
attachés à la **suite** de la session (ci-dessous) : ce qu'on prépare pour une
histoire n'est pas ce qu'on prépare pour une autre. Le revers est qu'ils ne se
lisent pas hors ligne, et le volet le dit plutôt que d'afficher une liste vide.

#### Poursuivre une session

Un scénario tient rarement en une soirée. En proposant une session, le MJ
choisit « Suite de » parmi les séances passées de la table — la plus récente
de chaque suite, et d'emblée la toute dernière jouée, puisque c'est presque
toujours elle qu'on poursuit. « Non, une nouvelle histoire » repart de zéro. Le
champ n'apparaît pas tant que la table n'a rien joué.

Les séances d'une même suite partagent **tout** ce que le MJ prépare : PNJ et
leurs pions, indices et à qui ils ont été ouverts, scénario, plateau et notes.
Modifier l'un depuis n'importe laquelle le modifie pour toutes. Une suite joue
donc le scénario de la séance qu'elle poursuit, et le formulaire le dit au
lieu de proposer d'en choisir un autre ; changer le scénario d'une séance déjà
suivie le change pour toutes, ce que le formulaire annonce aussi.

Le serveur donne à chaque séance un `seriesId`, l'id de la première de sa
suite (le sien si elle ne poursuit rien). L'appareil range plateau et notes
sous cet id dans `session_boards`, et non sous l'id de la soirée : c'est ce
qui fait qu'une suite rouvre le plateau là où on l'avait laissé. Comme une
séance qui ne poursuit rien porte son propre id, les plateaux enregistrés
avant cette fonctionnalité sont retrouvés sans migration locale.

Restent propres à chaque soirée : les réponses des joueurs, le pion de leur
investigateur, le lien de projection.

Les routes sont réservées au MJ, lectures comprises : ce qu'il a écrit est
exactement ce que ses joueurs ne doivent pas savoir. `GET /sessions/:id` ne les
renvoie pas, il faut les demander — il n'y a donc pas de vue joueur à concevoir
ni à oublier de protéger.

### Les rayons de la boutique

L'écran ne lit plus le catalogue entier mais **un rayon à la fois**, par
`GET /shop/catalogue` : `shopShelfProvider`
(`features/shop/providers/shop_providers.dart`) en tient les pages déjà
descendues, une instance par couple rayon et recherche. La suivante se
demande quand il reste moins de 400 points à faire défiler, et un bouton
« Voir plus » prend le relais quand la première page tient dans l'écran,
sur une tablette. Rafraîchir, obtenir ou utiliser un coupon repartent de la
première page : un article ajouté décalerait sinon tout ce qui suit.

- **À la une** est le rayon d'ouverture. Ce qui y figure est choisi au
  backoffice, case « À la une » d'un asset, d'un bundle ou d'un scénario.
  Il n'a pas de champ de recherche : il se parcourt, il ne se fouille pas.
- **Pions, Scénarios, Cartes, Bundles** sont une nature d'article. Le champ
  de recherche y filtre le titre après 300 ms sans frappe, sans tenir compte
  des accents — le serveur s'en charge. La recherche survit au passage par
  la une, qui l'ignore.
- C'est le serveur qui distingue une carte d'un pion, par la nature de
  l'asset hébergé. L'écran ne recoupe plus avec `hostedMapsProvider`, sauf
  sur la une, qui garde ses sections.

`/shop/items` n'a pas disparu : `ownedAssetKeysProvider` y lit les pions
qu'un compte peut poser, et il lui faut tout, sans pagination.

Le catalogue tient des natures d'articles qui ne se jugent pas de la même
façon, et `_Shelf` comme `_Catalogue` (`features/shop/shop_screen.dart`) les
montrent chacune à sa manière plutôt que de leur imposer un compromis.

**Pions** : une grille de vignettes, trois par ligne au minimum. Un pion se
reconnaît à son dessin, et son nom suffit — la description attend sa page.
Les cartes suivent la même grille. Aucune vignette ne dit « Asset » ni
« Carte » : le rayon l'a déjà dit. C'est la page de l'article qui porte
« Asset » et sa nature — Carte, Personnage, Effet ou Environnement —, lue par
`shopAssetKindLabel` dans les catalogues hébergés, ou dans celui de l'app pour
le Grand Ancien.

**Scénarios** : une liste pleine largeur, où chaque rangée porte le titre, le
prix et trois lignes de ce dont le scénario parle. On n'achète pas un scénario
sur un dessin : une vignette de cent points n'en dit rien, et le lecteur
choisit entre un huis clos ferroviaire et une enquête documentaire. C'est
pour cela que `description` voyage désormais dans `GET /shop/items` et plus
seulement dans le détail.

Le rayon porte **le mot de l'écran où on les retrouve**, et le sous-titre de
la boutique avec lui. Il a dit « Aventures » un temps : acheter une aventure
pour la relire sous « Scénarios » fait douter qu'il s'agisse de la même
chose. « Aventure » explique ce qu'est un scénario, il ne le remplace pas —
voir le lexique.

**Obtenir un scénario ne suffit pas à le lire.** Son texte vit sur le serveur
jusqu'à ce qu'on le télécharge, si bien que l'achat laisse place à
« Télécharger », puis à « Ouvrir » une fois le scénario sur l'appareil — les
trois gestes sur la même page, plutôt que d'envoyer le lecteur les finir dans
`/scenarios`. L'état lu est `downloadedScenarioProvider`, le même que celui de
l'écran des scénarios : ce sont deux vues d'un seul fait, pas deux
comptabilités.

Ce bouton **n'est pas verrouillé hors ligne**, contrairement à « Obtenir ».
Celui de `/scenarios` ne l'est pas non plus, et la même action refusée d'un
côté puis offerte de l'autre ferait passer l'un des deux écrans pour cassé.
Sans réseau, l'appel échoue et le dit.

Un pion hébergé se montre en boutique par son image, retrouvée par son
`assetKey` dans `hostedAssetsProvider`. Une clé d'image qu'aucun fichier
n'illustre se rend en glyphe plutôt qu'en colis : `scroll` donne un parchemin
aux scénarios (`shop_artwork.dart`).
C'est le repli, pas une illustration — le jour où les scénarios auront des
couvertures, elles se déclarent là.

#### Les coupons

Le ticket à droite du titre « Boutique » ouvre `showCouponDialog`
(`features/shop/widgets/coupon_dialog.dart`). Le joueur y tape un code créé au
backoffice ; `redeemCoupon` l'échange contre l'article qu'il donne, avec les
mêmes invalidations qu'un achat, puis la modale se ferme. Un toast le dit et
**l'article s'ouvre aussitôt** : c'est là qu'on télécharge un scénario, ou
qu'on découvre ce qu'un bundle contenait.

- **Un refus reste dans la modale**, avec le message du serveur tel quel
  (« Ce coupon a expiré. », code inconnu, coupon épuisé ou désactivé) : le
  joueur peut corriger sa saisie sans tout rouvrir.
- **Un article déjà possédé n'est pas une erreur** : le serveur répond
  `alreadyOwned`, rien n'est dépensé, et l'app ouvre l'article avec « Tu
  possèdes déjà… ».
- **Hors ligne, le ticket est grisé**, comme « Obtenir » : échanger un code
  est une écriture.

Le champ passe en majuscules et sans correction automatique, ce que
`QBInput` sait faire depuis (`textCapitalization`, `autocorrect`). Le
serveur compare de toute façon en majuscules, espaces retirés.

### Signaler un contenu

Une app dont les utilisateurs écrivent le contenu doit, pour Apple, offrir de
quoi signaler ce qui choque. Questbook en écrit à quatre endroits : un pseudo,
le titre d'une table, le titre et la description d'une séance, la fiche d'un
investigateur. Ce sont les quatre choses qui se signalent, chacune depuis
l'endroit où on la lit — un menu à trois points, jamais un bouton :

| Ce qu'on signale | D'où |
| --- | --- |
| Un joueur | Sa ligne dans la liste des membres d'une table |
| Une table | L'angle de son titre, sur son écran de détail |
| Une séance | L'angle du titre de sa carte |
| Un investigateur | L'entête de sa fiche, ouverte depuis la liste des présents |

**Le menu n'apparaît jamais sur ce qu'on a écrit soi-même** : le MJ ne voit
rien sur sa table ni sur ses séances, personne ne voit rien sur sa propre
ligne. Le serveur le refuserait de toute façon, et offrir un geste voué au
refus est pire que ne pas l'offrir. Tant que l'app ignore qui la lit — le
compte n'est pas encore restauré — elle s'abstient plutôt que de supposer.

La fenêtre demande **ce qu'on reproche**, en prose : sans ces mots, le
support reçoit un identifiant et rien à en faire. Le bouton est rouge, comme
tout ce qui ne se défait pas.

**L'app n'envoie que la cible et le motif.** Ni l'auteur du contenu ni la
copie de ce qu'il disait ne partent d'ici : le serveur relit la cible
lui-même et en prend l'instantané, faute de quoi un signalement se forgerait
depuis un client modifié. Voir le README du backend.

`QBMenu` (`design_system/components/qb_menu.dart`) est né de là : les trois
points servent maintenant à trois endroits, et la mise en forme du menu était
recopiée à chaque fois.

### Bloquer un joueur

Signaler réveille le support ; bloquer vide la chaise d'en face. C'est le
second qui change quelque chose pour celui qui vient de subir, et les deux
tiennent dans le même menu — la ligne d'un joueur, et elle seule. Une table
ou une séance ne se bloquent pas : on bloque quelqu'un.

Le geste **défait le présent**, et la fenêtre l'annonce avant de le faire :
les invitations en attente disparaissent, et les tables communes se règlent
selon le rôle qu'on y tient — on quitte celles où l'on n'est que joueur, on
en retire l'autre quand on les mène. L'apprendre après coup, en voyant une
table manquer à l'accueil, se lirait comme une panne.

**Il est définitif**, et la fenêtre le dit aussi. Ni l'app ni l'API n'offrent
de quoi revenir dessus : le serveur n'a qu'une route `POST /blocks`, et lister
ou défaire un blocage répond 404. Ce que le geste promet, c'est de ne plus
croiser quelqu'un, et une promesse qu'on retire d'un bouton n'en est pas une.
Se retrouver ensemble demande une nouvelle invitation depuis un compte qui
n'a jamais bloqué.

Combien de tables, l'app l'ignore : elle n'en connaît qu'une, celle d'où part
le geste. C'est le serveur qui compte ce qu'il a défait, et le toast le
répète. Puis, **si le blocage m'a fait sortir de la table affichée**, l'écran
la quitte : rester dessus laisserait lire une table à laquelle je
n'appartiens plus.

### Conditions d'utilisation

Les stores refusent une app sociale sans conditions acceptées, et les
accepter n'a de sens que pour un compte : c'est au compte que le serveur
attache la date, dans `termsAcceptedAt`. Elle voyage avec le profil, dans la
réponse de `/auth/me` comme dans celle du rafraîchissement, et `TokenStore`
la garde avec le reste — un lancement hors ligne ne redemande donc rien.

`AuthGate` (`lib/app/auth_gate.dart`) barre l'app tant qu'elle est nulle.
C'est **à chaque lancement, pas seulement à la création du compte** : les
comptes qui existaient avant la publication des conditions les croisent à
leur prochain démarrage, personne n'ayant signé pour eux. Le seul autre
chemin depuis cet écran est de se déconnecter ; sans lui, refuser
reviendrait à devoir désinstaller.

**Quand un texte change, l'écran revient.** Le serveur retient les versions
que chaque compte a acceptées, et remet `termsAcceptedAt` à nul dès qu'il en
publie une nouvelle (voir « Publier une nouvelle version d'un texte » dans le
README de `questbook-back`). Rien à faire côté app : `restoreSession` relit
le profil à chaque lancement, et `AuthGate` fait le reste. Le champ
`legalChanges` du profil dit en plus lesquels ont changé, si bien que
l'écran s'ouvre sur **Ce qui a changé** au lieu de tout présenter comme
neuf, et que le lien du texte concerné annonce une nouvelle version. Les
versions de l'app antérieures à ce champ redemandent aussi, avec leur écran
d'accueil habituel.

Le texte qui fait foi n'est **pas embarqué** : `lib/config/legal_links.dart`
ouvre les pages servies par Caddy, `/conditions-utilisation` et
`/confidentialite`. Deux copies d'une clause divergent, et c'est toujours
celle qu'on lit qui a tort — corriger un texte juridique ne doit pas demander
une livraison sur les stores. La carte **Ce que tu as accepté** du profil y
renvoie, pour les relire après coup.

Leur adresse est **figée sur le domaine public** et ne suit pas
`QUESTBOOK_API_URL`, contrairement au reste de l'app. Elle l'a suivi, et les
liens étaient morts en `dev` : les pages sont servies par Caddy, qui ne
tourne pas sur un poste de développement — l'API Node répondait `Route not
found`. Les faire dépendre de l'étape n'aurait de toute façon pas de sens,
ces deux textes engageant NextUs de la même manière pour tout le monde. Un
test le tient, aux côtés de celui qui vérifie le `https` des builds
distribués.

`url_launcher` a besoin d'un `<queries>` déclarant le schéma `https` dans
`AndroidManifest.xml` : sans lui, Android 11 et au-delà répondent qu'aucune
application ne sait ouvrir le lien, et le lien paraît mort.

`AuthGate` sort de `main.dart` pour être testable. Il lit aussi
`remoteEnabledProvider` plutôt que `AppConfig.isRemoteEnabled` en direct : le
drapeau est figé à la compilation et les binaires de test n'ont pas de client
OAuth, si bien que le portier rendait son enfant sans rien regarder et que
rien de ce qu'il fait n'était atteignable.

### Notifications push (Firebase Cloud Messaging)

`lib/data/push/push_messaging.dart` enregistre le jeton FCM de l'appareil à la
connexion (`PUT /devices`) et le retire à la déconnexion, pour qu'un téléphone
partagé cesse de recevoir les notifications du compte précédent. Un message
reçu app ouverte rafraîchit la pastille ; un message ouvert depuis la barre
système ouvre la table concernée.

Le push n'est qu'un canal de livraison : **l'historique consultable vient de
l'API**, où chaque ligne est écrite dans la transaction de la modification qui
la justifie. Un appareil sans Play Services, ou un build sans Firebase, voit
donc tout — simplement plus tard. C'est pourquoi `Firebase.initializeApp` est
enveloppé dans un `try` au démarrage.

`android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist` et
`lib/firebase_options.dart` sont **versionnés volontairement** : ils ne
contiennent pas de secret (ils sont de toute façon embarqués dans l'APK/IPA)
et la CI en a besoin pour construire le release. Pour les régénérer :

```bash
dart pub global activate flutterfire_cli
flutterfire configure --project=questbook-48540 --platforms=android,ios \
  --android-package-name=com.questbook.questbook \
  --ios-bundle-id=com.questbook.questbook
```

Côté serveur, l'envoi demande une clé de compte de service Firebase
(`FIREBASE_PROJECT_ID`, `FIREBASE_CLIENT_EMAIL`, `FIREBASE_PRIVATE_KEY`) — voir
le README du backend.

## Tests

```bash
flutter test
```

`.github/workflows/ci.yml` rejoue `flutter analyze` puis `flutter test` sur
chaque pull request et sur les pushes de `dev`. Les deux sont bloquants : le
projet est à zéro avertissement et il s'agit de le garder ainsi. Le job installe
`libsqlite3-dev`, dont les tests de migration Drift ont besoin pour ouvrir une
vraie base sur le runner.

Ce garde-fou est ce qui sépare une PR rouge de la distribution aux testeurs,
puisque celle-ci part dès qu'une PR tombe dans `main`.

Tests actuellement présents (`test/`) :
- `domain/rules/formula_evaluator_test.dart` — l'évaluateur de formules/dés/conditions lui-même.
- `domain/rules/config_rules_engine_test.dart` — mécaniques de jet (caractéristiques, dérivées, jets de compétence) sur une config de test.
- `domain/models/creation_mode_config_test.dart` — smoke-test du mode "Classique" tel que réellement résolu à l'exécution (`universe_call_of_cthulhu.json`'s `general_configuration` fusionné avec `call_of_cthulhu_classique.json`, via `buildCreationModeConfig`).
- `domain/models/call_of_cthulhu_simplifie_test.dart` — même chose pour "Simplifié" (`call_of_cthulhu_simplifie.json`), notamment ses caractéristiques à choix numérique et le fait qu'il hérite du même catalogue de compétences/occupations que "Classique".
- `domain/models/universe_config_test.dart` — smoke-test du fichier `assets/universes/universe_call_of_cthulhu.json` : métadonnées, index `creation_modes`, contenu du `general_configuration`.
- `services/dice_service_test.dart` — primitives de lancer de dés.
- `data/local/local_character_repository_test.dart` — la comptabilité de synchronisation du dépôt local : chaque écriture marque le personnage à pousser, une suppression laisse une pierre tombale invisible dans la liste.
- `data/local/migration_test.dart` — les migrations sur un vrai fichier SQLite ramené aux schémas v1, v2 puis v3, pour vérifier qu'aucun personnage existant n'est perdu, que `updatedAt` est bien rempli, que la maquette locale des tables est bien supprimée en v3 et que le cache s'ouvre en v4.
- `data/local/remote_cache_dao_test.dart` — le cache rend ce qu'on lui a confié, remplace une entrée au lieu d'en empiler, et refuse de montrer celle d'un autre compte.
- `features/tables/offline_tables_test.dart` — le repli hors ligne bout en bout : la copie est rejouée quand le serveur est injoignable et datée, un refus du serveur passe au travers sans être masqué, et l'écriture est refusée tant que le réseau n'est pas revenu.
- `data/sync/sync_service_test.dart` — les règles de synchronisation (push, pull, conflits, changement de compte) contre une fausse API et une vraie base en mémoire.
- `data/remote/api_client_test.dart` — le rafraîchissement du jeton contre un vrai serveur HTTP local : un 401 déclenche un refresh puis un seul rejeu, plusieurs requêtes simultanées ne brûlent qu'un seul refresh token, et un refresh refusé termine la session au lieu de boucler. Vérifie aussi qu'une requête sans corps ne déclare pas de type de média : Dio estampille tout `application/json`, ce qu'un serveur strict lit comme la promesse d'un corps qui ne vient jamais.

## Workflow git (branches)

Le dépôt suit un git-flow simplifié à deux branches :

- **`dev`** — branche de travail. Toutes les modifications (features, fixes,
  docs…) sont commitées ici (directement ou via des branches
  `feature/xxx` ouvertes depuis `dev`, selon la taille du changement).
  Pousser sur `dev` déclenche l'analyse et les tests, mais **aucun build ni
  aucune distribution**.
- **`main`** — branche de release, protégée. Elle ne doit être mise à jour
  que via une **Pull Request `dev` → `main`**, jamais par un push direct.
  C'est le *merge* de cette PR qui déclenche automatiquement la CI (build +
  distribution Firebase App Distribution — voir section suivante).

En pratique :

```bash
git checkout dev
# ... commits de travail ...
git push origin dev
# Puis, une fois prêt à livrer une version aux testeurs :
# ouvrir une Pull Request "dev → main" sur GitHub et la merger.
```

> ℹ️ Pour que `main` reste vraiment protégée, active sur GitHub
> `Settings → Branches → Branch protection rules` une règle sur `main`
> exigeant une Pull Request avant tout merge (« Require a pull request
> before merging »). Sans ça, rien n'empêche techniquement un push direct
> sur `main`, qui ne déclencherait d'ailleurs pas la CI non plus (le
> workflow n'écoute que l'événement « Pull Request fermée en tant que
> merged », pas les push) — mais court-circuiterait la revue de code.

## Distribution (signature, Firebase, CI/CD)

### Vue d'ensemble

Le projet est connecté à un projet Firebase (**`questbook-48540`**) pour deux
usages distincts : distribuer des builds de test aux beta-testeurs via **Firebase
App Distribution**, et envoyer les notifications push via **Cloud Messaging**
(`firebase_core` et `firebase_messaging` côté app). Aucun autre SDK Firebase
n'est intégré : ni Auth, ni Analytics, ni Firestore. Le flux de distribution,
une fois poussé sur `main` :

```
Pull Request "dev → main" mergée sur GitHub
   └─▶ GitHub Actions (.github/workflows/firebase-distribution.yml)
          ├─ ubuntu : flutter build apk --release   (keystore "upload")
          ├─ macos  : flutter build ipa --release    (certificat Ad Hoc)
          └─ ubuntu : firebase appdistribution:distribute des deux binaires
                 └─▶ groupe de testeurs "testeurs"
                        └─▶ email + lien de téléchargement pour chaque testeur
```

Android et iOS partent **ensemble**. Si l'IPA ne se signe pas, l'APK n'est pas
envoyé non plus, et le tag de version n'est pas posé : un retry peut
repartir sur le même numéro.

Quatre briques composent ce dispositif, détaillées ci-dessous : la **signature
Android**, la **signature iOS**, le **projet Firebase**, et le **workflow CI**.

### Icône de l'application

Les mipmaps Android et l'`AppIcon.appiconset` iOS sont **générés puis
versionnés** :

```bash
dart run flutter_launcher_icons
```

La commande se lance à la main, quand la marque change ; la CI n'a rien à
refaire. Sa configuration vit dans `pubspec.yaml`, et elle lit deux fichiers
plutôt qu'un, parce qu'Android compose sa propre icône : `app-icon.png` est le
badge arrondi et opaque que servent les lanceurs anciens tel quel, tandis que
`logo-mark.png` — le sigle découpé, sur fond `#001712` — est la couche qu'un
lanceur moderne masque et fait bouger en parallaxe.

Ce sigle est inséré de 20 % : Android ne garantit que les **66 % centraux**
d'une couche adaptative, et sans cet inset les ailes et les tentacules du bas
se font couper par tout masque rond ou en squircle.

### Numéro de version

**Monter `version` dans `pubspec.yaml` fait partie de la PR, pas de l'après.**
Deux distributions sous le même numéro sont indiscernables pour un testeur, qui
ne peut plus savoir laquelle il a installée, et le `versionCode` Android figé
interdit toute publication ultérieure sur le Play Store.

Le workflow refuse donc de **reconstruire** une version déjà livrée : le job
de version réussit en sautant le build, pour qu'un merge docs/CI vers `main`
ne casse pas la release en cours. Pour envoyer un nouveau binaire aux
testeurs, monter `version` dans `pubspec.yaml`.

Le tag est posé **après** la distribution, pour qu'un build en échec ne brûle pas
son numéro.

> C'est arrivé le 11 septembre : la feature « Tables de jeu » est partie en
> `1.2.0+4`, le numéro exact de la release du 5 septembre, sans que rien ne le
> signale. D'où ce garde-fou.

### Signature de release Android

Par défaut, un projet Flutter fraîchement créé signe ses builds `release`
avec la clé de debug (`android/app/build.gradle.kts` originel) — ce qui
fonctionne mais n'est pas une vraie release signée. Ce repo utilise une
vraie clé de signature dédiée (« clé upload »), stockée **hors du dépôt
git** :

- La clé elle-même (`upload-keystore.jks`, RSA 2048, alias `upload`) et ses
  mots de passe ne sont **jamais commités** — ils vivent uniquement dans un
  dossier local `.secrets/` (gitignoré) et dans les secrets GitHub Actions
  (voir plus bas).
- `android/app/build.gradle.kts` lit un fichier `android/key.properties`
  (également gitignoré) au moment du build :

  ```properties
  storePassword=...
  keyPassword=...
  keyAlias=upload
  storeFile=/chemin/vers/upload-keystore.jks
  ```

  Si `android/key.properties` n'existe pas (ex. sur un checkout tout frais
  sans accès au keystore), le build `release` **retombe automatiquement sur
  la signature debug** — `flutter run --release` continue donc de fonctionner
  sans configuration supplémentaire, seule la distribution vers de vrais
  testeurs nécessite la vraie clé.
- Pourquoi un seul mot de passe (`storePassword` == `keyPassword`) ? Les
  keystores `PKCS12` (format par défaut des JDK récents) ne supportent pas
  des mots de passe distincts pour le keystore et l'alias — `keytool` ignore
  silencieusement `-keypass` si différent de `-storepass`.

> ⚠️ **Ne perds pas ce keystore.** Pour l'instant l'app n'est distribuée que
> via Firebase App Distribution donc ce n'est pas critique, mais le jour où
> l'app est publiée sur le Play Store *sans* Play App Signing, perdre cette
> clé signifie ne plus jamais pouvoir publier de mise à jour sous le même
> `applicationId`. Sauvegarde `.secrets/upload-keystore.jks` dans un
> gestionnaire de mots de passe/coffre-fort d'équipe.

### Signature de release iOS

Firebase App Distribution n'accepte pas un IPA « App Store » : il faut un
export **Ad Hoc**, signé avec un certificat Apple Distribution et un profil
de provisioning qui liste les UDID des appareils testeurs.

Rien de tout ça n'est dans git. La CI importe le `.p12` depuis un secret,
régénère le profil Ad Hoc à chaque build avec `fastlane` (voir
[UDID des testeurs iOS](#udid-des-testeurs-ios)), en extrait toute seule le
Team ID et le nom du profil, et lance :

```bash
flutter build ipa --release --export-options-plist=ExportOptions.plist
```

#### Créer le certificat et le profil (une fois)

1. Dans [developer.apple.com](https://developer.apple.com/account) →
   Identifiers : un App ID **explicit** `com.questbook.questbook`.
2. Certificates : **Apple Distribution**. Apple demande un CSR :
   - **Sur Mac** : Keychain Access → Certificate Assistant → Request a
     Certificate From a Certificate Authority, puis uploader le `.certSigningRequest`.
   - **Sans Mac** (OpenSSL) :

     ```bash
     openssl genrsa -out ios-distribution.key 2048
     openssl req -new -key ios-distribution.key -out ios-distribution.csr \
       -subj "/CN=Questbook Distribution/O=Questbook/C=FR"
     ```

     Uploader le `.csr`, télécharger le `.cer`, puis :

     ```bash
     openssl x509 -in ios_distribution.cer -inform DER -out ios_distribution.pem
     openssl pkcs12 -export -inkey ios-distribution.key -in ios_distribution.pem \
       -out ios-distribution.p12
     ```

     Garder la clé `.key` et le `.p12` dans le coffre-fort d'équipe, jamais
     dans git. Sans la clé privée, le `.cer` Apple ne sert à rien.
3. Devices : rien à enregistrer à la main, la CI s'en charge — voir
   [UDID des testeurs iOS](#udid-des-testeurs-ios).
4. Profiles : rien à créer non plus. `fastlane` génère le profil **Ad Hoc**
   au premier build, puis le régénère à chaque fois avec le certificat
   Distribution et tous les appareils connus du compte.

#### Secrets GitHub

Sur une machine qui a les fichiers (PowerShell) :

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("ios-distribution.p12")) | Set-Clipboard
```

Sur macOS : `base64 -i ios-distribution.p12 | pbcopy`.

Coller dans `Settings → Secrets and variables → Actions` :

| Secret                              | Contenu                                      |
| ----------------------------------- | -------------------------------------------- |
| `IOS_BUILD_CERTIFICATE_BASE64`      | Le `.p12` en une seule ligne base64          |
| `IOS_P12_PASSWORD`                  | Mot de passe choisi à l'export du `.p12`     |

S'y ajoute la clé App Store Connect (`APP_STORE_CONNECT_ISSUER_ID`,
`APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_API_KEY`), partagée avec la
publication sur les stores. Elle doit avoir le rôle **App Manager** : le job
s'en sert pour enregistrer des appareils et régénérer le profil, ce qui
demande plus de droits qu'un simple envoi vers TestFlight.

Le Team ID n'est pas un secret : le job le lit dans le profil.

> ⚠️ **Ne perds pas la clé privée du certificat Distribution.** Un nouveau
> certificat se crée, mais il faudra régénérer le profil et mettre à jour
> les secrets. Sauvegarde `ios-distribution.key` / `.p12` dans le même
> coffre-fort que le keystore Android.

#### UDID des testeurs iOS

Un IPA Ad Hoc n'installe que sur les appareils listés dans son profil de
provisioning. Firebase collecte bien l'UDID quand un testeur enregistre son
appareil, mais il s'arrête là : c'est au projet de déclarer l'appareil chez
Apple et de rediffuser un build signé avec un profil à jour.

Le job `ios` de `firebase-distribution.yml` fait cet aller-retour tout seul,
via la lane `refresh_adhoc_profile` (`ios/fastlane/Fastfile`) :

1. `firebase_app_distribution_get_udids` récupère les UDID connus de Firebase.
2. `register_devices` les déclare sur le portail Apple.
3. `get_provisioning_profile(adhoc: true, force: true)` régénère le profil ;
   `force` est ce qui y réinjecte tous les appareils du compte.

Côté testeur, il reste donc **un seul geste** : ouvrir le lien Firebase et
enregistrer son appareil. Son UDID sera pris en compte au build suivant.
Aucun profil n'a plus besoin d'être stocké en secret.

Deux limites à garder en tête :

- Un appareil enregistré ne rattrape pas les builds déjà publiés. Il faut
  attendre la prochaine distribution.
- Apple plafonne le nombre d'appareils enregistrables par an (100 par type).
  Le compteur ne se remet à zéro qu'au renouvellement de l'adhésion.

Android n'a pas cet aller-retour : n'importe quel testeur du groupe
télécharge l'APK. iOS, si — mais il est désormais automatique.

#### Mode développeur sur l'appareil du testeur

Une fois l'app installée, iOS 16 et plus refuse de l'ouvrir tant que le
**mode développeur** n'est pas activé : « Developer Mode Required ». C'est une
contrainte d'Apple sur toute distribution **Ad Hoc**, même signée avec un
certificat Apple Distribution, et
[documentée par Firebase](https://firebase.google.com/docs/app-distribution/troubleshooting).
Aucun réglage de certificat ou de profil ne l'enlève.

C'est une condition qui **s'ajoute** à l'enregistrement de l'UDID, elle ne le
remplace pas : sans UDID l'app ne s'installe pas, sans mode développeur elle
ne s'ouvre pas.

Sur l'appareil, une seule fois :

1. **Réglages → Confidentialité et sécurité**, section **Sécurité**.
2. **Mode développeur** → activer l'interrupteur.
3. Redémarrer quand l'iPhone/iPad le demande.
4. Après le redémarrage, déverrouiller et confirmer **Activer**.

> Le piège : avant que l'app ne soit installée, l'entrée **Mode développeur**
> **n'existe pas** dans les Réglages — on n'y voit que « Mode isolement ». Elle
> n'apparaît qu'une fois présente sur l'appareil une app qui l'exige. Inutile
> donc de demander à un testeur de l'activer en amont : il ne trouvera rien.

Seuls TestFlight, l'App Store et la distribution Enterprise échappent à cette
contrainte. Si un jour la manipulation devient un frein pour les testeurs, la
sortie est de basculer les tests iOS sur TestFlight — que
[`store-publish.yml`](.github/workflows/store-publish.yml) sait déjà
alimenter — ce qui supprimerait au passage toute la mécanique des UDID.

### Firebase App Distribution

- **Projet Firebase** : `questbook-48540` (console :
  [console.firebase.google.com/project/questbook-48540](https://console.firebase.google.com/project/questbook-48540)).
- **App Android enregistrée** : package `com.questbook.questbook`, App ID
  Firebase `1:56734402863:android:8f12f08f8eff13a8e2b9da` (visible dans
  Project settings → General, ou via `firebase apps:list`).
- **App iOS enregistrée** : bundle `com.questbook.questbook`, App ID
  Firebase `1:56734402863:ios:b0ba4650fb4476f3e2b9da`.
- **Groupe de testeurs** : alias `testeurs` (affiché « Testeurs Questbook »
  dans la console). Le même groupe reçoit l'APK et l'IPA. Ajouter un testeur :
  ```bash
  firebase appdistribution:testers:add nouveau.testeur@example.com --group-alias testeurs --project questbook-48540
  ```
- Chaque testeur reçoit un email d'invitation avec un lien de téléchargement
  direct (aucun compte Google Play / TestFlight requis). Sur iOS, l'appareil
  doit figurer dans le profil Ad Hoc — voir
  [Signature de release iOS](#signature-de-release-ios).

### CI GitHub Actions

Le workflow [`.github/workflows/firebase-distribution.yml`](.github/workflows/firebase-distribution.yml)
se déclenche :
- automatiquement quand une **Pull Request vers `main` est mergée**
  (événement `pull_request` de type `closed`, filtré par
  `github.event.pull_request.merged == true` pour ignorer les PR fermées
  sans être mergées) — voir [Workflow git](#workflow-git-branches) ;
- ou manuellement depuis l'onglet **Actions** du repo GitHub (bouton
  « Run workflow »), avec des notes de version personnalisées en option.

Volontairement, un simple `push` sur `main` (ou sur toute autre branche) ne
déclenche **rien** : ça évite de redéployer un build de test à chaque petit
commit (doc, refactor…) qui n'apporte aucune évolution fonctionnelle.

Il enchaîne quatre jobs : vérification du numéro de version → build Android
(ubuntu) et build iOS (macos) **en parallèle** → distribution des deux
binaires vers le groupe `testeurs` puis pose du tag. L'APK n'est envoyé
qu'une fois l'IPA signé, pour qu'un échec iOS ne brûle pas le numéro.

**Le corps de la PR mergée devient la note de version**, précédé de son
titre. C'est le seul texte qu'un testeur lise, et c'est sur lui qu'il décide
quoi aller essayer : une ligne suffisait quand une PR vers `main` portait une
carte, plus du tout quand elle en porte vingt. Le corps est déjà l'endroit où
l'on écrit ce qui change ; le redire ailleurs condamnerait les deux copies à
diverger. Un corps vide retombe sur le titre seul, et une exécution manuelle
depuis l'onglet Actions garde la main avec son champ `release_notes`.

Firebase affiche du texte brut : les `###` et les `**` du markdown se lisent
tels quels. Ce sont des repères, pas du bruit, et les convertir demanderait un
rendu maison pour rien. La note est en revanche tronquée à 16 000 caractères
avant l'envoi — Firebase la plafonne, et un corps démesuré ferait échouer la
distribution après quarante minutes de build, pour un texte.

Il a besoin de **10 secrets** définis dans
`Settings → Secrets and variables → Actions` du repo GitHub :

| Secret                               | Contenu                                                              |
| ------------------------------------ | --------------------------------------------------------------------- |
| `ANDROID_KEYSTORE_BASE64`            | Le fichier `upload-keystore.jks` encodé en base64 (une seule ligne)   |
| `ANDROID_KEYSTORE_PASSWORD`          | Mot de passe du keystore (`storePassword`)                            |
| `ANDROID_KEY_PASSWORD`               | Idem (même valeur, voir note PKCS12 ci-dessus)                        |
| `ANDROID_KEY_ALIAS`                  | `upload`                                                               |
| `IOS_BUILD_CERTIFICATE_BASE64`       | Certificat Apple Distribution (`.p12`) en base64                      |
| `IOS_P12_PASSWORD`                   | Mot de passe du `.p12`                                                |
| `APP_STORE_CONNECT_ISSUER_ID`        | Issuer ID de la clé App Store Connect (rôle App Manager)              |
| `APP_STORE_CONNECT_KEY_ID`           | Identifiant de cette clé                                              |
| `APP_STORE_CONNECT_API_KEY`          | Contenu du `.p8` de cette clé                                         |
| `FIREBASE_TOKEN`                     | Token CI généré via `firebase login:ci` (voir note de dépréciation ci-dessous) |

Le profil Ad Hoc n'est plus un secret : il est régénéré à chaque build à
partir de la clé App Store Connect, en même temps que les appareils des
nouveaux testeurs sont enregistrés chez Apple.

Les App ID Firebase et le Project ID ne sont *pas* secrets — ils sont en dur
dans le workflow (`env:` en tête de fichier).

**L'`https` du VPS ne tient qu'à la ligne `QUESTBOOK_API_URL` de ce même
`env:`, et un test l'épingle** (`test/config/distributed_builds_speak_https_test.dart`).
Rien d'autre ne l'impose : le défaut du code est `http://10.0.2.2:3000`,
l'adresse de l'émulateur, et le système ne rattraperait pas l'erreur — les
sockets de `dart:io` ne consultent ni `usesCleartextTraffic` sous Android, ni
ATS sous iOS, ce qui est justement ce qui permet au mode dev d'atteindre
l'hôte en clair sans rien déclarer. Une ligne effacée par mégarde partirait
donc aux testeurs en échouant à chaque appel, sans que rien ne le signale. Le
test lit les deux workflows et vérifie au passage que le plateau en direct
suit le schéma : `https` donne `wss`, une API de développement reste en clair.

> ⚠️ `firebase login:ci` / l'option `--token` de `firebase-tools` sont
> marquées comme dépréciées par Google au profit de l'authentification par
> compte de service. Elles fonctionnent encore avec `firebase-tools` 15.x
> (utilisé ici), mais si Google les retire dans une future version majeure,
> il faudra migrer l'étape « Distribute » du workflow vers un compte de
> service GCP (rôle *Firebase App Distribution Admin*) exposé via
> `GOOGLE_APPLICATION_CREDENTIALS`, en remplacement de `--token`.

### Publication sur les stores

Deux pistes, volontairement séparées :

| Piste | Déclencheur | Destinataires | Artefact |
| --- | --- | --- | --- |
| Testeurs | Merge **`dev` → `main`** | Groupe Firebase `testeurs` | APK + IPA Ad Hoc, tag `vX.Y.Z+N` |
| Stores | **GitHub Release** créée sur ce tag | Play Console (piste interne) + TestFlight | AAB + IPA App Store |

Pas de branche `release/*`. Le tag posé par la distribution testeurs *est* la
release : en faire une GitHub Release est le geste humain « ça a été validé,
envoie-le aux stores ». C'est le modèle GitHub standard (un tag, une Release,
un workflow `release: published`).

```
1. Merger dev → main          → testeurs, tag v1.6.0+8
2. Valider sur un appareil
3. gh release create v1.6.0+8 → Play internal (brouillon) + TestFlight
4. Dans les consoles, promouvoir vers prod / soumettre la review
```

Étape 3, une fois le tag posé :

```bash
gh release create v1.6.0+8 --title "1.6.0" --notes "Invitations sans compte, boutons MJ, emails privés."
```

Un retry sans recréer la Release : onglet Actions → **Publish to Play Store
and TestFlight** → Run workflow (il refuse si le tag testeurs n'existe pas).

**Les deux binaires sont gardés en artefacts du run**, avant l'envoi et non
après. Un store qui refuse ne doit pas emporter le build avec lui : le `.aab`
et l'`.ipa` restent téléchargeables depuis la page du run, ce qui permet de
déposer à la main ce que la CI n'a pas réussi à déposer — le cas du tout
premier dépôt, justement (voir ci-dessous).

Le workflow [`.github/workflows/store-publish.yml`](.github/workflows/store-publish.yml)
ne construit **pas** le même binaire que Firebase : Play exige un `.aab`,
TestFlight un IPA signé **App Store** (le profil Ad Hoc des testeurs est
refusé). Le certificat Apple Distribution, lui, est le même.

**Aucun profil de provisioning ne dort en secret**, ni ici ni dans la
distribution testeurs : les deux workflows le régénèrent par fastlane à chaque
build. Un profil fige les capabilities du jour de sa création, si bien qu'un
profil stocké devient faux dès qu'on en active une nouvelle chez Apple — et on
ne l'apprend qu'à la signature, au moment de publier. C'est ce qui est arrivé
à la `1.31.0+47` avec Sign in with Apple, la distribution testeurs passant
sans broncher pendant que la publication échouait.

**Une relance peut viser un seul store** : `gh workflow run store-publish.yml
--ref main -f cible=android` (ou `ios`). Relancer les deux renverrait à
TestFlight un build qu'il a déjà reçu, et il le refuse sur le numéro de build.

**Le dépôt Play n'est jamais envoyé en review par la CI**
(`changesNotSentForReview: true`) : c'est un geste de la console. Google
refusait ce paramètre avant la première review de l'app, et l'exige depuis —
la `1.49.0+74` a échoué sans lui. Le commentaire du workflow dit quoi faire si
la première erreur revenait.

#### Secrets supplémentaires

En plus des 8 secrets de la distribution testeurs :

| Secret | Contenu |
| --- | --- |
| `PLAY_SERVICE_ACCOUNT_JSON` | JSON du compte de service Play Console (une seule ligne ou le fichier entier) |
| `APP_STORE_CONNECT_ISSUER_ID` | UUID issuer de la clé API App Store Connect |
| `APP_STORE_CONNECT_KEY_ID` | Identifiant de la clé (10 caractères) |
| `APP_STORE_CONNECT_API_KEY` | Contenu du fichier `.p8` (AuthKey_XXXX.p8) |

#### À faire une fois dans les consoles (Robin)

Ces gestes ne passent pas par le code. Sans eux le workflow échoue, et c'est
voulu : un upload vers un store qui n'existe pas encore n'aiderait personne.

**Google Play**

1. Créer l'application `com.questbook.questbook` dans Play Console.
2. **Déposer le premier `.aab` à la main**, récupéré dans les artefacts du run
   (voir plus haut). C'est ce dépôt qui inscrit l'app à la **signature
   d'application Play** et qui enregistre la clé upload — celle du secret
   `ANDROID_KEYSTORE_BASE64`, la même que pour les testeurs. L'API refuse de
   servir de premier dépôt sur une app qui n'a jamais rien reçu, et c'est
   pour cela que l'artefact existe. Les suivants passent par la CI.
3. **Activer l'API Google Play Android Developer** sur le projet Google Cloud
   `questbook-48540` — un projet n'expose aucune API par défaut. Sans elle,
   l'envoi répond *« has not been used in project … before or it is
   disabled »*.
4. Google Cloud → *Comptes de service* → en créer un, **sans lui donner de
   rôle IAM** : ces rôles portent sur le projet Cloud, pas sur Play, et aucun
   n'est utile ici. Télécharger sa clé JSON, la coller dans
   `PLAY_SERVICE_ACCOUNT_JSON`.
5. Play Console → *Utilisateurs et autorisations* → **inviter l'adresse du
   compte de service**, avec les droits de publication sur les circuits de
   test. C'est cette invitation, et elle seule, qui donne les droits : sans
   elle l'API répond *« The caller does not have permission »*. La page
   *Accès à l'API*, que la documentation de Google mentionne encore, a disparu
   des consoles récentes — l'invitation la remplace entièrement.
6. Remplir la fiche (politique de confidentialité, captures, questionnaire
   contenu). La CI dépose un **brouillon** sur la piste interne
   (`status: draft`) : rien n'est envoyé en review tout seul.

> **La clé upload ne vit que dans les secrets GitHub.** `.secrets/` n'est sur
> aucune machine de travail, et un secret ne se relit pas. Reconstruire un
> `.jks` n'est donc pas possible : c'est l'artefact du run, déjà signé par la
> CI, qui sert de premier dépôt. Perdre ce secret voudrait dire perdre la clé
> upload, et il faudrait alors en faire enregistrer une nouvelle par Google.

**App Store Connect**

1. Créer l'app iOS bundle `com.questbook.questbook`.
2. Portail développeur : profil de provisioning **App Store** pour ce bundle
   (le certificat Distribution déjà dans `IOS_BUILD_CERTIFICATE_BASE64`
   suffit). Encoder le `.mobileprovision` en base64 comme pour l'Ad Hoc.
3. App Store Connect → *Intégrations* → *Clés API* : clé *App Manager*,
   noter Issuer ID + Key ID, garder le `.p8`.
4. Coller le tout dans les trois secrets `APP_STORE_CONNECT_*`.

La promotion piste interne → production (Play) et TestFlight → App Store
reste manuelle dans les consoles : c'est là que vivent la review, les
captures, et le texte de version.

### Déployer manuellement (sans la CI)

Utile en local si tu as le keystore / le certificat et que tu veux tester une
distribution avant de pousser.

Android (Windows compris) :

```bash
flutter build apk --release
firebase appdistribution:distribute build/app/outputs/flutter-apk/app-release.apk \
  --app 1:56734402863:android:8f12f08f8eff13a8e2b9da \
  --project questbook-48540 \
  --groups "testeurs" \
  --release-notes "Description de ce build"
```

iOS (macOS uniquement, Xcode + le profil Ad Hoc installé) :

```bash
flutter build ipa --release --export-method=ad-hoc
firebase appdistribution:distribute build/ios/ipa/*.ipa \
  --app 1:56734402863:ios:b0ba4650fb4476f3e2b9da \
  --project questbook-48540 \
  --groups "testeurs" \
  --release-notes "Description de ce build"
```

(nécessite `firebase login` préalable — sur Windows/PowerShell, utiliser
`firebase.cmd` si l'exécution de scripts `.ps1` est bloquée par la
politique d'exécution).

### Reprendre ce setup sur une nouvelle machine

Un `git clone` frais **n'inclut ni le keystore Android, ni le certificat iOS,
ni les mots de passe** (volontairement, ils sont gitignorés). Deux cas :

- **Tu veux juste lancer/développer l'app** : rien à faire côté Android, les
  builds `debug` et même `release` fonctionnent (signature debug de repli —
  voir [Signature de release Android](#signature-de-release-android)). Sur
  iOS, Xcode demandera le Team ID du compte Apple pour signer en automatique.
- **Tu veux publier/distribuer un vrai build** :
  - Android : le fichier `upload-keystore.jks` existant (demande-le à un
    mainteneur ayant accès à `.secrets/`, ne le régénère surtout pas — un
    nouveau keystore ne correspondrait plus à ce qui a déjà été distribué)
    et un `android/key.properties` qui pointe dessus, avec les mêmes valeurs
    que les secrets GitHub `ANDROID_KEYSTORE_*`.
  - iOS : le `.p12` Distribution et le profil Ad Hoc déjà utilisés par la CI,
    pas un nouveau certificat. Les secrets `IOS_*` du dépôt font foi.

## Limitations connues

- L'application ne connaît qu'un univers, l'Appel de Cthulhu, et ne le dit nulle part : le joueur ne choisit que le mode de création ("Classique" ou "Simplifié"). Le mécanisme de config par JSON supporte toujours plusieurs univers, mais y revenir demanderait de réafficher un sélecteur — voir [Univers et mode de création](#univers-et-mode-de-création).
- Le mode "Simplifié" ne fait qu'assigner librement une valeur à chaque caractéristique (`calculation_method: "choice"`) : il n'empêche pas de choisir deux fois la même valeur, alors que la règle CdC7 d'origine impose de répartir un jeu fixe de 8 valeurs (40, 50, 50, 50, 60, 60, 70, 80) sans répétition au-delà de ce que ce jeu autorise. Ajouter cette contrainte demanderait un nouveau mécanisme de "pool partagé sans répétition", pas juste une liste de choix par caractéristique.
- Le palier de "Bonus aux dégâts" (IMP) est simplifié en indice de palier (-2 à 5+) plutôt qu'en expression de dés (`+1D4`, `+2D6`…) : le schéma stocke les stats en entier, pas en expression. Voir le champ `description` de `IMP` dans le fichier de config pour la correspondance réelle.
- Pas de support desktop/web packagé nativement (voir ci-dessus).
- Le **Livre de règle** ne couvre que les cinq chapitres de l'écran du gardien (Tests, Combat, Santé, Folie, Poursuites), rédigés en dur dans `features/rulebook/content/`. Compétences et occupations n'y sont pas, et un second univers devrait apporter son propre catalogue.
- Le **mode MJ** tourne sur téléphone comme sur tablette, mais ne quitte pas l'appareil : ni plateau ni notes ne remontent au serveur, donc changer d'appareil repart d'une carte vierge. Sur un écran étroit, le plateau reste le volet le plus à l'étroit — la carte y est petite, et les poignées de redimensionnement sont d'autant plus serrées que le pion l'est. Les fiches des joueurs, elles, viennent de l'API une par une et ne sont pas lisibles hors ligne. Deux fonds de carte seulement, écrits en dur dans `board_catalog.dart` ; le catalogue viendra du back avec les scénarios. Les pions sont des formes colorées nommées, sans illustration.
- L'écriture hors ligne ne couvre que les personnages (stats, ressources, inventaire), et encore : elle est bloquée par la consultation seule tant que le serveur ne répond pas. Les tables et les sessions ne s'écrivent qu'en ligne.
- Hors ligne, l'onglet Tables ne montre que ce qui a déjà été ouvert au moins une fois avec du réseau : le détail d'une table jamais consultée n'a pas de copie à rejouer. Les notifications ne sont pas mises en cache du tout.
- La sonde de retour réseau tourne toutes les 20 s tant qu'on est hors ligne. Le retour peut donc mettre jusqu'à 20 s à être remarqué si l'utilisateur ne touche à rien, un compromis assumé face à une dépendance à `connectivity_plus` qui, elle, ne dirait rien de la joignabilité réelle du serveur.
- Les notifications push iOS s'initialisent (Firebase a une app iOS) mais
  l'envoi APNs demande une clé Apple déposée dans la console Firebase. Sans
  elle, seul l'historique in-app fonctionne sur iPhone.
- Pas de relance en cas d'échec d'envoi d'un e-mail ou d'un push : les deux partent au mieux après le commit. La ligne de notification, elle, est écrite dans la transaction, donc l'historique in-app reste juste. Une table d'outbox avec relance reste un ajout simple si le besoin apparaît.
- Distribution actuelle limitée à Firebase App Distribution (bêta-testeurs) ; pas encore de publication Play Store ni App Store, ni de Play App Signing (la clé de signature `upload` est gérée manuellement — voir [Distribution](#distribution-signature-firebase-cicd)).
- L'authentification CI Firebase (`firebase login:ci` / `--token`) repose sur un mécanisme déprécié par Google ; à migrer vers un compte de service GCP si `firebase-tools` le retire dans une future version majeure.
