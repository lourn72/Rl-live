# RL LIVE — iOS / ActivityKit

Ce dossier contient le premier socle natif iOS. Il est indépendant du site GitHub Pages : aucune fonctionnalité ni aucun fichier web n'est remplacé.

## Contenu

- `App/RLLiveApp.swift` : conteneur WKWebView qui affiche le site actuel et pont JavaScript natif.
- `Shared/RLMatchAttributes.swift` : données partagées par l'app et l'extension Live Activity.
- `Widget/RLLiveActivityWidget.swift` : interface écran verrouillé + Dynamic Island.
- `Widget/RLLiveWidgetBundle.swift` : extension WidgetKit.

## Pré-requis Xcode

Créer une app iOS et une extension Widget Extension, puis ajouter ces fichiers aux cibles correspondantes :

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

Le site web actuel n'appelle pas encore ce pont. Il faudra brancher ces événements sur la sélection d'un match et sur les données reçues par `loadData()`, puis tester sur un iPhone.

## Prochaine intégration serveur indispensable

Le code client reçoit le push token ActivityKit, mais ne l'envoie volontairement pas encore au serveur. Il faut d'abord créer une route authentifiée côté API pour enregistrer et révoquer ces tokens, puis envoyer les mises à jour APNs avec :

- `apns-push-type: liveactivity`
- `apns-topic: <bundle-id>.push-type.liveactivity`
- événements APNs `update` et `end`
- payload `content-state` strictement identique aux propriétés de `RLMatchAttributes.ContentState`.

Ne pas réutiliser les tokens Web Push VAPID existants : les tokens ActivityKit et Web Push sont deux mécanismes distincts.

## Limites de cette étape

Ce dossier est un socle de code, pas encore une application compilée ou installable. Il faut Xcode sur macOS pour créer les signatures, compiler l'app et l'extension, puis installer sur un iPhone. Un Mac distant pourra être utilisé plus tard. La publication / distribution nécessite une configuration Apple Developer adaptée.
