# Randonnée — Documentation technique

*Document rédigé le 18 décembre 2026, pour la version 1.1.0 (build 1) de l'application.*

> **Nom de l'application.** L'application s'appelle « Randonnée » (`Randonnée.xcodeproj`, `Randonnée.app`). Pour des raisons historiques, certains fichiers et dossiers gardent le préfixe « MesRandos » : `MesRandosApp.swift` et le dossier de données `~/Documents/MesRandos/`.

---

## 1. Vue d'ensemble

Randonnée est une application macOS native, écrite en SwiftUI, qui sert de carnet personnel de randonnées. Chaque randonnée a une fiche contenant :

- des chiffres : distance, dénivelé positif et négatif, durée, cotation (échelle de difficulté du Club Alpin Suisse, CAS) ;
- un tracé GPX affiché sur une carte, et un profil d'altitude ;
- des photos et des vidéos ;
- des notes, la météo, les accompagnants et un indicateur « marmottes observées ».

Fonctions principales :

- Création, modification et suppression de randonnées, faites ou prévues.
- Import d'un fichier GPX et pré-remplissage des valeurs à partir du tracé.
- Carte par randonnée (plans Apple, cartes swisstopo), repères kilométriques, ouverture du départ dans l'application Plans.
- Carte globale de tous les tracés, avec regroupement des départs identiques.
- Photos et vidéos : ajout par glisser-déposer, visionneuse, choix de la photo de couverture.
- Recherche, tri, filtres (statut, cotation, canton) et regroupement par année.
- Bilan statistique.
- Export PDF d'une randonnée.
- Sauvegardes automatiques et manuelles, export et restauration par fichier zip, reconstitution en cas de fichier de données illisible.
- Aide intégrée (menu Aide).

L'interface est entièrement en français. L'application est destinée à un usage personnel. Elle n'est pas notarisée (voir la section 15).

## 2. Prérequis

| Élément | Valeur |
|---|---|
| Langage | Swift, SwiftUI |
| IDE | Xcode 26 ou plus récent (il contient le SDK macOS 26) |
| Plateforme | macOS uniquement |
| Version minimale de macOS | **macOS 26** : cible de déploiement du projet (*Target > General > Minimum Deployments*). Les API utilisées (`MagnifyGesture`, `proxy.plotFrame`, forme à deux paramètres de `onChange`) exigent au minimum macOS 14 : la cible pourrait être abaissée après vérification de la compilation. |
| Dépendances externes | Aucune bibliothèque tierce, uniquement des frameworks Apple. |
| Réseau | Nécessaire pour les tuiles swisstopo (cartes) et pour la carte du PDF. |

Frameworks Apple utilisés : `SwiftUI`, `Charts`, `AppKit`, `MapKit`, `CoreLocation`, `Combine`, `ImageIO`, `QuickLookThumbnailing`, `AVKit`, `UniformTypeIdentifiers`, `Foundation`.

L'application **n'est pas sandboxée** (la capacité *App Sandbox* est retirée dans *Signing & Capabilities*) : elle écrit directement dans `~/Documents/MesRandos/`. Au premier lancement, macOS demande donc l'autorisation d'accéder au dossier Documents. Sans sandbox, l'application ne peut pas être publiée sur le Mac App Store.

## 3. Organisation du projet

Les fichiers sont rangés dans trois groupes Xcode (`Model`, `Data`, `View`). `MesRandosApp.swift`, `Assets.xcassets` et le fichier Info (`Randonne-e-Info.plist`) restent à la racine.

```
Randonnée (projet Xcode, cible « Randonnée »)
├── MesRandosApp.swift               Point d'entrée, scènes, menu Aide
├── Assets.xcassets                  Icône (AppIcon)
├── Randonne-e-Info.plist            Réglages Info de l'application
├── Model/
│   ├── Hike.swift                   Hike, extensions de fichiers médias
│   ├── Cotation.swift               Cotation CAS : niveaux et couleurs (SwiftUI et AppKit)
│   ├── GPX.swift                    Lecture des GPX et calculs (distance, profil, dénivelés)
│   ├── Formatting.swift             Locale d'affichage, formatage des nombres, durées et dates
│   └── Weather.swift                Déduction du temps depuis le texte libre, icônes, boutons rapides
├── Data/
│   ├── Store.swift                  HikeStore : persistance, médias, sauvegardes, restauration
│   ├── TrackCache.swift             Cache mémoire des tracés de la carte globale
│   └── HikePDF.swift                Génération du PDF
└── View/
    ├── ContentView.swift            Fenêtre principale : liste, filtres, détail, menus
    ├── HikeDetailView.swift         Fiche : infos, carte, profil, galerie ; StatTile, ThumbnailView
    ├── HikeFormView.swift           Formulaire de création/édition ; composants annexes
    ├── RouteMapView.swift           Carte d'une randonnée (RouteMapView, RouteAnnotation)
    ├── RouteMapStyle.swift          Fonds de carte (styles, tuiles swisstopo), partagés par les deux cartes
    ├── GlobalMapView.swift          Carte globale (feuille) et son MKMapView
    ├── ElevationProfileView.swift   Graphique du profil d'altitude (Swift Charts)
    ├── MediaViewer.swift            Visionneuse plein écran photos/vidéos ; DeleteButton
    ├── StatsView.swift              Bilan statistique (Swift Charts)
    └── HelpView.swift               Fenêtre d'aide
```

## 4. Architecture

### 4.1 Principe

L'application suit un MVVM léger, avec un seul objet d'état partagé :

- **Modèle** : la structure `Hike` (valeur, `Codable`).
- **Store** : `HikeStore`, `ObservableObject` annoté `@MainActor`. Il possède la liste `hikes`, écrit sur le disque et gère tous les fichiers (médias, GPX, sauvegardes). Il est créé une fois dans `MesRandosApp` et injecté avec `.environmentObject(...)`.
- **Vues** : des vues SwiftUI qui lisent le store avec `@EnvironmentObject var store: HikeStore` et gardent leur état d'interface dans des `@State` locaux.

```mermaid
flowchart TD
    App[MesRandosApp] -->|environmentObject| Store[(HikeStore)]
    App --> Content[ContentView]
    App --> Help[HelpView]
    Content --> Row[HikeRow / CoverView]
    Content --> Detail[HikeDetailView]
    Content --> Form[HikeFormView]
    Content --> Stats[StatsView]
    Content --> GMap[GlobalMapSheet]
    Content -->|exportPDF| PDF[HikePDF]
    Detail --> RMap[RouteMapView]
    Detail --> Profile[ElevationProfileView]
    Detail --> Viewer[MediaViewer]
    Profile -.->|hover| Detail
    Detail -.->|highlight| RMap
    GMap --> GMapView[GlobalMapView]
    Store --> Disk[(~/Documents/MesRandos)]
    Store --> GPX[GPXLoader]
    Detail --> GPX
    Form --> GPX
    PDF --> Store
    PDF --> GPX
```

