# RL LIVE — iOS / ActivityKit

Ce dossier contient le premier socle natif iOS. Il est indépendant du site GitHub Pages : aucune fonctionnalité ni aucun fichier web n'est remplacé.

## Contenu

- `App/RLLiveApp.swift` : conteneur WKWebView qui affiche le site actuel et pont JavaScript natif.
- `Shared/RLMatchAttributes.swift` : données partagées par l'app et l'extension Live Activity.
- `Widget/RLLiveActivityWidget.swift` : interface écran verrouillé + Dynamic Island.
- `Widget/RLLiveWidgetBundle.swift` : extension WidgetKit.

## Génération du projet Xcode

Le fichier `project.yml` décrit les deux cibles (application iOS + extension WidgetKit). Sur un Mac avec Xcode et XcodeGen installés, depuis `ios/RLLive/` :

```sh
xcodegen generate
open RLLive.xcodeproj
```

L'identifiant `fr.example.rllive` est un espace réservé : le remplacer par un identifiant unique avant toute signature ou activation APNs. Le fichier `Info.plist` documente les clés ActivityKit ; les réglages de génération du projet déclarent aussi les capacités Live Activities.

## Pré-requis Xcode

Le projet génère une app iOS et une extension WidgetKit. Vérifier les fichiers et les réglages des deux cibles dans Xcode :

- Cible iOS : `App/RLLiveApp.swift` et `Shared/RLMatchAttributes.swift`
- Cible Widget Extension : les deux fichiers de `Widget/` et `Shared/RLMatchAttributes.swift`
- Ajouter `Info.plist` à la cible iOS et activer la capacité **Push Notifications**.
- Définir un identifiant de bundle unique, puis le même préfixe pour l'extension Widget.

Déploiement minimum conseillé : iOS 17.2 ou ultérieur. Les Live Activities nécessitent un iPhone compatible et doivent être autorisées dans les réglages iOS.

## Pont JavaScript → Swift

Le site pourra appeler le pont natif lorsqu'il tourne dans l'app :

```js
window.webkit?.messageHandlers?.rlLiveActivity?.postMessage({
  action: "start", // "start", "update" ou "end"
  matchID: String(match.id),
  tournament: "Nom du tournoi",
  homeTeam: "Équipe A",
  awayTeam: "Équipe B",
  homeTeamShort: "AAA",
  awayTeamShort: "BBB",
  homeScore: 0,
  awayScore: 0,
  status: "EN DIRECT",
  gameClock: "Game 2"
});
```

L'app native récupère automatiquement le premier match actuellement en direct à son ouverture et au retour au premier plan. Elle crée la Live Activity et transmet son jeton ActivityKit au serveur. Le pont JavaScript reste disponible pour ajouter ensuite un choix manuel du match.

## Prochaine intégration serveur indispensable

Le serveur RL LIVE dispose maintenant des routes `POST /activity-token` et `POST /activity-token/delete`, ainsi que d'un worker qui compare les scores et envoie les événements APNs aux activités enregistrées. Le paquet `httpx[http2]` est installé dans l'environnement virtuel du serveur. Pour activer l'envoi réel, il faut configurer les éléments Apple ci-dessous :

- `APNS_KEY_ID` : identifiant de la clé APNs Apple.
- `APNS_TEAM_ID` : identifiant de l'équipe Apple Developer.
- `APNS_BUNDLE_ID` : identifiant exact de l'application signé dans Xcode.
- `APNS_PRIVATE_KEY_PATH` : chemin serveur vers le fichier `.p8` privé.
- `APNS_ENVIRONMENT` : `sandbox` pour les builds de développement, `production` pour la distribution.
- `apns-push-type: liveactivity`
- `apns-topic: <bundle-id>.push-type.liveactivity`
- événements APNs `update` et `end`
- payload `content-state` strictement identique aux propriétés de `RLMatchAttributes.ContentState`.

Les jetons ActivityKit sont stockés séparément dans `activity_tokens.json`. Ne pas réutiliser les tokens Web Push VAPID existants : les tokens ActivityKit et Web Push sont deux mécanismes distincts. Tant que les identifiants Apple ne sont pas configurés sur le serveur, `/health` indique `waiting_for_apple_credentials` et aucun push APNs n'est envoyé.

## Sécurité et limites

La route d'enregistrement accepte uniquement des jetons hexadécimaux ActivityKit et des identifiants de match/activité bornés ; elle ne permet pas de choisir le contenu des notifications envoyées. Avant une mise en production publique, ajouter une authentification d'appareil et une politique de limitation de débit.

L'app démarre actuellement une activité pour le premier match renvoyé par `/live`. La création automatique d'activités pour les matchs qui commencent lorsque l'app n'a jamais été ouverte nécessitera ensuite un jeton push-to-start ActivityKit et son enregistrement côté serveur.

## Limites de cette étape

Ce dossier est un socle de code, pas encore une application compilée ou installable. Il faut Xcode sur macOS pour créer les signatures, compiler l'app et l'extension, puis installer sur un iPhone. Un Mac distant pourra être utilisé plus tard. La publication / distribution nécessite une configuration Apple Developer adaptée.