### 4.2 Flux de données

- La source de vérité est `store.hikes`. Chaque modification (ajout, mise à jour, suppression) assigne ce tableau, et un `didSet` appelle `save()` qui réécrit `randos.json` en entier.
- Les vues ne modifient jamais le fichier directement. `ContentView` modifie le tableau directement (`store.hikes[i] = …`, `store.hikes.append(…)`), tandis que `HikeDetailView` utilise `store.update(_:)` et `ContentView` utilise `store.delete(_:trashFiles:)` pour la suppression.
- Le formulaire travaille sur une **copie** de la randonnée (`@State var hike`) et renvoie le résultat par la closure `onSave`. Annuler ne modifie donc jamais le store, et ne touche aux fichiers médias que pour retirer ceux qui ont été ajoutés pendant la session (voir 7.4).
- La fiche reçoit la randonnée en paramètre (`let hike`). `ContentView` la retrouve par son identifiant à chaque rendu et lui attache `.id(hike.id)`, ce qui assure sa mise à jour ou sa reconstruction dès que la sélection ou le store change.

## 5. Modèle de données

### 5.1 La structure `Hike`

| Champ | Type | Rôle |
|---|---|---|
| `id` | `UUID` | Identifiant unique, utilisé partout (sélection, clés). |
| `date` | `Date` | Date de la randonnée. |
| `name` | `String` | Nom / sommet. Obligatoire dans le formulaire. |
| `canton` | `String` | Un ou plusieurs cantons séparés par « / » (`cantons` les découpe). |
| `start`, `end` | `String` | Coordonnées au format `(lat, lon)`, 6 décimales, point décimal, telles que produites par `coordText`. L'analyse de la carte globale accepte aussi `lat, lon` sans parenthèses. Si `start` et `end` sont égaux, la fiche affiche « Départ et arrivée ». |
| `difficulty` | `String` | Cotation CAS, valeur de `Cotation.all` (ex. `T3/T4`). |
| `distanceKm` | `Double` | Distance en km. |
| `ascent`, `descent` | `Double` | Dénivelés en mètres. |
| `durationMinutes` | `Int` | Durée totale en minutes. |
| `weather` | `String` | Texte libre, enregistré tel quel dans `randos.json`. `weatherKind` en déduit un type de temps (`Weather`) par mots-clés (orage, neige, pluie, brouillard, nuage, soleil), et `weatherIcon` en donne le symbole. |
| `companions` | `String` | « seul » par défaut, sinon texte libre. |
| `gpxFile` | `String` | **Nom** du fichier dans `GPX/` (pas un chemin). Vide si aucun. |
| `photoFolder` | `String` | **Nom** du sous-dossier dans `Medias/`. Vide : nom proposé calculé par `Hike.suggestedFolder`. |
| `topoSource` | `String` | Lien ou référence texte. |
| `remark` | `String` | Remarque. Les puces sont des « • ». |
| `isPlanned` | `Bool` | Randonnée prévue (pas encore faite). |
| `coverFile` | `String` | Nom du fichier image de couverture. Vide : première image par ordre de nom. |
| `marmots` | `Bool` | Marmottes observées. |

Propriétés calculées utiles : `durationText`, `cantons`, `topLevel` (niveau numérique le plus élevé de la cotation : `T3/T4` donne 4), `weatherIcon`, `weatherKind`, `distanceText`, `ascentText`, `descentText`.

### 5.2 Évolution du schéma

`Hike` implémente `init(from:)` à la main avec `decodeIfPresent(...) ?? valeurParDéfaut` pour **chaque** champ. Conséquence : ajouter un champ ne casse jamais la lecture d'un ancien `randos.json` ; il reçoit simplement sa valeur par défaut. C'est la règle à respecter pour toute évolution (voir la recette 14.1).

### 5.3 Constantes (`Hike.swift`) et formatage (`Formatting.swift`)

Dans `Hike.swift` :

- `videoExtensions`, `imageExtensions` : extensions de fichiers reconnues comme médias. Elles sont déclarées `nonisolated` pour pouvoir être lues hors du thread principal.

Dans `Formatting.swift` :

- `appLocale` : objet `Locale` qui fixe le format des dates, des nombres et des noms de mois à l'écran. Il est construit à partir de la première langue des réglages du Mac (`Locale.preferredLanguages.first`), avec le français de Suisse (`fr_CH`) en repli. Il est appliqué à toutes les vues dans `MesRandosApp.swift` (`.environment(\.locale, appLocale)`) et passé explicitement aux formatages faits en code (`.formatted(… .locale(appLocale))`). Il n'affecte que l'affichage : les données de `randos.json` sont écrites dans un format neutre (point décimal, dates ISO 8601).
- `numberText(_:maxDecimals:)` : nombre formaté avec `appLocale`, avec au plus N décimales (distances, dénivelés, bilan). Exceptions : la saisie dans `HikeFormView.swift` (`DecimalField.format` pour la distance et les dénivelés, et les champs heures et minutes), qui supprime les séparateurs de milliers.
- `durationString(_:)`, `Date.longText`, `Date.shortText`, `Date.timeText`, `Date.shortDateTimeText`, `Date.monthShortText` (mois abrégé, utilisé par l'axe du bilan dans `StatsView.swift`) : formatage d'affichage, qui suit `appLocale`.
- `metersText(_:)` (altitude arrondie à l'entier) et `coordText(_:)` (`(lat, lon)`, 6 décimales, point décimal).
- `posixFormatter(_:)`, `Date.fileDayText` (`yyyy-MM-dd`) et `Date.fileStampText` (`yyyy-MM-dd-HHmmss`) : noms de dossiers et de sauvegardes, lecture des dates EXIF. Ils utilisent la locale neutre `en_US_POSIX`, donc la langue du Mac n'a aucune influence. Ne jamais les remplacer par un formateur qui suit `appLocale` : le lien avec les anciens dossiers et sauvegardes serait coupé.

### 5.4 Cotation et couleurs (`Cotation.swift`)

L'énumération `Cotation` centralise la liste des cotations CAS, le calcul du niveau et les couleurs :

- `Cotation.all` : liste ordonnée des cotations proposées (`T1`, `T1/T2`, … `T6`).
- `Cotation.basic` : niveaux simples (T1 à T6), déduits de `Cotation.all` sans les cotations composées. Utilisés par le filtre de difficulté (`ContentView.swift`) et la répartition du bilan (`StatsView.swift`).
- `Cotation.level(_:)` : dernier chiffre de la cotation (ex. `T3/T4` → `4`), `1` si la cotation est illisible.
- `Cotation.color(for:)` et `Cotation.textColor(for:)` : couleurs SwiftUI à partir d'une cotation ; les variantes `forLevel:` partent d'un niveau.
- `Cotation.nsColor(forLevel:)` : couleur AppKit.
- Couleurs : **jaune** (`(0.98, 0.80, 0.10)`) pour T1 (texte noir à 80 % d'opacité), **rouge** (`(0.88, 0.15, 0.15)`) pour T2 et T3 (texte blanc), **bleu** (`(0.10, 0.35, 0.80)`) pour T4 et plus (texte blanc).
- Fournit les représentations `Color` (SwiftUI) et `NSColor` (AppKit).

## 6. Données sur disque

Racine : `~/Documents/MesRandos/`

```
MesRandos/
├── randos.json                        Liste des randonnées (JSON, dates ISO 8601, clés triées)
├── GPX/                               Fichiers GPX importés (copiés, jamais déplacés)
├── Medias/
│   └── <nom du dossier photos>/       Photos et vidéos d'une randonnée
├── Sauvegardes/
│   ├── randos-AAAA-MM-JJ.json         Copie automatique quotidienne (14 conservées)
│   └── randos-AAAA-MM-JJ-HHmmss.json  Copie manuelle (jamais supprimée automatiquement)
├── randos.avant-restauration-….json   Copie de l'état précédent, créée avant chaque restauration
└── randos.corrompu-….json             Copie d'un fichier illisible avant réparation
```

Points importants :

- Les sauvegardes JSON ne contiennent **que la liste** des randonnées. Les photos, vidéos et GPX ne sont sauvegardés que par l'export zip complet.
- Les fichiers médias ne sont reliés à une randonnée que par le **nom** du dossier (`photoFolder`). Renommer un dossier à la main dans le Finder sans mettre à jour la fiche coupe le lien.
- Un fichier GPX ou un dossier de médias peut être partagé par plusieurs randonnées. À la suppression avec option « corbeille », ils ne sont mis à la corbeille que s'ils ne sont utilisés par aucune autre fiche.

Les noms des fichiers de sauvegarde, d'avant-restauration et de copie corrompue sont produits par `Date.fileDayText` et `Date.fileStampText` (voir 5.3) : ne pas changer leur format.

## 7. Le store : `HikeStore` (`Store.swift`)

### 7.1 État publié

| Propriété | Rôle |
|---|---|
| `hikes: [Hike]` | La liste. Son `didSet` appelle `save()`. |
| `recovery: RecoveryIssue?` | Non nil quand `randos.json` est illisible : déclenche l'alerte de réparation dans `ContentView`. |
| `savingBlocked` (lecture seule) | `true` tant que les données n'ont pas pu être chargées : **aucune écriture** n'a lieu, pour ne jamais écraser un fichier abîmé. |
| `snapshots: [SnapshotInfo]` | Sauvegardes JSON valides, pour le menu de restauration. |

### 7.2 Initialisation

1. Crée `Medias/`, `GPX/` et `Sauvegardes/` s'ils n'existent pas.
2. `load()` : si `randos.json` n'existe pas, démarre à vide (premier lancement). S'il existe mais ne se décode pas, passe en `savingBlocked` et lève l'alerte de récupération.
3. Si le chargement a réussi, `dailySnapshot()` copie le fichier vers `randos-AAAA-MM-JJ.json` (une fois par jour) et supprime les copies automatiques au-delà des 14 plus récentes.

### 7.3 API publique

| Méthode | Description |
|---|---|
| `update(_:)` | Remplace une randonnée existante (par `id`). |
| `delete(_:trashFiles:)` | Supprime la fiche ; avec `trashFiles`, met à la corbeille le dossier médias et le GPX, chacun seulement s'il n'est pas utilisé par une autre randonnée. |
| `folder(for:)` | URL du dossier médias de la randonnée (`photoFolder` ou `Hike.suggestedFolder`). |
| `mediaFiles(for:sort:)` | Liste des médias filtrés (`imageExtensions` / `videoExtensions`), triés par nom (`localizedStandardCompare`) ou par date de prise de vue (EXIF, sinon date du fichier ; les fichiers sans date en dernier). Le tri par date lit chaque fichier : depuis une vue, utiliser `sortedByDate(_:)`. |
| `sortedByDate(_:)` | Version asynchrone du tri par date : la lecture des dates se fait hors du thread principal (`Task.detached`). |
| `coverURL(for:)` | Couverture : `coverFile` si le fichier existe, sinon premier média par ordre de nom. |
| `importMedia(_:into:)` | Ouvre les dossiers (un niveau), ne garde que les photos et vidéos, et copie dans le dossier de la randonnée. Un fichier de même nom n'est jamais remplacé : il reçoit un numéro (`IMG_0001 2.jpg`). Un fichier déjà situé dans le dossier de destination est ignoré. Renvoie les URL réellement créées. |
| `removeMedia(_:)` | Met un fichier à la corbeille (`trashItem`). |
| `captureDate(of:)` (statique, `nonisolated`) | Date de prise de vue d'une image (EXIF `DateTimeOriginal`), sinon dates du fichier (`creationDate` puis `contentModificationDate`), ou `.distantPast`. |
| `gpxURL(for:)` | URL du fichier GPX de la randonnée, ou `nil` s'il n'existe pas. |
| `importGPX(_:)` | Copie dans `GPX/` et renvoie le nom du fichier, ou `nil` si la copie échoue. Un fichier déjà dans `GPX/`, ou identique à un GPX du même nom, est réutilisé ; un GPX différent de même nom reçoit un numéro. |
| `snapshotNow()` | Sauvegarde manuelle horodatée (`yyyy-MM-dd-HHmmss`) ; renvoie le message récapitulatif à afficher. |
| `restoreSnapshot(_:)` | Restaure une sauvegarde JSON ; garde l'état précédent dans `randos.avant-restauration-….json`. |
| `restoreLatestSnapshot()` | Idem avec la dernière sauvegarde valide non vide, depuis l'alerte de récupération (conserve le fichier corrompu sous `randos.corrompu-….json`). |
| `reconstructFromFiles()` | Reconstruit une liste à partir de `Medias/` (analyse du préfixe `yyyy-MM-dd`) et associe les `GPX/` de même date (ou crée des fiches pour les GPX restants) quand plus rien n'est lisible. Les valeurs non déductibles (cotation, météo, remarques…) restent à leurs défauts. |
| `prepareZipRestore(_:)`, `applyZipRestore(_:)`, `discardZipRestore(_:)` | Restauration depuis un zip complet en deux temps : décompression via `/usr/bin/ditto` et analyse dans un dossier temporaire, confirmation de l'utilisateur, puis fusion. La fusion (`mergeFolder`) n'écrase aucun fichier existant. |
| `makeZip(of:to:)` (statique, `nonisolated`) | Crée le zip de sauvegarde complète via `NSFileCoordinator` (option `.forUploading`). |

### 7.4 Règles de sécurité des données

- Aucune restauration n'écrase l'ancien état sans en garder une copie.
- Les suppressions de fichiers passent par la **Corbeille** (`trashItem`), jamais par une suppression définitive.
- Dans le formulaire, retirer un fichier qui existait déjà le **marque** seulement (`toTrash`) : il disparaît de la grille, mais n'est mis à la Corbeille qu'à **Enregistrer**. **Annuler** le laisse intact. Les fichiers ajoutés *pendant la session* du formulaire sont, eux, mis à la corbeille si on annule.

## 8. Vues et composants

### 8.1 `MesRandosApp.swift`

Point d'entrée `@main` de l'application. Il déclare deux scènes et un menu.

- **Store** : `@StateObject private var store = HikeStore()` crée l'unique instance du store, qui vit aussi longtemps que l'application.
- **Fenêtre principale** : un `WindowGroup` affiche `ContentView`, avec trois modificateurs :
  - `.environmentObject(store)` rend le store accessible à toutes les vues ;
  - `.environment(\.locale, appLocale)` applique la locale d'affichage (voir 5.3) ;
  - `.frame(minWidth: 900, minHeight: 600)` fixe la taille minimale de la fenêtre.
- **Menu Aide** : un `.commands { CommandGroup(replacing: .help) { … } }` attaché au `WindowGroup` remplace le contenu du menu Aide par un seul bouton « Aide pour l'app Randonnée », avec le raccourci ⌘?. Il ouvre la fenêtre d'aide avec `openWindow(id: "aide")`, grâce à `@Environment(\.openWindow)`.
- **Fenêtre d'aide** : une scène `Window("Aide pour l'app Randonnée", id: "aide") { HelpView() }`, de taille par défaut 860 × 620. L'identifiant `"aide"` doit rester identique dans le bouton et dans la scène. `HelpView` ne reçoit ni le store ni la locale, car son contenu est statique.
- **Fenêtre unique** : `Window` (et non `WindowGroup`) garantit qu'il n'existe qu'une seule fenêtre d'aide : un nouvel appel à `openWindow` la ramène au premier plan.

Pour ajouter un autre menu ou un raccourci global, compléter ce bloc `.commands`. Les raccourcis propres à la fenêtre principale (⌘N, ⌘F, ⌘E, ⌘⌫) ne sont pas ici : ils sont définis dans `ContentView.swift`, dans la propriété `shortcuts`.

### 8.2 `ContentView.swift`

Fenêtre principale : `NavigationSplitView` (liste à gauche, fiche à droite).

Logique de la liste :

1. `filtered` applique `matches(_:)` : recherche texte (nom ou canton), statut, difficulté (une cotation `T3/T4` correspond à `T3` et à `T4`), canton.
2. `groups` construit les sections : « Prévues » (tri par date croissante) en premier, puis une section par année si le tri est par date, sinon une section unique « Triées par … ».
3. La sélection est un `Hike.ID?` ; le détail est retrouvé par `store.hikes.first(where:)`.

Éléments transversaux :

- **Raccourcis** : boutons invisibles dans `shortcuts` (⌘N, ⌘F, ⌘E, ⌘⌫). Les raccourcis d'édition et de suppression sont ignorés si un formulaire est ouvert ; la suppression est aussi ignorée quand la recherche a le focus.
- **Feuilles** : `editing` (formulaire), `showStats`, `showMap`.
- **Alertes** : récupération de données (`store.recovery`), messages d'information (`backupMessage`), confirmation de suppression, de restauration depuis une sauvegarde et depuis un zip.
- **Menu sauvegardes** (icône disque) : appelle les méthodes du store.
- **Actions** : `delete`, `chooseZipForRestore`, `exportPDF`, `exportBackup`.
- `CoverView` affiche la vignette via `store.coverURL(for:)` et superpose la pastille de cotation.

### 8.3 `HikeFormView.swift`

Formulaire en feuille de 560 × 720, découpé en cartes : GPX, Itinéraire, Effort, Conditions, Photos et sources, Remarque.

- **Suggestion GPX** : `.task(id: hike.gpxFile)` charge le GPX en arrière-plan ; si ses valeurs diffèrent de celles saisies (`suggestionDiffers`), un encadré propose **Appliquer** (`applySuggestion`). Le dénivelé n'est repris que si le GPX contient des altitudes (`!s.profile.isEmpty`), et la durée uniquement si le GPX contient des horodatages. Le choix du fichier passe par `store.importGPX(_:)`. Si la copie échoue, l'état `gpxNotice` affiche un message orange dans la carte GPX et le fichier de la randonnée n'est pas modifié.
- **Avertissements** : `warnings` signale durée ou distance à zéro et date future pour une randonnée non « prévue » ; l'alerte permet d'enregistrer quand même.
- **Conditions** : propose des boutons météo (`Weather.chips`, défini dans `Weather.swift`) qui ajoutent le mot séparé par « / ». Si des accompagnants existent déjà dans l'historique (`!companionSuggestions.isEmpty`), affiche les 6 plus fréquents. L'interrupteur **Marmottes** est affiché dans tous les cas, indépendamment de l'historique des accompagnants.
- **Médias** : `mediaZone` (zone de dépôt acceptant fichiers et dossiers via `dropDestination(for: URL.self)`, bouton *Ajouter…*), vignettes `FormMediaThumb` (84 × 84), croix de retrait, étoile de couverture. L'ajout passe entièrement par `store.importMedia(_:into:)` : c'est lui qui ouvre les dossiers, ne garde que les photos et vidéos, et renomme les fichiers dont le nom existe déjà (`IMG_0001 2.jpg`). Le formulaire ne fait aucun tri lui-même ; si rien n'a été copié, il affiche « Aucune photo ou vidéo n'a été ajoutée ». L'état `addedURLs` mémorise les fichiers réellement copiés pendant la session, tels que les renvoie `importMedia` (noms numérotés compris) : annuler le formulaire retire exactement ceux-là. L'état `toTrash` mémorise les fichiers existants retirés par l'utilisateur : ils sont filtrés de la grille par `refreshMedia`, un message orange en indique le nombre, et ils ne partent à la Corbeille que dans `save()`. Le dossier est fixé au premier ajout (nom proposé calculé à ce moment-là).
- **Composants annexes** : `DecimalField` (accepte point ou virgule), `EditTile`, `DateField` (calendrier graphique en popover), `FormMediaThumb`.
- **Remarque** : `continueBullet` gère les listes à puces (« - » + espace devient « • », Entrée prolonge la liste, Entrée sur une puce vide la termine).
- Les couleurs de cotation viennent de `Cotation.swift` (voir 5.4).

### 8.4 `HikeDetailView.swift`

Fiche en lecture : en-tête (avec bouton *Marquer comme faite* si la sortie est prévue), grille d'infos (`StatTile`), carte (`RouteMapView`) avec boutons superposés, remarque, profil d'altitude (`ElevationProfileView`), galerie.

- Le GPX est chargé en tâche détachée dans `loadRoute()` (`.task(id: hike.gpxFile)`) ; il alimente la carte, le profil et les repères kilométriques.
- L'état `hoverPoint` relie le profil et la carte : le point survolé dans le profil est transmis à `RouteMapView` (`highlight`).
- La galerie recharge ses fichiers avec `reload()` à l'apparition, au changement de tri et quand la randonnée change (`.onChange(of: hike)`). La liste triée par nom s'affiche tout de suite. Avec le tri par date, `reload()` lance en arrière-plan `store.sortedByDate(_:)`, car la lecture des dates EXIF est lente avec beaucoup de photos. La tâche est mémorisée dans `reloadTask` et annulée à chaque nouveau rechargement, pour qu'un résultat périmé n'écrase pas le bon. Si la grille affichée contient déjà des fichiers de la nouvelle liste, elle est gardée telle quelle pendant le calcul, et n'est remplacée que si l'ordre diffère : fermer la visionneuse ne réordonne donc pas la grille. `autoCover` mémorise la couverture automatique (premier fichier par ordre de nom) pour afficher l'étoile.
- Glisser-déposer de fichiers sur la fiche : `importMedia` (dossiers ouverts, photos et vidéos seulement, doublons renumérotés) puis `reload`. Le bouton *Ajouter…* fait de même.
- Clic sur une vignette : ouverture de `MediaViewer` en feuille (`viewerIndex`), avec rechargement à la fermeture.
- Clic droit sur une vignette : définir ou retirer la couverture, mettre à la corbeille (`FileManager.default.trashItem`, en réinitialisant `coverFile` si c'était la couverture).
- `ThumbnailView` génère les vignettes avec `QLThumbnailGenerator` (photos et vidéos, avec icône lecture superposée pour les vidéos). Elle remet `image` à `nil` chaque fois que l'URL change, pour ne jamais afficher la miniature d'un autre fichier (cas de la bande de miniatures de `MediaViewer` après une suppression). `StatTile` est la tuile d'une valeur (réutilisée par `StatsView`).
- Boutons de la carte : recentrer, repères km (préférence `showKm`), départ dans Plans, itinéraire à pied jusqu'au départ.

### 8.5 `GlobalMapView.swift`

Carte globale : `GlobalMapSheet` (la feuille SwiftUI : en-tête, filtres, carte, carte de sélection) et `GlobalMapView` (`NSViewRepresentable` autour de `MKMapView`).

1. À l'ouverture, `loadTracks()` (asynchrone) appelle `await TrackCache.shared.coords(for:)` pour chaque tracé. Cet acteur (`Data/TrackCache.swift`) lit le GPX, le **sous-échantillonne** à environ 400 points (plus le dernier) et garde le résultat en mémoire selon la date de modification du fichier : un GPX modifié est relu. Le cache n'est pas enregistré sur disque : il repart à zéro à chaque lancement.
2. `visible` applique le filtre d'année. `lines` produit les polylignes ; `clusters` regroupe les départs situés à moins de **150 m** les uns des autres (valeur dans le code).
3. Le point de départ vient du premier point du GPX, sinon des coordonnées du champ `start` (analyse tolérante dans `parseCoord`).
4. Un clic sur une épingle appelle `onSelectCluster` avec les identifiants ; `selectionCard` liste les randonnées. Cliquer une ligne appelle `onOpen(id)` (qui sélectionne la fiche dans `ContentView`) puis ferme la feuille.
5. Les polylignes (`HikePolyline`) portent le niveau de cotation et l'état « prévue » (tirets) ; les épingles (`StartAnnotation`) portent la liste d'identifiants. Une épingle de plusieurs randonnées est violette avec leur nombre.
6. Le coordinateur ne reconstruit les overlays que si la « signature » (identifiants des lignes et des groupes) a changé.
7. Le fond de carte vient de `RouteMapStyle.swift`, partagé avec la carte de la fiche, et de la préférence `mapStyle`.

### 8.6 Graphiques, visionneuse, bilan et carte de la fiche

#### `ElevationProfileView.swift`

`ElevationProfileView(points: [ProfilePoint], hover: Binding<ProfilePoint?>)` dessine le profil d'altitude avec **Swift Charts**.

- **Tracé** : une `AreaMark` (dégradé de la couleur d'accentuation) et une `LineMark` (trait de 2 pt) pour chaque `ProfilePoint`.
- **Échelles** : l'axe X va de 0 à la distance totale (au moins 0,1 km). L'axe Y va de l'altitude minimale à la maximale, avec une marge de 8 % de l'écart (au moins 20 m).
- **Axes** : environ 6 repères en X (« n km »), altitudes formatées par `metersText` en Y.
- **Survol** : une zone transparente (`chartOverlay`) suit la souris avec `onContinuousHover`. Elle convertit la position en kilomètres (`proxy.value(atX:)`) puis choisit le `ProfilePoint` le plus proche, écrit dans le `Binding` `hover`. Quand la souris quitte le graphique, `hover` repasse à `nil`.
- **Affichage du point survolé** : une ligne verticale (`RuleMark`), un point (`PointMark`) et une pastille « km · altitude ».
- **Point de vigilance** : la recherche du point le plus proche parcourt toute la liste à chaque mouvement de souris (au plus environ 400 points, voir la section 9) ; cela reste largement suffisant.

#### `MediaViewer.swift`

`MediaViewer(files: [URL], index: Binding<Int?>)` est la visionneuse plein écran des photos et vidéos. Elle est présentée en feuille par `HikeDetailView`, qui recharge sa galerie à la fermeture (`onDismiss: reload`).

- **État** : la liste reçue est copiée dans un `@State` local (`items`) ; `index` désigne le média courant, `nil` ferme la feuille.
- **Taille** : 85 % de la largeur et 88 % de la hauteur de l'écran principal, avec un minimum de 900 × 650.
- **Images** : chargées avec `NSImage(contentsOf:)`, affichées en `scaledToFit` sur un fond flou de la même image. Zoom par pincement (jusqu'à 8×), double-clic (2,5×, ou retour à 1×) et déplacement par glissement quand l'image est zoomée. Le zoom est réinitialisé à chaque changement de média.
- **Vidéos** : un `AVPlayer` est créé et démarre automatiquement ; il est mis en pause quand on change de média ou qu'on ferme.
- **Navigation** : flèches gauche et droite (circulaire), clic sur une miniature de la bande du bas (`ThumbnailView`, 56 px), compteur et nom du fichier en haut. La date de prise de vue (`HikeStore.captureDate(of:)`) est affichée avec `shortDateTimeText`, seulement si elle est connue.
- **Raccourcis** : ← et → pour naviguer, ⌘⌫ pour mettre à la corbeille, Échap pour fermer.
- **Suppression** : après confirmation, le fichier est mis à la corbeille et retiré de la liste locale ; la visionneuse passe au suivant, ou se ferme s'il n'y en a plus. Si le fichier supprimé était la couverture, `coverURL(for:)` revient à la première image, car il vérifie que le fichier existe. Le chargement du média affiché est déclenché une seule fois : `deleteCurrent` n'appelle `loadCurrent()` à la main que si l'index ne change pas (suppression d'un média qui n'est pas le dernier) ; quand l'index change (suppression du dernier), `onChange(of: index)` s'en charge. Un double appel recréerait le lecteur et relancerait les vidéos.
- `DeleteButton` (défini dans ce fichier) est le bouton rond rouge de suppression, avec effet de survol.

#### `StatsView.swift`

`StatsView` est le bilan, présenté en feuille de 700 × 740 par `ContentView`. Il lit `store.hikes` par `@EnvironmentObject`.

- **Périmètre** : seules les randonnées **faites** (`!isPlanned`) comptent. Le menu « Période » limite à une année ; sans sélection, toutes les années sont incluses. Si aucune randonnée ne correspond, un message le dit.
- **Tuiles** : nombre de sorties, distance totale, dénivelé positif total, durée totale (en réutilisant `StatTile`).
- **Graphique** : barres (`BarMark`) avec choix de la mesure (`Metric` : distance ou dénivelé +). Sans année choisie, une barre par année ; avec une année, une barre par mois (libellés abrégés selon `appLocale`). Quand il y a trois barres ou moins, leur largeur est fixée à 60 pt.
- **Répartition par difficulté** : une barre par niveau de `Cotation.basic`, colorée comme la cotation. Le niveau d'une randonnée est `topLevel` : une cotation `T3/T4` est donc comptée en **T4**.
- **Records** : trois tuiles (plus longue distance, plus gros dénivelé +, plus longue durée) avec le nom de la randonnée concernée.
- Types internes : `Metric`, `Bucket`, `Level`.

#### `RouteMapView` et `RouteMapStyle` (`RouteMapView.swift`, `RouteMapStyle.swift`)

`RouteMapView(coordinates:kmMarks:style:recenter:highlight:)` est la carte d'une seule randonnée : un `NSViewRepresentable` autour de `MKMapView`.

- **Entrées** : la liste de coordonnées du tracé, les repères kilométriques (`[KmMark]`), le style de carte, un compteur `recenter` (chaque incrément recentre la carte) et `highlight`, la coordonnée du point survolé dans le profil (ou `nil`).
- **Tracé** : une `MKPolyline` rouge de 3 pt, au niveau `.aboveLabels`.
- **Épingles** (`RouteAnnotation`, avec `Kind` : `start`, `end`, `startEnd`, `km(Int)`, `cursor`) : si le départ et l'arrivée sont à moins de 100 m, une seule épingle verte « Départ et arrivée » ; sinon une épingle verte pour le départ et une rouge pour l'arrivée. Les repères kilométriques sont des images dessinées à la volée (`kmImage`, mises en cache dans un dictionnaire statique). Le curseur est un point bleu bordé de blanc, créé, déplacé ou retiré selon `highlight`.
- **Mise à jour** : le tracé et les épingles de départ et d'arrivée ne sont reconstruits (avec recadrage de la carte) que si la « signature » du tracé change : nombre de points, première latitude, dernière longitude. Les repères kilométriques ont leur propre signature (`marksSignature`, la liste de leurs valeurs) : ils sont ajoutés ou retirés seuls, donc les afficher ou les masquer ne touche ni au tracé ni au zoom. Quand le tracé change, `marksSignature` est remis à `nil` pour que les repères de l'ancien tracé soient remplacés. La fiche étant recréée pour chaque randonnée (`.id(hike.id)`), la signature du tracé suffit à détecter les changements.
- **Cadrage** : `fit` ajuste la carte au tracé avec des marges (haut 40, gauche 30, bas 30, droite 50), à l'ouverture et sur demande.
- **Fonds de carte** (définis dans `RouteMapStyle.swift`, partagés avec la carte globale) : le style retire puis rajoute les couches de tuiles. Les couches swisstopo sont des tuiles WMTS (zoom maximal 18). `.plan` n'ajoute rien (plan Apple), `.swisstopo` remplace le fond par la carte nationale en couleur, `.sentiers` utilise la carte grise avec les sentiers de randonnée par-dessus.

`RouteMapStyle` est une énumération `String` (`.plan` = « Plan », `.swisstopo` = « swisstopo », `.sentiers` = « Sentiers »), `CaseIterable` et `Identifiable`. Sa valeur brute sert à la fois d'étiquette dans les menus et de valeur enregistrée par `@AppStorage("mapStyle")` : **modifier ces textes réinitialise le choix des utilisateurs**.

### 8.7 `HelpView.swift`

Fenêtre d'aide : liste de rubriques (`HelpTopic`) à gauche, page à droite. Les briques `HelpPage`, `HelpText`, `HelpBullet`, `HelpStep`, `ShortcutRow` mettent en forme le contenu, rédigé en Markdown léger. **Toute modification de comportement de l'application doit être reportée dans ce fichier.**

## 9. GPX et profil d'altitude (`GPX.swift`)

### 9.1 Types de données

Tous sont `nonisolated` : ils peuvent être créés et lus hors du thread principal.

| Type | Contenu |
|---|---|
| `GPXPoint` | Un point brut du fichier : `coord`, `ele?`, `time?`. |
| `ProfilePoint` | Un point du profil : `id` (rang), `km` (distance cumulée), `ele` (altitude lissée), `coord`. |
| `KmMark` | Un repère kilométrique : `km` (entier) et `coord`. |
| `RouteData` | Résultat complet : `coords`, `profile`, `kmMarks`, `totalKm`, `ascent`, `descent`, `durationMinutes?`, `startDate?`, `error?`. Un `RouteData()` vide est valide ; un échec renvoie `RouteData(error: "…")`. |

`metersText(_:)` et `coordText(_:)` sont dans Formatting.swift (voir 5.3).

### 9.2 Lecture : `GPXLoader.load(from:)`

Fonction **synchrone**, à appeler hors du thread principal (`Task.detached`).

1. Lit le fichier ; retire un éventuel BOM UTF-8. Erreurs possibles : « Fichier vide ou illisible », « XML invalide : … », « Aucun point de trace trouvé » (moins de 2 points).
2. Analyse en flux avec `XMLParser`. Elle est tolérante : les noms d'éléments sont lus sans préfixe d'espace de noms et en minuscules ; les points sont ceux des éléments `trkpt` et `rtept` ; `lat` et `lon` acceptent une virgule décimale ; les dates sont lues en ISO 8601 avec ou sans fractions de seconde. Les `wpt` (points de repère) sont ignorés.
3. `build(_:)` calcule :
   - **la distance** : cumul des distances entre points consécutifs (`CLLocation.distance`, distance horizontale) ;
   - **les repères km** : un pas choisi parmi 1, 2, 5, 10, 20, 50 km pour obtenir au plus 12 repères ; un repère trop proche de l'arrivée (moins de 300 m) est omis ;
   - **les altitudes** : utilisées seulement si au moins 90 % des points en ont une ; les valeurs manquantes reprennent la dernière connue ;
   - **le profil** : environ 400 points (pas régulier), chaque altitude étant la moyenne glissante de 5 valeurs ;
   - **les dénivelés** : calculés sur tous les points après lissage (moyenne glissante de 5), avec un seuil d'hystérésis de **3 m** (`gainLoss`), arrondis à 0,1 m ;
   - **la durée** : écart entre la première et la dernière date (temps écoulé, **pauses incluses**), en minutes ; `nil` sans dates.
4. Sans altitude exploitable, `profile` est vide et les dénivelés valent 0 ; le formulaire ne propose alors pas d'appliquer les dénivelés.

Les valeurs saisies à la main peuvent différer légèrement de celles du GPX (autre algorithme de lissage ou autre seuil dans l'appareil d'origine). Le seuil se règle dans `gainLoss(threshold:)`.

## 10. Export PDF (`HikePDF.swift`)

`HikePDF.export(hike:store:to:)` (async, retourne `nil` si tout va bien, sinon un message d'erreur) :

1. Charge le GPX en tâche détachée.
2. `mapImage` télécharge les tuiles swisstopo (`ch.swisstopo.pixelkarte-farbe`, projection Web Mercator 3857) en parallèle (`withTaskGroup`), choisit le niveau de zoom (entre 5 et 17) pour que le tracé tienne dans 1030 × 520 px avec une marge de 15 % (`1.15`), les assemble dans un `NSBitmapImageRep`, puis dessine le tracé (blanc 8 pt puis rouge 4,5 pt), le point d'arrivée (gris, uniquement si distant d'au moins 100 m du départ), le point de départ (vert) et la mention « © swisstopo ». Sans réseau, la carte est simplement omise.
3. `pickPhotos` retient au plus 6 images (la couverture en premier, les autres réparties régulièrement sur l'ensemble) ; `thumbnail` les réduit à 1000 px max.
4. Les pages sont des vues SwiftUI (595 × 842 pt, A4) rendues avec `ImageRenderer` dans un `CGContext` PDF :
   - `PDFFirstPage` : titre, cotation, chiffres (`PDFStat`), détails (`PDFRow`, dont les marmottes pour une randonnée faite), carte, profil (`PDFProfile`, avec lignes d'altitude et marqueur rouge du point haut), remarque courte (`PDFRemarkBox`).
   - `PDFRemarkPage` : ajoutée si la remarque dépasse 200 caractères ou 4 lignes (`Hike.remarkFitsOnFirstPage`, extension privée) ; évite de déborder la première page.
   - `PDFPhotosPage` : photos par deux en grille, avec « n sur total ».
5. Les vues du PDF forcent le mode clair (`.environment(\.colorScheme, .light)`).

## 11. Concurrence

Le projet utilise l'isolation par défaut sur le thread principal. Règles appliquées :

- `HikeStore` et `HikePDF` sont `@MainActor`. Tout accès aux données publiées se fait depuis le thread principal.
- Les travaux lourds s'exécutent dans `Task.detached` : lecture des GPX, création de vignettes dans le formulaire (`FormMediaThumb`), décompression d'un zip (`unzip`), scan de GPX à la reconstitution (`scanGPX`). La carte globale passe par l'acteur `TrackCache`.
- Ce qui est appelé depuis ces tâches doit être `nonisolated` : les types et méthodes de `GPX.swift`, `Cotation.level`, `GPXInfo`, les constantes `imageExtensions` / `videoExtensions`, les fonctions statiques `unzip`, `scanGPX`, `makeZip`, `fetchTile`, `makeThumb`, `captureDate`, `sortByDate` et `posixFormatter`.
- Symptôme typique d'un oubli : l'avertissement « Main actor-isolated … can not be referenced from a nonisolated context ». La correction est d'ajouter `nonisolated` à la déclaration concernée.

## 12. Services externes et attributions

- **swisstopo** (`wmts.geo.admin.ch`) : couches `ch.swisstopo.pixelkarte-farbe`, `ch.swisstopo.pixelkarte-grau` et `ch.swisstopo.swisstlm3d-wanderwege`, utilisées pour la carte de la fiche, la carte globale (styles Swisstopo et Sentiers) et la carte du PDF. La mention « © swisstopo » doit rester affichée.
- **Plans / MapKit** : fond de carte standard, ouverture du départ et itinéraires à pied (`MKMapItem`).
- Aucun compte, clé d'API ni collecte de données.

## 13. Préférences utilisateur (`@AppStorage`)

| Clé | Type | Défaut | Utilisée par | Rôle |
|---|---|---|---|---|
| mapStyle | RouteMapStyle | .swisstopo | fiche, carte globale | Style de carte, partagé entre les deux cartes. |
| thumbSize | Double | 130 | fiche | Taille des vignettes de la galerie (90 à 240). |
| mediaSort | MediaSort | .date | fiche | Tri des médias (nom ou date de prise de vue). |
| showKm | Bool | true | fiche | Affichage des repères kilométriques. |

## 14. Recettes pour faire évoluer l'application

### 14.1 Ajouter un champ à une randonnée

1. `Hike.swift` : ajouter la propriété avec une valeur par défaut dans `struct Hike`.
2. `Hike.swift` : ajouter la ligne `monChamp = try c.decodeIfPresent(Type.self, forKey: .monChamp) ?? valeurParDéfaut` dans `init(from:)`. Ne jamais oublier cette ligne : c'est elle qui protège les anciens fichiers.
3. `HikeFormView.swift` : ajouter le contrôle dans la carte adaptée.
4. `HikeDetailView.swift` (et, si utile, `HikePDF.swift`, `StatsView.swift`) : afficher la valeur.
5. Mettre à jour `HelpView.swift`.

### 14.2 Ajouter un filtre ou un tri à la liste

- Tri : ajouter un cas à `SortOption` (libellé inclus) et au `switch` de `sorted(_:)` dans `ContentView`.
- Filtre : ajouter un `@State`, une condition dans `matches(_:)`, un `Picker` dans le menu de `filterBar`, et l'inclure dans `isFiltered` et dans « Réinitialiser les filtres ».

### 14.3 Ajouter un style de carte

Ajouter un cas à `RouteMapStyle` (`RouteMapStyle.swift`) et le traiter là où les couches sont définies. Les fonds de carte étant partagés, la fiche et la carte globale en profitent ensemble (vérifier les deux).

### 14.4 Ajouter une page au PDF

Créer une vue SwiftUI de 595 × 842 pt (voir `PDFPhotosPage` comme modèle), puis l'ajouter avec `add(MaVue(...))` dans `HikePDF.export`, à la position voulue. Les données lourdes (images, GPX) doivent être préparées avant l'ouverture du `CGContext`.

### 14.5 Changer une cotation ou une couleur

La liste est `Cotation.all` (`Cotation.swift`) ; `Cotation.basic` en est déduite, donc rien d'autre à modifier. Les couleurs sont dans le même fichier.

### 14.6 Modifier le rayon de regroupement des départs

Remplacer `< 150` (en mètres) dans la propriété `clusters` de `GlobalMapSheet`.

### 14.7 Ajuster le calcul du dénivelé

Modifier le seuil de `GPXLoader.gainLoss(_:threshold:)` (3 m par défaut) ou la largeur du lissage dans `GPXLoader.build`. Un seuil plus élevé donne des dénivelés plus faibles.

### 14.8 Ajouter un format d'export

S'inspirer de `exportPDF` dans `ContentView` : panneau `NSSavePanel`, tâche asynchrone, message d'erreur remonté par `backupMessage`.

### 14.9 Ajouter un type de temps

1. `Weather.swift` : ajouter un cas à `enum Weather`, son icône dans `icon`, et la condition dans `guess(from:)` (l'ordre des tests compte : le premier qui correspond gagne).
2. Si un bouton rapide est voulu, l'ajouter à `Weather.chips`.
3. Mettre à jour `HelpView.swift` si le comportement visible change.

## 15. Build et distribution

- **Configuration** : *General* : version 1.1.0, build 1, App Icon `AppIcon`. *Info* : `Localizations` contient le français (pour que les fenêtres système, comme le panneau d'enregistrement, s'affichent en français). Catégorie d'application : Voyage.
- **Signature** : « Sign to Run Locally » (signature ad hoc). Il n'y a pas de compte Apple Developer payant, donc **pas de notarisation**.
- **Architectures** : *Standard Architectures* (Apple Silicon et Intel), *Build Active Architecture Only* à `No` en Release.
- **Fabrication** : *Product > Archive*. L'assistant *Distribute App* propose « Direct Distribution » (qui exige un compte payant) ; la méthode utilisable est *Custom > Copy App*, ou bien copier l'app depuis l'archive (clic droit sur le `.xcarchive` > *Afficher le contenu du paquet* > `Products/Applications`).
- **Emballage** : zip (clic droit > Compresser) ou DMG (`hdiutil create`, signalé obsolète dans macOS 27 avec `diskutil image` comme remplaçant).
- **Installation chez un utilisateur** : au premier lancement, macOS bloque l'app non notarisée. Aller dans *Réglages Système > Confidentialité et sécurité > Ouvrir quand même*, puis autoriser l'accès au dossier Documents.
- **Mise à jour** : remplacer l'app dans *Applications* ; les données ne sont pas touchées. Incrémenter la version à chaque livraison.

## 16. Liste de contrôle avant livraison

1. Créer une randonnée avec GPX : les valeurs se remplissent avec **Appliquer** ; la carte et le profil s'affichent ; le survol du profil déplace le point bleu sur la carte.
2. Ajouter des photos par glisser-déposer dans le formulaire ; retirer l'une d'elles ; choisir une couverture (étoile) ; enregistrer. Vérifier la vignette dans la liste et que le fichier retiré est dans la Corbeille.
3. Annuler un formulaire après ajout de photos : les photos ajoutées ont disparu du dossier. Annuler après avoir retiré une photo existante : elle est toujours là.
4. Renseigner « marmottes » : visible dans la fiche et dans le PDF.
5. Créer deux randonnées avec le même départ : une seule épingle violette « 2 » sur la carte globale, qui liste les deux.
6. Ouvrir la visionneuse : navigation, zoom, lecture d'une vidéo, suppression d'un fichier.
7. Ouvrir le bilan : totaux, graphique par année et par mois, records.
8. Exporter un PDF (avec et sans remarque longue, avec et sans réseau).
9. Créer une sauvegarde manuelle, exporter un zip, puis restaurer chacun.
10. Corrompre volontairement une **copie** de `randos.json` : l'alerte de récupération doit apparaître et rien ne doit être écrasé.
11. Vérifier le mode sombre, le menu Aide et le titre de la fenêtre d'aide (qui doivent afficher « Aide pour l'app Randonnée ») et les raccourcis (⌘N, ⌘F, ⌘E, ⌘⌫, ⌘?).
12. Installer l'app sur un second compte macOS et lancer le premier démarrage.
13. Déposer sur la fiche un dossier contenant des photos et un PDF : seules les photos sont ajoutées. Déposer deux fois la même photo : la seconde est numérotée.
14. Avec le tri par date et beaucoup de photos : l'interface reste fluide, et fermer la visionneuse ne réordonne pas la grille.
15. Masquer puis afficher les repères kilométriques après un zoom : la carte ne bouge pas.

## Annexe : glossaire

- **Échelle CAS** : échelle de cotation des randonnées du Club Alpin Suisse, de T1 (randonnée) à T6 (randonnée alpine difficile). Une cotation composée comme `T3/T4` signifie un itinéraire entre deux niveaux.
- **GPX** : format de fichier de traces GPS.
- **WMTS** : service de tuiles cartographiques ; swisstopo y publie ses cartes nationales.
- **Notarisation** : contrôle d'Apple sur une app distribuée hors App Store, réservé aux membres du programme développeur payant.
