# WildHiki — Documentation technique

*Document rédigé le 28 décembre 2026, pour la version 1.2.1 (build 1) de l'application.*

> **Nom de l'application.** L'application s'appelle « WildHiki » (`WildHiki.xcodeproj`, `WildHiki.app`). Pour des raisons historiques, certains fichiers et dossiers gardent le préfixe « MesRandos » : `WildHikiApp.swift` et le dossier de données `~/Documents/MesRandos/`.

---

## Table des matières

- [1. Vue d'ensemble](#1-vue-densemble)
- [2. Prérequis](#2-prérequis)
- [3. Organisation du projet](#3-organisation-du-projet)
- [4. Architecture](#4-architecture)
  - [4.1 Principe](#41-principe)
  - [4.2 Flux de données](#42-flux-de-données)
  - [4.3 Exemple de flux : export PDF](#43-exemple-de-flux--export-pdf)
- [5. Modèle de données](#5-modèle-de-données)
  - [5.1 La structure `Hike`](#51-la-structure-hike)
  - [5.2 Évolution du schéma](#52-évolution-du-schéma)
  - [5.3 Constantes et formatage](#53-constantes-hikeswift-et-formatage-formattingswift)
  - [5.4 Cotation et couleurs](#54-cotation-et-couleurs-cotationswift)
- [6. Données sur disque](#6-données-sur-disque)
- [7. Le store : `HikeStore`](#7-le-store--hikestore-storeswift)
  - [7.1 État publié](#71-état-publié)
  - [7.2 Initialisation](#72-initialisation)
  - [7.3 API publique](#73-api-publique)
  - [7.4 Règles de sécurité des données](#74-règles-de-sécurité-des-données)
- [8. Vues et composants](#8-vues-et-composants)
  - [8.1 `WildHikiApp.swift`](#81-wildhikiappswift)
  - [8.2 `ContentView.swift`](#82-contentviewswift)
  - [8.3 `HikeFormView.swift`](#83-hikeformviewswift)
  - [8.4 `HikeDetailView.swift`](#84-hikedetailviewswift)
  - [8.5 `GlobalMapView.swift`](#85-globalmapviewswift)
  - [8.6 Graphiques, visionneuse, bilan et carte de la fiche](#86-graphiques-visionneuse-bilan-et-carte-de-la-fiche)
  - [8.7 `HelpView.swift`](#87-helpviewswift)
  - [8.8 `HikeMapSheet.swift`](#88-hikemapsheetswift)
  - [8.9 `PDFPhotoPicker.swift`](#89-pdfphotopickerswift)
  - [8.10 Composants](#810-composants-viewcomponents)
- [9. GPX et profil d'altitude](#9-gpx-et-profil-daltitude-gpxswift)
  - [9.1 Types de données](#91-types-de-données)
  - [9.2 Lecture : `GPXLoader.load(from:)`](#92-lecture--gpxloaderloadfrom)
- [10. Export PDF](#10-export-pdf-hikepdfswift)
- [11. Concurrence](#11-concurrence)
- [12. Services externes et attributions](#12-services-externes-et-attributions)
- [13. Préférences utilisateur](#13-préférences-utilisateur-appstorage)
- [14. Recettes pour faire évoluer l'application](#14-recettes-pour-faire-évoluer-lapplication)
  - [14.1 Ajouter un champ à une randonnée](#141-ajouter-un-champ-à-une-randonnée)
  - [14.2 Ajouter un filtre ou un tri à la liste](#142-ajouter-un-filtre-ou-un-tri-à-la-liste)
  - [14.3 Ajouter un style de carte](#143-ajouter-un-style-de-carte)
  - [14.4 Ajouter une page au PDF](#144-ajouter-une-page-au-pdf)
  - [14.5 Changer une cotation ou une couleur](#145-changer-une-cotation-ou-une-couleur)
  - [14.6 Modifier le rayon de regroupement des départs](#146-modifier-le-rayon-de-regroupement-des-départs)
  - [14.7 Ajuster le calcul du dénivelé](#147-ajuster-le-calcul-du-dénivelé)
  - [14.8 Ajouter un format d'export](#148-ajouter-un-format-dexport)
  - [14.9 Ajouter un type de temps](#149-ajouter-un-type-de-temps)
- [15. Build et distribution](#15-build-et-distribution)
- [16. Liste de contrôle avant livraison](#16-liste-de-contrôle-avant-livraison)
- [Annexe : glossaire](#annexe--glossaire)

## 1. Vue d'ensemble

WildHiki est une application macOS native, écrite en SwiftUI, qui sert de carnet personnel de randonnées. Chaque randonnée a une fiche contenant :

- des chiffres : distance, dénivelé positif et négatif, durée, cotation (échelle de difficulté du Club Alpin Suisse, CAS) ;
- un tracé GPX affiché sur une carte, et un profil d'altitude ;
- des photos et des vidéos ;
- des notes, la météo, les accompagnants et un indicateur « marmottes observées ».

Le diagramme des cas d'utilisation ci-dessous illustre les cas d'utilisation de l'application, décrites juste après.

```mermaid
flowchart LR
  U(["Randonneur"])
  SW["swisstopo"]
  PL["Plans"]

  subgraph WildHiki
    C1(["Créer ou modifier une randonnée<br/>(avec un GPX)"])
    C2(["Ajouter des photos et des vidéos"])
    C3(["Retrouver : chercher, filtrer, trier"])
    C4(["Consulter la fiche<br/>carte, profil, photos"])
    C5(["Voir la carte de toutes les randonnées"])
    C6(["Exporter une fiche en PDF"])
    C7(["Consulter le bilan"])
    C8(["Sauvegarder et restaurer"])
  end

  U --> C1
  U --> C2
  U --> C3
  U --> C4
  U --> C5
  U --> C6
  U --> C7
  U --> C8

  C4 --- SW
  C5 --- SW
  C6 --- SW
  C4 --- PL
```

| Cas d'utilisation | Vue | Fichiers principaux |
|---|---|---|
| Créer ou modifier une randonnée | Formulaire | `HikeFormView.swift`, `GPX.swift`, `Store.swift` |
| Ajouter des photos et des vidéos | Formulaire, fiche | `HikeFormView.swift`, `HikeDetailView.swift`, `Store.swift` |
| Retrouver une randonnée | Liste | `ContentView.swift` |
| Consulter la fiche | Fiche, grande carte, visionneuse | `HikeDetailView.swift`, `HikeMapSheet.swift`, `RouteMapView.swift`, `ElevationProfileView.swift`, `MediaViewer.swift` |
| Voir toutes les randonnées | Carte globale | `GlobalMapView.swift`, `TrackCache.swift` |
| Exporter en PDF | Sélecteur de photos, panneau d'enregistrement | `PDFPhotoPicker.swift`, `ContentView.swift`, `HikePDF.swift` |
| Consulter le bilan | Bilan | `StatsView.swift` |
| Sauvegarder et restaurer | Menu de sauvegarde | `ContentView.swift`, `Store.swift` |

L'interface est entièrement en français. L'application est destinée à un usage personnel. Elle n'est pas notarisée (voir la section 15).

## 2. Prérequis

| Élément | Valeur |
|---|---|
| Langage | Swift, SwiftUI |
| IDE | Xcode 26 ou plus récent (il contient le SDK macOS 26) |
| Plateforme | macOS uniquement |
| Version minimale de macOS | **macOS 26** : cible de déploiement du projet (*Target > General > Minimum Deployments*). Le choix est volontaire : `HoverSlider` utilise l'effet de verre (`glassEffect`), disponible à partir de macOS 26. Le projet utilise aussi `pointerStyle` (macOS 15) et d'autres API récentes. |
| Dépendances externes | Aucune bibliothèque tierce, uniquement des frameworks Apple. |
| Réseau | Nécessaire pour les tuiles swisstopo (cartes) et pour la carte du PDF. |

Frameworks Apple utilisés : `SwiftUI`, `Charts`, `AppKit`, `MapKit`, `CoreLocation`, `Combine`, `ImageIO`, `QuickLookThumbnailing`, `AVKit`, `UniformTypeIdentifiers`, `Foundation`, `Observation`.

L'application **n'est pas sandboxée** (la capacité *App Sandbox* est retirée dans *Signing & Capabilities*) : elle écrit directement dans `~/Documents/MesRandos/`. Au premier lancement, macOS demande donc l'autorisation d'accéder au dossier Documents. Sans sandbox, l'application ne peut pas être publiée sur le Mac App Store.

## 3. Organisation du projet

Les fichiers sont rangés dans trois groupes Xcode (`Model`, `Data`, `View`), le dernier contenant un sous-groupe `Components`. `WildHikiApp.swift`, `Assets.xcassets` et le fichier Info (`WildHiki-Info.plist`) restent à la racine.

```
WildHiki (projet Xcode, cible « WildHiki »)
├── WildHikiApp.swift
├── Assets.xcassets
├── WildHiki-Info.plist
├── Model/
│   ├── Hike.swift
│   ├── Cotation.swift
│   ├── GPX.swift
│   ├── Formatting.swift
│   └── Weather.swift
├── Data/
│   ├── Store.swift
│   ├── TrackCache.swift
│   └── HikePDF.swift
└── View/
    ├── ContentView.swift
    ├── HikeDetailView.swift
    ├── HikeFormView.swift
    ├── HikeMapSheet.swift
    ├── PDFPhotoPicker.swift
    ├── RouteMapView.swift
    ├── RouteMapStyle.swift
    ├── GlobalMapView.swift
    ├── ElevationProfileView.swift
    ├── MediaViewer.swift
    ├── MediaViewerModel.swift
    ├── StatsView.swift
    ├── HelpView.swift
    └── Components/
        ├── FormField.swift
        ├── HikeHeroHeader.swift
        ├── HikeRow.swift
        ├── HoverButtonStyle.swift
        ├── HoverHighlight.swift
        ├── HoverMenu.swift
        ├── HoverSegmentedControl.swift
        ├── HoverSlider.swift
        ├── PhotoTile.swift
        ├── StatChip.swift
        ├── StatTile.swift
        ├── ViewerIconButton.swift
        └── WeatherStyle.swift
```


| Fichier | Rôle |
|---|---|
| `WildHikiApp.swift` | Point d'entrée, scènes, menu Aide |
| `Assets.xcassets` | Icône (`AppIcon`) et couleur d'accentuation (`AccentColor`) |
| `WildHiki-Info.plist` | Réglages Info de l'application |
| `Model/Hike.swift` | `Hike`, extensions de fichiers médias |
| `Model/Cotation.swift` | Cotation CAS : niveaux et couleurs (SwiftUI et AppKit) |
| `Model/GPX.swift` | Lecture des GPX et calculs (distance, profil, dénivelés) |
| `Model/Formatting.swift` | Locale d'affichage, formatage des nombres, durées et dates |
| `Model/Weather.swift` | Déduction du temps depuis le texte libre, icônes, boutons rapides |
| `Data/Store.swift` | `HikeStore` : persistance, médias, sauvegardes, restauration |
| `Data/TrackCache.swift` | Cache mémoire des tracés de la carte globale |
| `Data/HikePDF.swift` | Génération du PDF (trois pages possibles) |
| `View/ContentView.swift` | Fenêtre principale : liste, filtres, détail, menus |
| `View/HikeDetailView.swift` | Fiche : infos, carte, profil, galerie ; `ThumbnailView` |
| `View/HikeFormView.swift` | Formulaire de création/édition ; composants annexes |
| `View/HikeMapSheet.swift` | Grande carte d'une randonnée (fenêtre dédiée, avec profil d'altitude) |
| `View/PDFPhotoPicker.swift` | Choix et ordre des photos de l'export PDF |
| `View/RouteMapView.swift` | Carte d'une randonnée (`RouteMapView`, `RouteAnnotation`) |
| `View/RouteMapStyle.swift` | Fonds de carte (styles, tuiles swisstopo), partagés par les deux cartes |
| `View/GlobalMapView.swift` | Carte globale (feuille) et son `MKMapView` |
| `View/ElevationProfileView.swift` | Graphique du profil d'altitude (Swift Charts) |
| `View/MediaViewer.swift` | Visionneuse plein écran photos/vidéos : affichage, barre du haut, raccourcis |
| `View/MediaViewerModel.swift` | État de la visionneuse (`@Observable`) : chargement, cache, zoom, infos |
| `View/StatsView.swift` | Bilan statistique (Swift Charts) |
| `View/HelpView.swift` | Fenêtre d'aide |
| `View/Components/` | Composants réutilisables : styles de survol (`Hover…`), `FormField`, `HikeHeroHeader`, `HikeRow`, `PhotoTile`, `StatChip`, `StatTile`, `ViewerIconButton`, `WeatherStyle` |

## 4. Architecture

### 4.1 Principe

L'application suit un MVVM léger, avec un seul objet d'état partagé et un modèle local pour la visionneuse :

- **Modèle** : la structure `Hike` (valeur, `Codable`).
- **Store** : `HikeStore`, `ObservableObject` annoté `@MainActor`. Il possède la liste `hikes`, écrit sur le disque et gère tous les fichiers (médias, GPX, sauvegardes). Il est créé une fois dans `WildHikiApp` et injecté avec `.environmentObject(...)`.
- **Vues** : des vues SwiftUI qui lisent le store avec `@EnvironmentObject var store: HikeStore` et gardent leur état d'interface dans des `@State` locaux.
- **Modèle de vue local** : `MediaViewerModel` (`@MainActor`, `@Observable`, framework `Observation`) porte l'état de la visionneuse : image affichée, lecteur vidéo, zoom, informations du fichier, cache et préchargement. `MediaViewer` le possède avec `@State`. Il est créé à chaque ouverture de la visionneuse, et `stop()` vide son cache à la fermeture.
- **Préférences** : `@AppStorage` (réglages utilisateur de l'application) mémorise le fond de carte (`mapStyle`), l'affichage des repères kilométriques (`showKm`), la taille des vignettes (`thumbSize`) et le tri des médias (`mediaSort`). La fiche et la grande carte partagent `mapStyle` et `showKm`.

```mermaid
flowchart LR
    %% Styles par couche
    classDef app fill:#1e293b,stroke:#0f172a,color:#ffffff,font-weight:bold
    classDef view fill:#eff6ff,stroke:#3b82f6,color:#1e3a8a
    classDef subview fill:#f8fafc,stroke:#94a3b8,color:#334155
    classDef data fill:#ecfdf5,stroke:#10b981,color:#065f46
    classDef service fill:#fffbeb,stroke:#f59e0b,color:#78350f


    %% Point d'entrée
    App["WildHikiApp<br/>point d'entrée"]:::app


    %% Vues principales
    subgraph Vues_Principales ["Vues principales"]
        Content["ContentView<br/>liste, filtres, sauvegardes"]:::view
        Help["HelpView<br/>aide intégrée"]:::view
        Detail["HikeDetailView<br/>fiche d'une randonnée"]:::view
        Form["HikeFormView<br/>création et modification"]:::view
        Stats["StatsView<br/>bilan"]:::view
        GMap["GlobalMapSheet<br/>carte de toutes les randonnées"]:::view
        Picker["PDFPhotoPicker<br/>choix des photos du PDF"]:::view
    end


    %% Sous-vues et modales
    subgraph Composants ["Sous-vues et modales"]
        Row["HikeRow<br/>ligne de la liste"]:::subview
        MapSheet["HikeMapSheet<br/>grande carte de la fiche"]:::subview
        RMap["RouteMapView<br/>carte MapKit du tracé"]:::subview
        Profile["ElevationProfileView<br/>profil d'altitude"]:::subview
        Viewer["MediaViewer<br/>visionneuse photos et vidéos"]:::subview
        VModel["MediaViewerModel<br/>état de la visionneuse"]:::subview
        GMapView["GlobalMapView<br/>tracés et départs"]:::subview
    end


    %% Données et services
    subgraph Data_Services ["Données et services"]
        Store[("HikeStore<br/>données, sauvegardes, médias")]:::data
        Disk[("~/Documents/MesRandos<br/>randos.json, Medias, GPX, Sauvegardes")]:::data
        GPX["GPXLoader<br/>lecture des GPX, profil, dénivelés"]:::service
        PDF["HikePDF<br/>export PDF A4"]:::service
        Cache["TrackCache<br/>tracés simplifiés"]:::service
    end


    %% Point d'entrée
    App -->|environmentObject| Store
    App --> Content
    App --> Help


    %% Navigation depuis ContentView
    Content --> Row
    Content --> Detail
    Content --> Form
    Content --> Stats
    Content --> GMap
    Content <-->|photos choisies| Picker
    Content -->|exportPDF| PDF
    Picker -->|sélection par défaut| PDF


    %% Composants internes
    Detail --> RMap
    Detail --> Profile
    Detail --> MapSheet
    Detail --> Viewer
    MapSheet --> RMap
    MapSheet --> Profile
    Viewer --> VModel
    GMap --> GMapView
    GMapView --> Cache
    Cache --> GPX


    %% Interactions dynamiques
    Profile -.->|hover| Detail
    Detail -.->|highlight| RMap


    %% Données et services
    Store --> Disk
    Store --> GPX
    Detail --> GPX
    Form --> GPX
    PDF --> Store
    PDF --> GPX
```

*Légende : bleu = vues principales, gris = sous-vues et modales, vert = données, orange = services. Les flèches pleines indiquent qui utilise qui ; les flèches en pointillés indiquent les interactions au survol.*

### 4.2 Flux de données

- La source de vérité est `store.hikes`. Chaque modification (ajout, mise à jour, suppression) assigne ce tableau, et un `didSet` appelle `save()` qui réécrit `randos.json` en entier.
- Les vues ne modifient jamais le fichier directement. `ContentView` modifie le tableau directement (`store.hikes[i] = …`, `store.hikes.append(…)`), tandis que `HikeDetailView` utilise `store.update(_:)` et `ContentView` utilise `store.delete(_:trashFiles:)` pour la suppression.
- Le formulaire travaille sur une **copie** de la randonnée (`@State var hike`) et renvoie le résultat par la closure `onSave`. Annuler ne modifie donc jamais le store, et ne touche aux fichiers médias que pour retirer ceux qui ont été ajoutés pendant la session (voir 7.4).
- La fiche reçoit la randonnée en paramètre (`let hike`). `ContentView` la retrouve par son identifiant à chaque rendu et lui attache `.id(hike.id)`, ce qui assure sa mise à jour ou sa reconstruction dès que la sélection ou le store change.
- Le tracé est lu **une seule fois** par la fiche (`loadRoute()`, en tâche détachée). Les trois résultats (`route`, `profile`, `kmMarks`) sont passés en paramètres à `RouteMapView`, à `ElevationProfileView` et à `HikeMapSheet`, qui ne relisent donc pas le GPX.
- `hoverPoint` relie le profil et la carte : le point survolé dans le profil est transmis à `RouteMapView` (`highlight`). Dans `HikeMapSheet`, la carte renvoie aussi le point survolé (`onHover`), de sorte que la liaison fonctionne dans les deux sens.

### 4.3 Exemple de flux : export PDF

1. Le bouton « Exporter en PDF » de la barre d'outils appelle `startPDF(_:)` dans `ContentView`.
2. Si la randonnée n'a aucune photo (`HikePDF.photoCandidates`), l'export passe directement à l'étape 5 avec une liste vide.
3. Sinon, `pdfHike` ouvre la feuille `PDFPhotoPicker`, initialisée avec la sélection par défaut (`HikePDF.defaultPhotos`).
4. L'utilisateur choisit et ordonne jusqu'à 6 photos, puis valide : la closure `onExport` renvoie la liste choisie à `ContentView`, qui attend 300 ms (le temps que la feuille se ferme) avant de continuer.
5. `exportPDF(_:photos:)` ouvre le panneau d'enregistrement, puis appelle `HikePDF.export(hike:store:to:photos:)`. `HikePDF.export` renvoie un `PDFExportOutcome` (erreur éventuelle et liste de réserves). En cas de réussite, le fichier est révélé dans le Finder ; s'il y a des réserves (carte absente, par exemple), une alerte « PDF créé, avec une réserve » les détaille.
6. `isExportingPDF` désactive le bouton pendant la génération.

## 5. Modèle de données

### 5.1 La structure `Hike`

| Champ | Type | Rôle |
|---|---|---|
| `id` | `UUID` | Identifiant unique, utilisé partout (sélection, clés). |
| `date` | `Date` | Date de la randonnée. |
| `name` | `String` | Nom / sommet. Obligatoire dans le formulaire. |
| `canton` | `String` | Un ou plusieurs cantons séparés par « / » (cantons les découpe). Les segments vides sont ignorés à l'affichage (liste, en-tête de la fiche, PDF) : un canton vide n'affiche plus de séparateur orphelin. |
| `start`, `end` | `String` | Coordonnées au format (lat, lon), 6 décimales, point décimal, telles que produites par `coordText`. La lecture, commune à la fiche et à la carte globale (`coordinate(from:)`), accepte aussi lat, lon sans parenthèses et la virgule décimale (46,330880, 7,290696). Si `start` et `end` sont égaux, la fiche affiche « Départ et arrivée ». Si les deux sont vides, ni la fiche ni le PDF n'affichent de ligne de coordonnées. |
| `difficulty` | `String` | Cotation CAS, valeur de `Cotation.all` (ex. `T3/T4`). |
| `distanceKm` | `Double` | Distance en km. |
| `ascent`, `descent` | `Double` | Dénivelés en mètres. |
| `durationMinutes` | `Int` | Durée totale en minutes. |
| `weather` | `String` | Texte libre, enregistré tel quel dans `randos.json`. `weatherKind` en déduit un type de temps (`Weather`) par mots-clés (orage, neige, pluie, brouillard, nuage, soleil), `weatherIcon` en donne le symbole et `weatherColor` (défini dans `View/Components/WeatherStyle.swift`) la couleur : violet pour l'orage, turquoise pour la neige, bleu pour la pluie, orange pour le soleil (y compris « soleil et nuages »), gris pour les nuages et le brouillard. |
| `companions` | `String` | « seul » par défaut, sinon texte libre. |
| `gpxFile` | `String` | **Nom** du fichier dans `GPX/` (pas un chemin). Vide si aucun. |
| `photoFolder` | `String` | **Nom** du sous-dossier dans `Medias/`. Vide : nom proposé calculé par `Hike.suggestedFolder`. |
| `topoSource` | `String` | Lien ou référence texte. |
| `remark` | `String` | Remarque. Les puces sont des « • ». |
| `isPlanned` | `Bool` | Randonnée prévue (pas encore faite). |
| `coverFile` | `String` | Nom du fichier image de couverture. Vide : première image par ordre de nom. |
| `marmots` | `Bool` | Marmottes observées. |

Propriétés calculées utiles : `durationText`, `cantons`, `topLevel` (niveau numérique le plus élevé de la cotation : `T3/T4` donne 4), `weatherKind` et `weatherIcon` (dans `Hike.swift`), `weatherColor` (dans `WeatherStyle.swift`), `distanceText`, `ascentText` et `descentText` (dans `Formatting.swift`, avec 2 décimales au plus pour la distance et 1 pour les dénivelés).

### 5.2 Évolution du schéma

`Hike` implémente `init(from:)` à la main avec `decodeIfPresent(...) ?? valeurParDéfaut` pour **chaque** champ. Conséquence : ajouter un champ ne casse jamais la lecture d'un ancien `randos.json` ; il reçoit simplement sa valeur par défaut. C'est la règle à respecter pour toute évolution (voir la recette 14.1).

### 5.3 Constantes (`Hike.swift`) et formatage (`Formatting.swift`)

Dans `Hike.swift` :

- `videoExtensions` (`mp4`, `mov`, `m4v`) et `imageExtensions` (`jpg`, `jpeg`, `png`, `heic`, `heif`, `gif`, `tiff`, `webp`) : extensions de fichiers reconnues comme médias. Elles sont déclarées `nonisolated` pour pouvoir être lues hors du thread principal.

Dans `Formatting.swift` :

- `appLocale` : objet `Locale` qui fixe le format des dates, des nombres et des noms de mois à l'écran. Il est construit à partir de la première langue des réglages du Mac (`Locale.preferredLanguages.first`), avec le français de Suisse (`fr_CH`) en repli. Il est appliqué à toutes les vues dans `WildHikiApp.swift` (`.environment(\.locale, appLocale)`) et passé explicitement aux formatages faits en code (`.formatted(… .locale(appLocale))`). Il n'affecte que l'affichage : les données de `randos.json` sont écrites dans un format neutre (point décimal, dates ISO 8601).
- `numberText(_:maxDecimals:)` : nombre formaté avec `appLocale`, avec au plus N décimales (distances, dénivelés, bilan). Exceptions : la saisie dans `HikeFormView.swift` (`DecimalField.format` pour la distance et les dénivelés, et les champs heures et minutes), qui supprime les séparateurs de milliers.
- `durationString(_:)` (forme « 10 h 05 min »), `Date.longText` (« Mardi 18 août 2026 », avec majuscule initiale), `Date.shortText`, `Date.timeText`, `Date.shortDateTimeText`, `Date.monthShortText` (mois abrégé, utilisé par l'axe du bilan dans `StatsView.swift`) : formatage d'affichage, qui suit `appLocale`.
- `metersText(_:)` (altitude arrondie à l'entier) et `coordText(_:)` (`(lat, lon)`, 6 décimales, point décimal).
- `coordinate(from:)` : lecture unique des coordonnées saisies ou importées. Les parenthèses sont facultatives, les séparateurs peuvent être un espace, un point-virgule ou une virgule, et la virgule décimale est acceptée. Chaque nombre doit avoir une partie décimale, la latitude est limitée à 90 et la longitude à 180. Renvoie nil sinon. Utilisée par `HikeDetailView` et `GlobalMapSheet` : ne pas réintroduire de lecture locale.
- `posixFormatter(_:)`, `Date.fileDayText` (`yyyy-MM-dd`) et `Date.fileStampText` (`yyyy-MM-dd-HHmmss`) : noms de dossiers et de sauvegardes, lecture des dates EXIF. Ils utilisent la locale neutre `en_US_POSIX`, donc la langue du Mac n'a aucune influence. Ne jamais les remplacer par un formateur qui suit `appLocale` : le lien avec les anciens dossiers et sauvegardes serait coupé.

### 5.4 Cotation et couleurs (`Cotation.swift`)

L'énumération `Cotation` centralise la liste des cotations CAS, le calcul du niveau et les couleurs :

- `Cotation.all` : liste ordonnée des cotations proposées (`T1`, `T1/T2`, … `T6`).
- `Cotation.basic` : niveaux simples (T1 à T6), déduits de `Cotation.all` sans les cotations composées. Utilisés par le filtre de difficulté (`ContentView.swift`) et la répartition du bilan (`StatsView.swift`).
- `Cotation.level(_:)` : dernier chiffre de la cotation (ex. `T3/T4` → `4`), `1` si la cotation est illisible.
- `Cotation.color(for:)` et `Cotation.textColor(for:)` : couleurs SwiftUI à partir d'une cotation ; les variantes `forLevel:` partent d'un niveau.
- `Cotation.nsColor(forLevel:)` : couleur AppKit.
- Couleurs : **jaune** (`(0.98, 0.80, 0.10)`) pour T1 (texte noir à 80 % d'opacité), **rouge** (`(0.88, 0.15, 0.15)`) pour T2 et T3 (texte blanc), **bleu** (`(0.10, 0.35, 0.80)`) pour T4 et plus (texte blanc).
- La couleur du tracé sur les cartes (fiche, grande carte, carte du PDF) est celle du niveau le plus élevé de la randonnée : `Cotation.nsColor(forLevel: hike.topLevel)`.

## 6. Données sur disque

Racine : `~/Documents/MesRandos/`

```
MesRandos/
├── randos.json                        Liste des randonnées (JSON, dates ISO 8601, clés triées)
├── GPX/                               Fichiers GPX importés (copiés, jamais déplacés)
├── Medias/
│ └── <nom du dossier photos>/         Photos et vidéos d'une randonnée
├── Sauvegardes/
│ ├── randos-AAAA-MM-JJ.json           Copie automatique quotidienne (14 conservées)
│ └── randos-AAAA-MM-JJ-HHmmss.json    Copie manuelle (jamais supprimée automatiquement)
├── randos.avant-restauration-….json   État précédent, gardé avant une restauration (sauvegarde ou zip)
└── randos.corrompu-….json             Fichier illisible, gardé avant une réparation
```

**Points importants :**

- Les sauvegardes JSON ne contiennent **que la liste** des randonnées. Les photos, vidéos et GPX ne sont sauvegardés que par l'export zip complet.
- Les fichiers médias ne sont reliés à une randonnée que par le **nom** du dossier (`photoFolder`). Renommer un dossier à la main dans le Finder sans mettre à jour la fiche coupe le lien.
- Un fichier GPX ou un dossier de médias peut être partagé par plusieurs randonnées. À la suppression avec option « corbeille », ils ne sont mis à la corbeille que s'ils ne sont utilisés par aucune autre fiche.
- Le nom proposé pour un dossier de médias est `AAAA-MM-JJ - Nom de la randonnée` (`Hike.suggestedFolder`). La reconstitution depuis les fichiers (voir 7.3) s'appuie sur ce préfixe de date pour retrouver la date et le nom.
- Les caractères « / » et « : », qui ne peuvent pas figurer dans un nom de dossier, sont neutralisés par `Hike.suggestedFolder` et à la saisie dans le formulaire.
- L'export zip complet compresse **tout** le dossier `MesRandos` : `randos.json`, `GPX/`, `Medias/`, mais aussi `Sauvegardes/` et les éventuelles copies `avant-restauration` et `corrompu`.
- Les PDF ne sont pas enregistrés dans `MesRandos` : l'utilisateur choisit leur emplacement à chaque export.

Les noms des fichiers de sauvegarde, d'avant-restauration et de copie corrompue sont produits par `Date.fileDayText` et `Date.fileStampText` (voir 5.3) : ne pas changer leur format.

**Données en dehors de `MesRandos`**

Les préférences d'affichage ne sont pas dans le dossier de données mais dans les réglages de l'application (`UserDefaults`, via `@AppStorage`) : fond de carte (`mapStyle`), affichage des repères kilométriques (`showKm`), taille des vignettes (`thumbSize`) et tri des médias (`mediaSort`). Elles ne sont donc ni sauvegardées ni restaurées avec le zip, et repartent aux valeurs par défaut sur un autre Mac.

## 7. Le store : `HikeStore` (`Store.swift`)

### 7.1 État publié

| Propriété | Rôle |
|---|---|
| `hikes: [Hike]` | La liste. Son `didSet` appelle `save()`. |
| `recovery: RecoveryIssue?` | Non nil quand `randos.json` est illisible : déclenche l'alerte de réparation dans `ContentView`. |
| `savingBlocked` (lecture seule) | `true` tant que les données n'ont pas pu être chargées : **aucune écriture** n'a lieu, pour ne jamais écraser un fichier abîmé. |
| `snapshots: [SnapshotInfo]` | Sauvegardes JSON valides, pour le menu de restauration. |

Le store expose aussi les chemins du dossier de données : `root` (`~/Documents/MesRandos`), `mediaRoot` (`Medias/`), `gpxRoot` (`GPX/`) et `snapshotRoot` (`Sauvegardes/`). Le nom « MesRandos » est un nom historique conservé volontairement : le changer ferait perdre l'accès aux données existantes.

Types définis dans `Store.swift` :

| Type | Rôle |
|---|---|
| `MediaSort` | Tri des médias de la fiche : `name` ou `date` (libellés « Nom » et « Date de prise de vue »). |
| `RecoveryIssue` | Date et nombre de randonnées de la dernière sauvegarde valide, affichés dans l'alerte de récupération. |
| `SnapshotInfo` | Une sauvegarde JSON valide (URL, libellé, nombre de randonnées). |
| `ZipRestorePlan` | Résultat de l'analyse d'un zip : dossier temporaire, randonnées trouvées, nombre de dossiers de médias et de GPX. |
| `RestoreError` | Erreur de restauration avec un message lisible. |
| `GPXInfo` | Fichier GPX analysé (nom, tracé, date), utilisé par la reconstitution. |

### 7.2 Initialisation

1. Crée `Medias/`, `GPX/` et `Sauvegardes/` s'ils n'existent pas.
2. `load()` : si `randos.json` n'existe pas, démarre à vide (premier lancement). S'il existe mais ne se décode pas, passe en `savingBlocked` et lève l'alerte de récupération. Quand la lecture réussit, l'affectation de `hikes` déclenche le `didSet` : le fichier est donc réécrit aussitôt, au format courant.
3. Si le chargement a réussi, `dailySnapshot()` copie le fichier vers `randos-AAAA-MM-JJ.json` (une fois par jour) et supprime les copies automatiques au-delà des 14 plus récentes.
4. `refreshSnapshots()` relit le dossier `Sauvegardes/` pour remplir `snapshots`.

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
| `gpxURL(for:)` | URL du fichier GPX de la randonnée, ou `nil` s'il n'existe pas. |
| `importGPX(_:)` | Copie dans `GPX/` et renvoie le nom du fichier, ou `nil` si la copie échoue. Un fichier déjà dans `GPX/`, ou identique à un GPX du même nom, est réutilisé ; un GPX différent de même nom reçoit un numéro. |
| `restoreSnapshot(_:)` | Restaure une sauvegarde JSON ; garde l'état précédent dans `randos.avant-restauration-….json`. |
| `restoreLatestSnapshot()` | Idem avec la dernière sauvegarde valide non vide, depuis l'alerte de récupération (conserve le fichier corrompu sous `randos.corrompu-….json`). |
| `captureDate(of:)` (statique, `nonisolated`) | Date de prise de vue d'une image (EXIF `DateTimeOriginal`), sinon dates du fichier (`creationDate` puis `contentModificationDate`), ou `.distantPast`. Pour une vidéo, seules les dates du fichier sont utilisées. |
| `snapshotNow()` | Sauvegarde manuelle horodatée (`yyyy-MM-dd-HHmmss`) ; refuse si `savingBlocked`. Renvoie le message récapitulatif à afficher. |
| `reconstructFromFiles()` (asynchrone) | Garde d'abord une copie `randos.corrompu-….json`, puis reconstruit une liste à partir de `Medias/` (analyse du préfixe `yyyy-MM-dd`) et associe les `GPX/` de même date. Les GPX restants créent chacun une fiche, marquée « prévue » si leur date est dans le futur. La lecture des GPX se fait hors du thread principal. Les valeurs non déductibles (météo, canton, remarques…) restent à leurs défauts, et la cotation à `T2`. |
| `prepareZipRestore(_:)`, `applyZipRestore(_:)`, `discardZipRestore(_:)` | Restauration depuis un zip complet en deux temps. `prepareZipRestore` (asynchrone) décompresse avec `/usr/bin/ditto` dans un dossier temporaire `WildHiki-restore-<UUID>` et cherche `randos.json` à la racine ou dans un sous-dossier (en ignorant `__MACOSX`). Après confirmation de l'utilisateur, `applyZipRestore` garde l'ancienne liste dans `randos.avant-restauration-….json`, **remplace** la liste des randonnées par celle du zip et **fusionne** les fichiers : `mergeFolder` ajoute les médias et GPX manquants sans jamais écraser un fichier existant. `discardZipRestore` supprime le dossier temporaire. |
| `makeZip(of:to:)` (statique, `nonisolated`) | Crée le zip de sauvegarde complète du dossier `MesRandos` via `NSFileCoordinator` (option `.forUploading`). |
| `refreshSnapshots()` | Relit `Sauvegardes/` et met à jour `snapshots` (seules les sauvegardes valides sont gardées). |
| `showRecoveryAlert()` | Prépare l'alerte de récupération avec la dernière sauvegarde valide non vide ; appelée au chargement raté et par le bouton « Réparer… » de la bannière. |

### 7.4 Règles de sécurité des données

- Aucune restauration n'écrase l'ancien état sans en garder une copie.
- Les photos, vidéos et GPX de l'utilisateur vont toujours à la **Corbeille** (`trashItem`), jamais à la suppression définitive. Le code ne supprime définitivement que des fichiers techniques : les copies automatiques de `randos.json` au-delà des 14 plus récentes, le dossier temporaire d'une restauration par zip, et le zip qu'un export remplace après confirmation dans le panneau d'enregistrement.
- Dans le formulaire, retirer un fichier qui existait déjà le **marque** seulement (`toTrash`) : il disparaît de la grille, mais n'est mis à la Corbeille qu'à **Enregistrer**. **Annuler** le laisse intact. Un fichier ajouté *pendant la session* du formulaire est, lui, mis à la Corbeille aussitôt s'il est retiré, et tous ceux qui restent le sont si on annule.

## 8. Vues et composants

### 8.1 `WildHikiApp.swift`

Point d'entrée `@main` de l'application. Il déclare deux scènes et un menu.

- **Store** : `@StateObject private var store = HikeStore()` crée l'unique instance du store, qui vit aussi longtemps que l'application.
- **Fenêtre principale** : un `WindowGroup` affiche `ContentView`, avec quatre modificateurs :
  - `.environmentObject(store)` rend le store accessible à toutes les vues ;
  - `.tint(HoverTheme.color)` applique la couleur d'accentuation de l'application (`AccentColor`, dans `Assets.xcassets`) à toutes les vues ;
  - `.environment(\.locale, appLocale)` applique la locale d'affichage (voir 5.3) ;
  - `.frame(minWidth: 900, minHeight: 600)` fixe la taille minimale de la fenêtre.
- **Menu Aide** : un `.commands { CommandGroup(replacing: .help) { … } }` attaché au `WindowGroup` remplace le contenu du menu Aide par un seul bouton « Aide pour WildHiki », avec le raccourci ⌘?. Il ouvre la fenêtre d'aide avec `openWindow(id: "aide")`, grâce à `@Environment(\.openWindow)`.
- **Fenêtre d'aide** : une scène `Window("Aide pour WildHiki", id: "aide") { HelpView() }`, de taille par défaut 860 × 620. L'identifiant `"aide"` doit rester identique dans le bouton et dans la scène. `HelpView` ne reçoit ni le store ni la locale, car son contenu est statique.
- **Fenêtre unique** : `Window` (et non `WindowGroup`) garantit qu'il n'existe qu'une seule fenêtre d'aide : un nouvel appel à `openWindow` la ramène au premier plan.

Pour ajouter un autre menu ou un raccourci global, compléter ce bloc `.commands`. Les raccourcis propres à la fenêtre principale (⌘N, ⌘F, ⌘E, ⌘⌫) ne sont pas ici : ils sont définis dans `ContentView.swift`, dans la propriété `shortcuts`.

### 8.2 `ContentView.swift`

**Fenêtre principale** : `NavigationSplitView` (liste à gauche, fiche à droite). La colonne de la liste a une largeur fixe de 340 pt (.`navigationSplitViewColumnWidth(340)`).

Types définis dans le fichier : `SortOption` (tris : date décroissante ou croissante, distance, dénivelé, durée, nom), `StatusFilter` (toutes, faites, prévues) et `HikeGroup` (une section de la liste).

La **barre latérale** empile, de haut en bas :

- une bannière orange (`lockBanner`) quand `store.savingBlocked` est vrai, avec un bouton « Réparer… » qui rouvre l'alerte de récupération ;
- la barre de filtres (`filterBar`) : menu « Trier et filtrer », compteur « affichées / total », bouton du bilan et menu des sauvegardes ;
- le sélecteur de statut (`statusPicker`) ;
- la recherche (`searchRow`) et le bouton de la carte globale ;
- la liste, avec un message (`ContentUnavailableView`) quand elle est vide ou qu'aucun résultat ne correspond.

Logique de la liste :

1. `filtered` applique `matches(_:)` : recherche texte (nom ou canton), statut, difficulté (une cotation `T3/T4` correspond à `T3` et à `T4`), canton.
2. `groups` construit les sections : « Prévues » (tri par date croissante) en premier, puis une section par année si le tri est par date, sinon une section unique « Triées par … ». `sorted(_:)` applique le tri choisi.
3. La sélection est un `Hike.ID?` ; le détail est retrouvé par `store.hikes.first(where:)`.
4. **Navigation au clavier** : la liste est focusable (`listFocused`) ; `onMoveCommand` appelle `moveSelection(by:)` avec les flèches haut et bas, et la liste défile jusqu'à la ligne sélectionnée.
5. **Sélection depuis ailleurs** : pour sélectionner une randonnée depuis la carte globale ou juste après une création, on appelle `select(_:)` et non `selection = …`. Si la randonnée n'est pas dans `filtered`, `select(_:)` appelle `clearFilters()` (recherche, statut, difficulté, canton) pour que la fiche ouverte soit toujours visible dans la liste. Tout nouveau filtre doit être ajouté à `clearFilters()`.

Fiche : `detailView` affiche `HikeDetailView` (avec `.id(hike.id)`) et une barre d'outils : Modifier, Exporter en PDF (désactivé pendant la génération, `isExportingPDF`) et Supprimer. Sans sélection, un `ContentUnavailableView` l'indique.

Éléments transversaux :

- **Raccourcis** : boutons invisibles dans `shortcuts` (⌘N, ⌘F, ⌘E, ⌘⌫). Les raccourcis d'édition et de suppression sont ignorés si un formulaire est ouvert ; la suppression est aussi ignorée quand la recherche a le focus.
- **Feuilles** : `editing` (formulaire), `showStats`, `showMap` (carte globale) et `pdfHike` (sélecteur de photos du PDF, voir 8.9).
- **Alertes** : récupération de données (`store.recovery`), messages d'information (`backupMessage`), confirmation de suppression, de restauration depuis une sauvegarde et depuis un zip.
- **Menu sauvegardes** (icône disque) : appelle les méthodes du store, plus « Ouvrir le dossier des données ».
- **Actions** : `delete`, `moveSelection`, `chooseZipForRestore`, `startPDF`, `exportPDF(_:photos:)` et `exportBackup`.
- Chaque ligne de la liste est une `HikeRow` (voir 8.10). `CoverView`, définie dans le même fichier, affiche la vignette via `store.coverURL(for:)` et superpose la pastille de cotation. `exportPDF` reçoit un `PDFExportOutcome` : une erreur s'affiche telle quelle, et des réserves (carte absente, par exemple) s'affichent dans `backupMessage` sous « PDF créé, avec une réserve ».

### 8.3 `HikeFormView.swift`

Formulaire en feuille de 560 × 720, découpé en sept cartes : GPX, Itinéraire, Effort, Conditions, Animaux, Photos et sources, Remarque.

- **Suggestion GPX** : `.task(id: hike.gpxFile)` charge le GPX en arrière-plan ; si ses valeurs diffèrent de celles saisies (`suggestionDiffers`), un encadré propose **Appliquer** (`applySuggestion`). Le dénivelé n'est repris que si le GPX contient des altitudes (`!s.profile.isEmpty`), et la durée uniquement si le GPX contient des horodatages. Le choix du fichier passe par `store.importGPX(_:)`. Si la copie échoue, l'état `gpxNotice` affiche un message orange dans la carte GPX et le fichier de la randonnée n'est pas modifié. Quand le GPX contient une durée, un texte précise qu'elle inclut les pauses.
- **Avertissements** : `warnings` signale durée ou distance à zéro et date future pour une randonnée non « prévue » ; l'alerte permet d'enregistrer quand même.
- **Conditions** : propose des boutons météo (`Weather.chips`, défini dans `Weather.swift`) qui ajoutent le mot séparé par « / ». Si des accompagnants existent déjà dans l'historique (`!companionSuggestions.isEmpty`), affiche les 6 plus fréquents. L'interrupteur **Marmottes** est affiché dans tous les cas, indépendamment de l'historique des accompagnants.
- **Itinéraire** : sommet, date (`DateField`), statut (sélecteur Faite / Prévue), canton, départ et arrivée au format `lat`, `lon` (parenthèses facultatives, point ou virgule décimale).
- **Nom de la randonnée** : « / » et « : » ne peuvent pas figurer dans un nom de dossier. Ils sont neutralisés à la saisie (comme dans `Hike.suggestedFolder`), et un message informatif en avertit l'utilisateur dans le formulaire.
- **Effort** : un bouton de cotation ouvre un popover avec la liste `Cotation.all` ; quatre tuiles `EditTile` saisissent distance, durée (heures et minutes), dénivelé + et dénivelé −. Un point ou une virgule fonctionnent.
- **Animaux** : un sélecteur « Observées / Non vues » pour les marmottes, toujours affiché.
- **Médias** : `mediaZone` (zone de dépôt acceptant fichiers et dossiers via `dropDestination(for: URL.self)`, bouton *Ajouter…*), vignettes `FormMediaThumb` (84 × 84), croix de retrait, étoile de couverture. L'ajout passe entièrement par `store.importMedia(_:into:)` : c'est lui qui ouvre les dossiers, ne garde que les photos et vidéos, et renomme les fichiers dont le nom existe déjà (`IMG_0001 2.jpg`). Le formulaire ne fait aucun tri lui-même ; si rien n'a été copié, il affiche « Aucune photo ou vidéo n'a été ajoutée ». L'état `addedURLs` mémorise les fichiers réellement copiés pendant la session, tels que les renvoie `importMedia` (noms numérotés compris) : annuler le formulaire retire exactement ceux-là. Retirer un fichier passe par `requestRemove` : un fichier ajouté pendant la session (présent dans `addedURLs`) part aussitôt à la Corbeille (`removeNow`) ; un fichier qui existait déjà est mémorisé dans `toTrash`, filtré de la grille par `refreshMedia`, signalé par un message orange, et n'est mis à la Corbeille que dans `save()`. Le dossier est fixé au premier ajout (nom proposé calculé à ce moment-là).
- **Composants annexes** : `DecimalField` (accepte point ou virgule), `EditTile`, `DateField` (calendrier graphique en popover) et `FormMediaThumb`, une miniature de 320 pixels au plus, générée avec ImageIO, dont la taille est paramétrable et qui est réutilisée par `PDFPhotoPicker`. Le style de champ `.formField()` vient des composants (voir 8.10).
- **Boutons** : « Annuler » met à la corbeille les fichiers ajoutés pendant la session ; « Enregistrer » est désactivé tant que le nom est vide.
- **Remarque** : `continueBullet` gère les listes à puces (« - » + espace devient « • », Entrée prolonge la liste, Entrée sur une puce vide la termine).
- Les couleurs de cotation viennent de `Cotation.swift` (voir 5.4).

### 8.4 `HikeDetailView.swift`

Fiche en lecture, dans un `ScrollView`. De haut en bas : en-tête `HikeHeroHeader` (avec le bouton *Marquer comme faite* si la sortie est prévue, qui passe `isPlanned` à faux par `store.update`), grille d'infos à gauche et, à droite, la carte (340 × 280) et la remarque, puis le profil d'altitude, puis la galerie.

- Le GPX est chargé en tâche détachée dans `loadRoute()` (`.task(id: hike.gpxFile)`) ; il alimente la carte, le profil, les repères kilométriques et la grande carte. Sans tracé, la zone de la carte affiche un message (« Aucun fichier GPX », « Introuvable : … » ou l'erreur de lecture).
- L'état `hoverPoint` relie le profil et la carte : le point survolé dans le profil est transmis à `RouteMapView` (`highlight`).
- **Infos** : deux colonnes de `StatTile` (distance, durée, dénivelé +, dénivelé −), puis une carte avec météo (icône colorée par `weatherColor`), accompagnants, marmottes (badge), départ et arrivée, et topo. Pour les coordonnées, `coordinate(from:)` (`Formatting.swift`, voir 5.3) reconnaît (`lat`, `lon`) avec ou sans parenthèses, en point ou en virgule décimale. Si le départ et l'arrivée sont tous deux vides, les lignes de coordonnées ne sont pas affichées ; un bouton « Afficher dans Plans » (`openInMaps`) et un bouton copier (`copyButton`, avec le retour « Copié » pendant 1,5 s) sont proposés. Le topo est un lien (`Link`) quand il commence par `http`, avec un bouton copier ; sinon, c'est du texte. Le nom du fichier GPX s'affiche sous la carte.
- **Carte** : `RouteMapView` avec la couleur de la cotation (`lineColor`), un sélecteur de fond de carte en haut à gauche, et cinq boutons ronds en haut à droite : **agrandir** (ouvre `HikeMapSheet`, voir 8.8), recentrer, repères km (préférence `showKm`), départ dans Plans, itinéraire à pied jusqu'au départ. La mention « © swisstopo » apparaît quand le style n'est pas « Plan ».
- **Galerie** : boutons *Ajouter…*, *Ouvrir le dossier* et *Recharger* ; sélecteur de tri (`mediaSort`, par date par défaut) ; curseur de taille des vignettes (`thumbSize`, de 90 à 240) ; grille de `PhotoTile`.
- `reload()` recharge les fichiers à l'apparition, au changement de tri et quand la randonnée change (`.onChange(of: hike)`). La liste triée par nom s'affiche tout de suite. Avec le tri par date, `reload()` lance en arrière-plan `store.sortedByDate(_:)`, car la lecture des dates EXIF est lente avec beaucoup de photos. La tâche est mémorisée dans `reloadTask` et annulée à chaque nouveau rechargement, pour qu'un résultat périmé n'écrase pas le bon. Si la grille affichée contient déjà des fichiers de la nouvelle liste, elle est gardée telle quelle pendant le calcul, et n'est remplacée que si l'ordre diffère : fermer la visionneuse ne réordonne donc pas la grille. `autoCover` mémorise la couverture automatique (premier fichier par ordre de nom) pour afficher l'étoile.
- Glisser-déposer de fichiers sur la fiche : `importMedia` (dossiers ouverts, photos et vidéos seulement, doublons renumérotés) puis `reload`. Le bouton *Ajouter…* fait de même.
- Clic sur une vignette : ouverture de `MediaViewer` en feuille (`viewerIndex`), avec rechargement à la fermeture. La visionneuse reçoit deux fonctions : `isCover` (le fichier est-il la couverture ?) et `onToggleCover` (définit ou retire la couverture).
- Clic droit sur une vignette : définir ou retirer la couverture (pour les images), mettre à la corbeille (`FileManager.default.trashItem`, en réinitialisant `coverFile` si c'était la couverture).
- `ThumbnailView` (définie dans ce fichier) génère des vignettes de 480 pixels avec `QLThumbnailGenerator` (photos et vidéos, avec icône de lecture pour les vidéos). Elle remet `image` à `nil` chaque fois que l'URL change, pour ne jamais afficher la miniature d'un autre fichier. Elle sert à la bande de miniatures de `MediaViewer` et à la vignette de `CoverView`. La grille de la galerie utilise `PhotoTile` (voir 8.10).

### 8.5 `GlobalMapView.swift`

Carte globale : `GlobalMapSheet` (la feuille SwiftUI de 1100 × 680 : en-tête, carte, carte de sélection, légende) et `GlobalMapView` (`NSViewRepresentable` autour de `MKMapView`). Types de données : `HikeLine` (un tracé), `StartCluster` (un point de départ regroupé), `HikePolyline` (une `MKPolyline` qui porte le niveau, l'état « prévue » et l'identifiant de la randonnée) et `StartAnnotation`.

L'**en-tête** affiche un résumé (« n randonnée(s) · m point(s) de départ », plus « · k sans position » si besoin), le menu **Période** (`HoverMenu`), le sélecteur **Toutes / Faites / Prévues**, le sélecteur de fond de carte, et trois boutons : recentrer, légende (touche I) et fermer (Échap).

1. À l'ouverture, `loadTracks()` (asynchrone) appelle `await TrackCache.shared.coords(for:)` pour chaque tracé, l'un après l'autre, pendant qu'un indicateur « Lecture des GPX… » s'affiche. Cet acteur (`Data/TrackCache.swift`) lit le GPX, le **sous-échantillonne** à 400 à 800 points environ (un point tous les n / 400, plus le dernier) et garde le résultat en mémoire selon la date de modification du fichier : un GPX modifié est relu. Le cache n'est pas enregistré sur disque : il repart à zéro à chaque lancement. **Limite connue** : la lecture séquentielle ralentit l'ouverture quand il y a beaucoup de GPX non encore en cache. Une lecture en parallèle est prévue en 1.2.2.
2. `visible` applique le filtre d'année et le filtre de statut. `lines` produit les polylignes ; `clusters` regroupe les départs situés à moins de **150 m** les uns des autres (valeur dans le code). Le niveau d'un groupe est le plus élevé de ses randonnées.
3. Le point de départ vient du premier point du GPX, sinon des coordonnées du champ `start` (lecture partagée `coordinate(from:)`, voir 5.3 : parenthèses facultatives, point ou virgule décimale).
4. Un clic sur une épingle appelle `onSelectCluster` : les identifiants vont dans `selectedIDs`, `selectionCard` liste les randonnées (cotation, nom, date, distance), de la plus récente à la plus ancienne, et la carte zoome sur elles (`focusOn`, avec une marge en bas pour ne pas être cachée par la carte). Cliquer une ligne appelle `onOpen(id)` (qui sélectionne la fiche dans `ContentView`) puis ferme la feuille.
5. Survoler une ligne de la carte de sélection (`hoveredID`) met en évidence le tracé correspondant : les autres sont atténués (`styleLine`, opacité 25 %) et le tracé survolé passe de 3 à 5 pt. `refreshLineStyles` met à jour les rendus sans reconstruire les overlays.
6. Les polylignes ont la couleur de leur niveau de cotation, et sont en tirets (6, 5) pour une randonnée prévue. Une épingle qui regroupe plusieurs randonnées est violette avec leur nombre ; une épingle seule a la couleur du niveau, avec le symbole d'un marcheur.
7. Le coordinateur ne reconstruit les overlays que si la « signature » (identifiants des lignes et des groupes) a changé. La mise en évidence, le focus, le recentrage et le style ont chacun leur propre valeur de contrôle (`appliedHighlight`, `focusKey`, `recenterValue`, `style`).
8. Quand une zone est très petite (moins de 2000 unités de carte), `fit` ouvre une région de 6 km de côté au lieu de cadrer le tracé au plus près.
9. La **légende** (`legendCard`) s'ouvre avec le bouton « i » ou la touche I : couleurs T1 à T6 (`Cotation.basic`), épingle violette de plusieurs randonnées, trait plein pour une randonnée faite et pointillé pour une prévue.
10. `emptyState` s'affiche quand il n'y a rien à montrer : soit aucune randonnée pour la sélection, soit aucune avec position.
11. Le fond de carte vient de `RouteMapStyle.swift`, partagé avec la carte de la fiche, et de la préférence `mapStyle`.

### 8.6 Graphiques, visionneuse, bilan et carte de la fiche

#### `ElevationProfileView.swift`

`ElevationProfileView(points: [ProfilePoint], hover: Binding<ProfilePoint?>)` dessine le profil d'altitude avec **Swift Charts**.

- **Tracé** : une `AreaMark` (dégradé de `HoverTheme.color`, de 35 % à 3 % d'opacité) et une `LineMark` (trait de 2 pt de la même couleur), avec une interpolation `.monotone`.
- **Échelles** : l'axe X va de 0 à la distance totale (au moins 0,1 km). L'axe Y va de l'altitude minimale moins une marge basse à la maximale plus une marge haute. La marge haute est de 18 % de l'écart (au moins 30 m) ; la marge basse est de 35 % (au moins 60 m), pour laisser la place à l'étiquette du point bas.
- **Axes** : environ 6 repères en X (« n km »), altitudes formatées par `metersText` en Y, grille à 20 % d'opacité. Les repères kilométriques décimaux (courtes randonnées) gardent leurs décimales : ils ne sont plus tronqués à l'entier, ce qui produisait des étiquettes en double.
- **Extrêmes** : le point le plus haut est marqué en rouge et le plus bas en bleu, chacun avec une pastille (altitude, et heure si le GPX en contient).
- **Survol** : une zone transparente (`chartOverlay`) suit la souris avec `onContinuousHover`. Elle convertit la position en kilomètres (`proxy.value(atX:)`) puis choisit le `ProfilePoint` le plus proche, écrit dans le `Binding` `hover`. Quand la souris quitte le graphique, `hover` repasse à `nil`.
- **Affichage du point survolé** : une ligne verticale (`RuleMark`), un point (`PointMark`) et une pastille « km · altitude · heure » (l'heure seulement si elle est connue).
- **Point de vigilance** : la recherche du point le plus proche parcourt toute la liste à chaque mouvement de souris (entre 400 et 800 points environ, voir section 9) ; cela reste largement suffisant.

#### `MediaViewer.swift` et `MediaViewerModel.swift`

`MediaViewer(files:index:isCover:onToggleCover:)` est la visionneuse plein écran des photos et vidéos. Elle est présentée en feuille par `HikeDetailView`, qui recharge sa galerie à la fermeture (`onDismiss: reload`). Les deux fonctions reçues disent si un fichier est la couverture (`isCover`) et la définissent ou la retirent (`onToggleCover`).

- **Architecture** : la vue ne porte que l'affichage et les raccourcis. L'état est dans `MediaViewerModel` (`@MainActor`, `@Observable`, voir 4.1), possédé par un `@State` : liste des médias (`items`), image affichée, lecteur vidéo, zoom, informations. `index` désigne le média courant, `nil` ferme la feuille.
- **Taille** : 85 % de la largeur et 88 % de la hauteur de l'écran principal, avec un minimum de 900 × 650.
- **Chargement des images** : `load(at:)` lit l'image en tâche détachée avec `downsampledImage(at:maxPixel: 4096)`, la garde dans un cache mémoire (`ImageCache`) et l'affiche avec un fondu de 0,2 s. La tâche est annulée quand on change vite de média. Après l'affichage, `prefetchNeighbors` précharge la photo précédente et la suivante (circulaire), avec une priorité plus basse.
- **Affichage** : en `scaledToFit`, sur un fond flou de la même image.
- **Zoom** : pincement (jusqu'à 8×), double-clic (2,5×, ou retour à 1×), touches **+**, **=** (× 1,25) et **−** (× 0,8), et déplacement par glissement quand l'image est zoomée. Le zoom est réinitialisé à chaque changement de média. Les vidéos ne se zooment pas.
- **Vidéos** : un `AVPlayer` est créé par `load` et démarre automatiquement ; il est mis en pause quand on change de média ou qu'on ferme. **Espace** (`togglePlayback`) lance ou arrête la lecture.
- **Navigation** : flèches gauche et droite (circulaire), clic sur une miniature de la bande du bas (`ThumbnailView`, 56 px), compteur et nom du fichier en haut. La date de prise de vue (`HikeStore.captureDate(of:)`) est affichée avec `shortDateTimeText`, seulement si elle est connue.
- **Barre du haut** : à gauche, le bouton de corbeille ; à droite, l'étoile de couverture (images seulement), le bouton d'informations et la fermeture. Tous sont des `ViewerIconButton` (voir 8.10).
- **Informations** : la touche **I** (ou le bouton) affiche un panneau de 280 pt. `loadInfo(at:)` lit les métadonnées avec `readMetadata(for:isVideo:)` hors du thread principal, y insère la date, et se relance à chaque changement de média tant que le panneau est ouvert.
- **Raccourcis** : des boutons invisibles dans `shortcuts` (← →, Espace, + = −, I) ; ⌘⌫ pour mettre à la corbeille et Échap pour fermer sont attachés aux boutons de la barre.
- **Suppression** : après confirmation, `model.trashItem(at:)` met le fichier à la corbeille, le retire de `items` et renvoie le nouvel index (`nil` s'il n'y en a plus : la visionneuse se ferme). Si le fichier supprimé était la couverture, `coverURL(for:)` revient à la première image, car il vérifie que le fichier existe. Le chargement du média affiché est déclenché une seule fois : `deleteCurrent` appelle `model.load(at:)` et `model.loadInfo(at:)` à la main seulement si l'index ne change pas (suppression d'un média qui n'est pas le dernier) ; quand l'index change (suppression du dernier), `onChange(of: index)` s'en charge. Un double appel recréerait le lecteur et relancerait les vidéos.
- **Fermeture** : `onDisappear` appelle `model.stop()`, qui met la vidéo en pause, annule les tâches et vide le cache.

#### `StatsView.swift`

`StatsView` est le bilan, présenté en feuille de 700 × 740 par `ContentView`. Il lit `store.hikes` par `@EnvironmentObject`.

- **Périmètre** : seules les randonnées **faites** (`!isPlanned`) comptent.
- **Tuiles** : nombre de sorties, distance totale, dénivelé positif total, durée totale (en réutilisant `StatTile`).
- **Période** : le menu « Période » (`HoverMenu`) limite à une année ; sans sélection, toutes les années sont incluses. Si aucune randonnée ne correspond, un message le dit.
- **Graphique** : barres (`BarMark`) avec choix de la mesure (`Metric` : distance ou dénivelé +). Sans année choisie, une barre par année ; avec une année, une barre par mois (libellés abrégés selon `appLocale`). Quand il y a trois barres ou moins, leur largeur est fixée à 60 pt. Survoler une barre (`chartXSelection`) la met en avant : les autres sont atténuées et sa valeur grossit.
- **Répartition par difficulté** : une barre par niveau de `Cotation.basic`, colorée comme la cotation. Le niveau d'une randonnée est `topLevel` : une cotation `T3/T4` est donc comptée en **T4**.
- **Records** : trois tuiles (plus longue distance, plus gros dénivelé +, plus longue durée) avec le nom de la randonnée concernée.
- Types internes : `Metric`, `Bucket`, `Level`.

#### `RouteMapView` et `RouteMapStyle` (`RouteMapView.swift`, `RouteMapStyle.swift`)

`RouteMapView` est la carte d'une seule randonnée : un `NSViewRepresentable` autour d'une sous-classe de `MKMapView` (`HoverMapView`). Elle sert à la fiche et à la grande carte (`HikeMapSheet`, voir 8.8).

- **Entrées de base** : `coordinates` (le tracé), `kmMarks` (`[KmMark]`), `style`, un compteur `recenter` (chaque incrément recentre la carte) et `highlight`, la coordonnée du point survolé dans le profil (ou `nil`).
- **Entrées facultatives** : `highlightLabel` (texte du curseur), `lineColor` (couleur du tracé, `.systemRed` par défaut ; la fiche passe la couleur de la cotation), `emphasized` (mode grande carte), `summit` et `summitLabel`, `profile` et `onHover`.
- **Tracé** : une `MKPolyline` de la couleur `lineColor`, large de 3 pt (4,5 pt en mode `emphasized`), au niveau `.aboveLabels`. En mode `emphasized`, un liseré blanc de 8 pt (`RouteCasing`) est dessiné dessous.
- **Épingles** (`RouteAnnotation`, avec `Kind` : `start`, `end`, `startEnd`, `km(Int)`, `cursor`, `summit`) : si le départ et l'arrivée sont à moins de 100 m, une seule épingle verte « Départ et arrivée » ; sinon une épingle verte (marcheur) pour le départ et une rouge (drapeau à damier) pour l'arrivée. Le sommet est une pastille (altitude et heure) posée sur un point rouge, ajoutée seulement quand `summit` et `summitLabel` sont fournis.
- **Repères kilométriques** : des images dessinées à la volée (`kmImage`, mises en cache dans un dictionnaire statique selon le kilomètre et l'heure). Chaque repère affiche « n km » et, dessous, l'heure de passage si le GPX en contient.
- **Curseur** : un point bleu bordé de blanc, créé, déplacé ou retiré selon `highlight`. Avec `highlightLabel`, il porte une pastille (« km · altitude · heure »).
- **Survol de la carte** : `HoverMapView` suit la souris (`NSTrackingArea`) et, pour chaque mouvement, `Coordinator.handleMove` cherche le point du profil le plus proche, à 24 pixels au plus. L'identifiant du dernier point est mémorisé : `onHover` n'est appelé que quand le point change. La fiche ne fournit pas `onHover` ; seule la grande carte l'utilise.
- **Mise à jour** : le tracé et les épingles de départ, d'arrivée et de sommet ne sont reconstruits (avec recadrage de la carte) que si la « signature » du tracé change : nombre de points, première latitude, dernière longitude. Les repères kilométriques ont leur propre signature (`marksSignature`, la liste de leurs kilomètres) : ils sont ajoutés ou retirés seuls, donc les afficher ou les masquer ne touche ni au tracé ni au zoom. Quand le tracé change, `marksSignature` est remis à `nil` pour que les repères de l'ancien tracé soient remplacés. La fiche étant recréée pour chaque randonnée (`.id(hike.id)`), la signature du tracé suffit à détecter les changements.
- **Cadrage** : `fit` ajuste la carte au tracé avec des marges (haut 40, gauche 30, bas 30, droite 50), à l'ouverture et sur demande.
- **Fonds de carte** (définis dans `RouteMapStyle.swift`, partagés avec la carte globale et la grande carte) : `RouteMapStyle.apply(to:)` retire les couches de tuiles existantes, puis ajoute celles du style au niveau `.aboveRoads`. Les couches swisstopo sont des tuiles WMTS (zoom maximal 18). `.plan` n'ajoute rien (plan Apple), `.swisstopo` remplace le fond par la carte nationale en couleur, `.sentiers` utilise la carte grise avec les sentiers de randonnée par-dessus.

`RouteMapStyle` est une énumération `String` (`.plan` = « Plan », `.swisstopo` = « swisstopo », `.sentiers` = « Sentiers »), `CaseIterable` et `Identifiable`. Sa valeur brute sert à la fois d'étiquette dans les menus et de valeur enregistrée par `@AppStorage("mapStyle")` : **modifier ces textes réinitialise le choix des utilisateurs**.

### 8.7 `HelpView.swift`

Fenêtre d'aide : une `NavigationSplitView` avec la liste des rubriques à gauche (largeur de 190 à 220 pt) et la page de la rubrique choisie à droite, dans un `ScrollView`. La taille minimale est de 780 × 520. La fenêtre s'ouvre sur « Premiers pas ».

Les rubriques sont les cas de l'énumération privée `HelpTopic`, chacune avec un titre et un symbole SF :

| Cas | Titre | Symbole |
|---|---|---|
| `start` | Premiers pas | `flag` |
| `form` | Créer et modifier | `square.and.pencil` |
| `detail` | La fiche d'une randonnée | `doc.text.image` |
| `list` | Liste, recherche et filtres | `list.bullet` |
| `map` | Carte et bilan | `map` |
| `pdf` | Export PDF | `doc.richtext` |
| `backup` | Sauvegardes et données | `externaldrive` |
| `shortcuts` | Raccourcis clavier | `command` |

`page(for:)` renvoie la page de chaque rubrique (`startPage`, `formPage`, `detailPage`, `listPage`, `mapPage`, `pdfPage`, `backupPage`, `shortcutsPage`). Pour **ajouter une rubrique**, il faut : un nouveau cas dans `HelpTopic` (avec son titre et son symbole), une nouvelle propriété pour la page, et un nouveau cas dans `page(for:)`. Le `switch` étant exhaustif, Xcode signale les oublis.

Les pages sont construites avec des briques privées définies en bas du fichier :

- `HelpPage` : titre avec symbole et contenu, sur une largeur maximale de 640 pt ;
- `HelpText` : un paragraphe ;
- `HelpBullet` : une puce ;
- `HelpStep` : une étape numérotée (numéro dans une pastille de la couleur d'accentuation) ;
- `ShortcutRow` : une ligne de raccourci (touches à gauche, description à droite).

`HelpText`, `HelpBullet` et `HelpStep` prennent un `LocalizedStringKey` : le **gras** (`**…**`) et l'*italique* (`*…*`) du Markdown léger fonctionnent dans ces textes. `ShortcutRow` prend une simple `String`, sans mise en forme. `HelpView` ne reçoit ni le store ni la locale, car son contenu est statique.

**Toute modification de comportement de l'application doit être reportée dans ce fichier.** Les rubriques qui changent le plus souvent sont « La fiche d'une randonnée », « Carte et bilan », « Export PDF » et « Raccourcis clavier ».

### 8.8 `HikeMapSheet.swift`

La grande carte d'une randonnée : une feuille de 1100 × 780, ouverte par le bouton « Agrandir la carte » de la fiche (`showMapSheet` dans `HikeDetailView`).

- **Entrées** : `HikeMapSheet(hike:route:profile:kmMarks:)`. La fiche lui passe le tracé qu'elle a déjà lu (voir 4.2) : la feuille ne relit pas le GPX.
- **Préférences** : `mapStyle` et `showKm` (`@AppStorage`) sont les mêmes que celles de la fiche ; changer l'une change l'autre. `recenter` (compteur) et `hoverPoint` (point survolé) sont des `@State` locaux.
- **En-tête** : le nom de la randonnée, quatre pastilles `StatChip` (distance, dénivelé +, dénivelé −, durée), le sélecteur de fond de carte et trois boutons : recentrer, afficher ou masquer les repères kilométriques, fermer (Échap).
- **Carte** : un `RouteMapView` en mode `emphasized` (tracé plus épais avec un liseré blanc), à la couleur de la cotation (`Cotation.nsColor(forLevel: hike.topLevel)`). Il reçoit aussi le sommet (`summit`, le point d'altitude maximale du profil) avec sa pastille (`summitLabel` : altitude et, si le GPX en contient, heure), et le profil pour détecter le survol.
- **Profil** : une carte « Profil d'altitude » (`ElevationProfileView`, hauteur de 140 pt), affichée seulement s'il y a plus d'un point.
- **Survol dans les deux sens** : `hoverPoint` est partagé. Survoler le profil place un curseur sur la carte (`highlight`) ; survoler le tracé sur la carte (`onHover`) place le curseur sur le profil. Le curseur de la carte porte une pastille « km · altitude · heure » (`label(for:)`).
- **Différences avec la fiche** : pas de boutons « Plans » ni « Itinéraire à pied ».

### 8.9 `PDFPhotoPicker.swift`

Le sélecteur des photos de l'export PDF : une feuille de 860 × 600, ouverte par `ContentView` (`pdfHike`, voir 8.2 et 4.3). `PDFPhotoPicker(hike:images:onExport:)` reçoit les images candidates (`HikePDF.photoCandidates`, images seulement) et une fonction appelée avec la liste choisie.

- **Sélection initiale** : `selected` vaut `HikePDF.defaultPhotos(from:cover:)` (couverture en premier, puis photos réparties). Le maximum est de 6 (`maxCount`).
- **Colonne de gauche, l'aperçu de la page** (250 pt) : trois lignes de deux emplacements (`slot(_:)`). Chaque emplacement rempli montre la miniature (`FormMediaThumb`, 96 pt), son numéro en haut à gauche et une croix (`toggle`) en haut à droite ; un emplacement vide est un cadre en pointillés avec son numéro. Les boutons « Par défaut » et « Tout retirer » (désactivé quand la liste est vide) sont en bas.
- **Colonne de droite, toutes les photos** : une grille adaptative (`photoGrid`, tuiles de 110 pt). Une tuile choisie a un cadre vert et son numéro ; une tuile non choisie a un cercle vide ; une étoile jaune marque la photo de couverture. Quand 6 photos sont choisies, les autres sont atténuées (opacité de 40 %).
- **Clic et glisser** : un clic sur une tuile l'ajoute à la fin ou la retire (`toggle`). Les tuiles et les emplacements remplis sont déplaçables (`.draggable(url)`) ; chaque emplacement accepte un dépôt (`dropDestination(for: URL.self)`) et se surligne en vert quand il est visé (`targetSlot`).
- **Placement** : `place(_:at:)` retrouve l'image dans `images` en comparant les `standardizedFileURL`. Si elle est déjà choisie, elle est déplacée à l'emplacement visé (`move`, avec le décalage d'un cran quand on la descend) ; sinon, elle est insérée à cet emplacement, tant que la limite de 6 n'est pas atteinte.
- **Pied** : le compteur « n photo(s) sur 6 · N disponibles », « Annuler » (Échap) et « Exporter en PDF… » (Entrée), qui ferme la feuille puis appelle `onExport` avec la liste choisie.
- **Suite du flux** : `ContentView` attend 300 ms, puis ouvre le panneau d'enregistrement et appelle `HikePDF.export(hike:store:to:photos:)`. Une liste vide donne un PDF sans page de photos.

### 8.10 Composants (`View/Components/`)

Les composants réutilisables sont dans `View/Components/`. Ils partagent un petit thème visuel défini dans `HoverHighlight.swift` : `HoverTheme.color` (la couleur d'accentuation de l'application, lue dans `Assets.xcassets` sous le nom `AccentColor`) et `HoverTheme.hoverFill` (un gris très léger, 8 % d'opacité, utilisé comme fond au survol). **Pour changer la couleur de l'application, il suffit de modifier `AccentColor` dans `Assets.xcassets`.**

| Fichier | Contenu | Utilisé par |
|---|---|---|
| `HoverHighlight.swift` | `HoverTheme` ; modificateurs `.hoverHighlight()` (fond léger au survol), `.hoverBorder(cornerRadius:isActive:)` (contour qui passe à la couleur du thème au survol ou quand il est actif) et `.hoverScale(_:)` (agrandit de 6 % au survol par défaut) | Menus, boutons d'icône, champ de recherche, pastilles de cotation |
| `HoverButtonStyle.swift` | `.hover` (bouton gris, fond de survol, atténué à 40 % quand il est désactivé) et `.hoverProminent` (bouton à la couleur du thème, texte blanc en gras, assombri au survol et à l'appui) | Formulaire, fiche, sélecteur de photos du PDF |
| `HoverMenu.swift` | `HoverMenu(options:selection:icon:label:)` : un bouton qui ouvre une liste à choix unique (popover), avec une coche sur le choix courant | Menu « Période » de la carte globale et du bilan |
| `HoverSegmentedControl.swift` | `HoverSegmentedControl(options:selection:label:)` : sélecteur segmenté, le segment choisi prend la couleur du thème | Statut de la liste, tri des médias, fond de carte, formulaire |
| `HoverSlider.swift` | `HoverSlider(value:range:)` : curseur personnalisé dont le bouton utilise l'effet de verre (`glassEffect`, macOS 26) ; il reste accessible comme un `Slider` standard | Taille des vignettes de la fiche |
| `FormField.swift` | `FormFieldModifier` et `.formField()` : style des champs de texte (fond, contour qui prend la couleur du thème au survol ou au focus) | Formulaire |
| `HikeHeroHeader.swift` | En-tête de la fiche : la couverture (vignette de 1200 × 700) en fond, ou un dégradé de la couleur du thème sans couverture ; cotation, pastille « Prévue », nom, date et canton ; bouton « Marquer comme faite » (`onMarkDone`). La date et le canton sont joints de la même façon : un canton vide n'affiche pas de séparateur. | `HikeDetailView` |
| `HikeRow.swift` | `HikeRow` : une ligne de la liste (vignette avec cotation, nom, date, canton, badge « Prévue », météo, distance, dénivelé). La date et le canton sont joints par « · » en ignorant les segments vides. Elle est colorée par le thème quand elle est sélectionnée, grisée au survol. `CoverView`, dans le même fichier, affiche la vignette | `ContentView` |
| `PhotoTile.swift` | Vignette carrée de la galerie (aperçu de 600 pixels via `QLThumbnailGenerator`, agrandissement de 8 % au survol, icône de lecture pour les vidéos, curseur « lien ») | `HikeDetailView` |
| `StatTile.swift` | Tuile d'une valeur : icône dans un carré coloré, libellé et valeur | Fiche, bilan |
| `StatChip.swift` | Pastille compacte : icône colorée et valeur | En-tête de `HikeMapSheet` |
| `ViewerIconButton.swift` | Bouton rond avec symbole SF et bulle d'aide. Paramètres : `hoverColor`, `activeColor`, `size` (30 par défaut), `onLight` (fond clair au lieu du verre sombre). `ViewerPressStyle` réduit le bouton à 90 % pendant l'appui | Visionneuse, grande carte, carte globale, bilan |
| `WeatherStyle.swift` | Extension `Hike.weatherColor` (voir 5.1) | Fiche, liste, PDF |

Pour ajouter un composant : le créer dans ce dossier, utiliser `HoverTheme.color` pour la couleur d'accentuation (jamais une couleur écrite en dur), et lui donner un survol cohérent avec les autres (`.hoverHighlight()` ou `.hoverScale()`).

## 9. GPX et profil d'altitude (`GPX.swift`)

### 9.1 Types de données

Tous sont `nonisolated` : ils peuvent être créés et lus hors du thread principal.

| Type | Contenu |
|---|---|
| `GPXPoint` | Un point brut du fichier : `coord`, `ele?`, `time?`. |
| `ProfilePoint` | Un point du profil : `id` (rang), `km` (distance cumulée), `ele` (altitude lissée), `coord` et `time?` (heure du point, si le GPX en contient). |
| `KmMark` | Un repère kilométrique : `km` (entier), `coord` et `time?` (heure de passage). |
| `RouteData` | Résultat complet : `coords`, `profile`, `kmMarks`, `totalKm`, `ascent`, `descent`, `durationMinutes?`, `startDate?`, `error?`. Un `RouteData()` vide est valide ; un échec renvoie `RouteData(error: "…")`. |

`metersText(_:)` et `coordText(_:)` sont dans Formatting.swift (voir 5.3).

### 9.2 Lecture : `GPXLoader.load(from:)`

Fonction **synchrone**, à appeler hors du thread principal (`Task.detached`).

1. Lit le fichier ; retire un éventuel BOM UTF-8. Erreurs possibles : « Fichier vide ou illisible », « XML invalide : … », « Aucun point de trace trouvé » (moins de 2 points).
2. Analyse en flux avec `XMLParser`. Elle est tolérante : les noms d'éléments sont lus sans préfixe d'espace de noms et en minuscules ; les points sont ceux des éléments `trkpt` et `rtept` ; `lat` et `lon` acceptent une virgule décimale ; les dates sont lues en ISO 8601 avec ou sans fractions de seconde. Les `wpt` (points de repère) sont ignorés.
3. `build(_:)` calcule :
   - **les repères km** : un pas choisi parmi 1, 2, 5, 10, 20, 50 km pour obtenir au plus 12 repères ; un repère trop proche de l'arrivée (moins de 300 m) est omis. Un repère reprend la position et l'heure du premier point du tracé qui atteint ou dépasse la distance voulue (sans interpolation) ;
   - **les altitudes** : utilisées seulement si au moins 90 % des points en ont une ; les valeurs manquantes reprennent la dernière connue (celles du début du tracé reprennent la première connue) ;
   - **le profil** : un point tous les `n / 400` points du tracé (`n` étant le nombre de points du GPX, division entière), plus le dernier, soit **400 à 800 points environ**. Chaque altitude est la moyenne glissante de 5 points consécutifs du profil lui-même ; chaque point garde sa position et son heure ;
   - **les dénivelés** : calculés sur tous les points après lissage (moyenne glissante de 5), avec un seuil d'hystérésis de **3 m** (`gainLoss`), arrondis à 0,1 m ;
   - **la durée** : écart entre la première et la dernière date (temps écoulé, **pauses incluses**), en minutes ; `nil` sans dates.
      - **la date de départ** (`startDate`) : l'heure du premier point, utilisée notamment par la reconstitution depuis les fichiers (voir 7.3) ; Le formulaire le précise à l'utilisateur quand une durée est proposée ;
4. Sans altitude exploitable, `profile` est vide et les dénivelés valent 0 ; le formulaire ne propose alors pas d'appliquer les dénivelés.

Les valeurs saisies à la main peuvent différer légèrement de celles du GPX (autre algorithme de lissage ou autre seuil dans l'appareil d'origine). Le seuil se règle dans `gainLoss(threshold:)`.

## 10. Export PDF (`HikePDF.swift`)

`HikePDF.export(hike:store:to:photos:)` (async, `@MainActor`) retourne un `PDFExportOutcome : error` (message d'erreur, `nil` si l'export a réussi) et `warnings` (réserves à signaler sans échec de l'export). Le paramètre `photos` est la liste de photos choisie dans le sélecteur (voir 8.9) ; s'il est absent, `pickPhotos` choisit automatiquement.

1. Charge le GPX en tâche détachée. *Si le GPX est illisible, une réserve est ajoutée (« le PDF n'a ni carte ni profil d'altitude »).*
2. `mapImage` télécharge les tuiles swisstopo (`ch.swisstopo.pixelkarte-farbe`, projection Web Mercator 3857) en parallèle (`withTaskGroup`), choisit le niveau de zoom (entre 5 et 17) pour que le tracé tienne dans 1030 × 420 px avec une marge de 15 % (`1.15`), les assemble dans un `NSBitmapImageRep`, puis dessine le tracé (liseré blanc de 8 pt, puis trait de 4,5 pt à la couleur de la cotation), le point d'arrivée (gris foncé, uniquement s'il est à au moins 100 m du départ), le point de départ (vert) et la mention « © swisstopo ». `mapImage` renvoie l'image et le nombre de tuiles manquantes. Sans réseau (aucune tuile reçue), la carte est omise et une réserve l'indique. Si quelques tuiles manquent, leur emplacement reste gris clair et une réserve donne leur nombre (cas fréquent hors de Suisse, où swisstopo n'a pas de tuiles). Aucune réserve n'est émise pour une randonnée sans GPX, puisqu'aucune carte n'était attendue.
3. `pickPhotos` retient au plus 6 images (la couverture en premier, les autres réparties régulièrement sur l'ensemble) ; `thumbnail` les réduit à 800 px max. `photoCandidates` (images seulement) et `defaultPhotos` alimentent le sélecteur de photos.
4. Les pages sont des vues SwiftUI (595 × 842 pt, A4) rendues avec `ImageRenderer` dans un `CGContext` PDF :
   - `PDFFirstPage` : titre, cotation (avec la mention « Échelle CAS » et la pastille « Prévue » le cas échéant), chiffres (`PDFStat`), détails (`PDFRow` : météo, compagnons, marmottes pour une randonnée faite, départ et arrivée, lien du topo), carte, profil (`PDFProfile`, avec lignes d'altitude et marqueur rouge du point haut), remarque courte (`PDFRemarkBox`) et pied de page « WildHiki · exporté le … ». Si la remarque est trop longue, une note renvoie à la page suivante. La date et le canton sont joints par « · » en ignorant les segments vides ; les lignes de départ et d'arrivée disparaissent si les deux sont vides.
   - `PDFRemarkPage` : ajoutée si la remarque est trop longue pour la première page (`Hike.remarkFitsOnFirstPage`, extension privée). La limite est de 380 caractères ou 6 lignes sans topo, et de 200 caractères ou 4 lignes avec un topo, qui prend de la place.
   - `PDFPhotosPage` : photos par deux en grille (jusqu'à 3 lignes), avec « n sur total » dans le titre (`total` est le nombre d'images de la randonnée). Elle est omise si aucune photo n'est choisie.
5. Les vues du PDF forcent le mode clair (`.environment(\.colorScheme, .light)`).

## 11. Concurrence

Le projet utilise l'isolation par défaut sur le thread principal. Règles appliquées :

- `HikeStore` et `HikePDF` sont `@MainActor`. Tout accès aux données publiées se fait depuis le thread principal.
- Les travaux lourds s'exécutent dans `Task.detached` : lecture des GPX, création de vignettes dans le formulaire (`FormMediaThumb`), décompression d'un zip (`unzip`), scan de GPX à la reconstitution (`scanGPX`), tri des médias par date de prise de vue (`sortedByDate`). La carte globale passe par l'acteur `TrackCache`.
- Ce qui est appelé depuis ces tâches doit être `nonisolated` : les types et méthodes de `GPX.swift`, `GPXInfo`, `Cotation.level` (et `Cotation.all`), les constantes `imageExtensions` (`jpg`, `jpeg`, `png`, `heic`, `heif`, `gif`, `tiff`, `webp`) et `videoExtensions` (`mp4`, `mov`, `m4v`), les fonctions statiques `unzip`, `scanGPX`, `makeZip`, `fetchTile`, `makeThumb` (vignette de 320 px au plus), `captureDate`, `sortByDate` et la fonction `posixFormatter`.
- Les fonctions de dessin des pastilles de `RouteMapView.swift` (`pillSize`, `drawPill`, `labeledDotImage`) sont aussi `nonisolated`, car le bloc de dessin d'une `NSImage` peut s'exécuter hors du thread principal.
- Symptôme typique d'un oubli : l'avertissement « Main actor-isolated … can not be referenced from a nonisolated context ». La correction est d'ajouter `nonisolated` à la déclaration concernée.

## 12. Services externes et attributions

- **swisstopo** (`wmts.geo.admin.ch`) : trois couches, servies en tuiles. `ch.swisstopo.pixelkarte-farbe` sert au style « swisstopo » des cartes et au PDF. `ch.swisstopo.pixelkarte-grau` et `ch.swisstopo.swisstlm3d-wanderwege` forment ensemble le style « Sentiers ». Dans l'application, les tuiles sont des `MKTileOverlay` ajoutées à la carte MapKit (zoom maximal 18). La mention « © swisstopo » est dessinée sur la carte du PDF et doit y rester.
- **Plans / MapKit** : style « Plan » (fond de carte standard d'Apple, sans couche swisstopo), ouverture du départ et itinéraires à pied (`MKMapItem`).
- Aucun compte, clé d'API ni collecte de données.

## 13. Préférences utilisateur (`@AppStorage`)

| Clé | Type | Défaut | Utilisée par | Rôle |
|---|---|---|---|---|
| mapStyle | RouteMapStyle | .swisstopo | fiche, grande carte de la fiche (`HikeMapSheet`), carte globale | Style de carte (Plan, swisstopo, Sentiers), partagé entre les trois cartes : changer le style dans l'une le change dans les autres. |
| thumbSize | Double | 130 | fiche | Taille des vignettes de la galerie (90 à 240, réglée par le `HoverSlider`). |
| mediaSort | MediaSort | .date | fiche | Tri des médias (nom ou date de prise de vue). |
| showKm | Bool | true | fiche, grande carte de la fiche | Affichage des repères kilométriques, partagé entre la petite carte et la grande. |

Les préférences sont enregistrées dans les réglages de l'application (`UserDefaults`), pas dans `~/Documents/MesRandos/` : elles ne font donc pas partie des sauvegardes ni du zip complet. Les types `RouteMapStyle` et `MediaSort` sont des énumérations à valeur texte (`String`), ce qui permet de les utiliser directement avec `@AppStorage`. Pour ajouter une préférence, déclare-la avec `@AppStorage("nom") private var … = valeurParDéfaut` dans chaque vue qui la lit : deux vues qui utilisent la même clé partagent automatiquement sa valeur.

## 14. Recettes pour faire évoluer l'application

### 14.1 Ajouter un champ à une randonnée

1. `Hike.swift` : ajouter la propriété avec une valeur par défaut dans `struct Hike`.
2. `Hike.swift` : ajouter la ligne `monChamp = try c.decodeIfPresent(Type.self, forKey: .monChamp) ?? valeurParDéfaut` dans `init(from:)`. Ne jamais oublier cette ligne : c'est elle qui protège les anciens fichiers.
3. `HikeFormView.swift` : ajouter le contrôle dans la carte adaptée.
4. `HikeDetailView.swift` (et, si utile, `HikePDF.swift`, `StatsView.swift`) : afficher la valeur.
5. Mettre à jour `HelpView.swift`.

Le nom d'une propriété est aussi sa clé dans `randos.json` : ne renomme jamais une propriété existante, car les données déjà enregistrées sous l'ancien nom ne seraient plus relues.

### 14.2 Ajouter un filtre ou un tri à la liste

- Tri : ajouter un cas à `SortOption` (libellé inclus) et au `switch` de `sorted(_:)` dans `ContentView`.
- Filtre : ajouter un `@State`, une condition dans `matches(_:)`, un `Picker` dans le menu de `filterBar`, et l'inclure dans `isFiltered` et dans « Réinitialiser les filtres » ainsi que dans `clearFilters()` (utilisée par `select(_:)`, voir 8.2).

### 14.3 Ajouter un style de carte

Ajouter un cas à `RouteMapStyle` et le traiter dans `tileLayers`, qui définit les couches de tuiles (`RouteMapStyle.swift`). Les trois cartes (la fiche, la grande carte et la carte globale) utilisent `RouteMapStyle.allCases` : elles profitent du nouveau style ensemble (vérifier les trois). Deux points à contrôler : la largeur fixe des sélecteurs (240 à 250 pt) peut devenir trop petite avec un segment de plus, et la mention « © swisstopo » de la fiche s'affiche pour tout style autre que `.plan` (à adapter si le nouveau fond n'est pas de swisstopo).

### 14.4 Ajouter une page au PDF

Créer une vue SwiftUI de 595 × 842 pt (voir `PDFPhotosPage` comme modèle, avec son fond blanc et `.environment(\.colorScheme, .light)`), puis l'ajouter avec `add(MaVue(...))` dans `HikePDF.export`, à la position voulue. Les données lourdes (images, GPX) doivent être préparées avant l'ouverture du `CGContext`.

### 14.5 Changer une cotation ou une couleur

La liste est `Cotation.all` (`Cotation.swift`) ; `Cotation.basic` en est déduite, donc rien d'autre à modifier. Les couleurs sont dans le même fichier : elles dépendent du niveau (`rgb(forLevel:)` : jaune pour T1, rouge pour T2 et T3, bleu à partir de T4), calculé par `Cotation.level` à partir du chiffre de la cotation (le dernier chiffre pour une cotation composée comme T3/T4).

### 14.6 Modifier le rayon de regroupement des départs

Remplacer `< 150` (en mètres) dans la propriété `clusters` de `GlobalMapSheet`.

### 14.7 Ajuster le calcul du dénivelé

Modifier le seuil de `GPXLoader.gainLoss(_:threshold:)` (3 m par défaut) ou la largeur du lissage (2 points de chaque côté) dans `GPXLoader.build`. Un seuil plus élevé donne des dénivelés plus faibles. Les valeurs déjà enregistrées ne sont pas recalculées : pour une randonnée existante, ouvre le formulaire et clique sur « Appliquer » dans le bandeau « Valeurs détectées dans le GPX ».

### 14.8 Ajouter un format d'export

S'inspirer de `exportPDF` dans `ContentView` : panneau `NSSavePanel`, tâche asynchrone, drapeau `isExportingPDF` qui désactive le bouton pendant l'export, message remonté par `backupMessage` (erreur ou réserves d'un `PDFExportOutcome`).

### 14.9 Ajouter un type de temps

1. `Weather.swift` : ajouter un cas à `enum Weather`, son icône dans `icon`, et la condition dans `guess(from:)` (l'ordre des tests compte : le premier qui correspond gagne).
2. Si un bouton rapide est voulu, l'ajouter à `Weather.chips`.
3. La couleur de l'icône (`Hike.weatherColor`, dans `WeatherStyle.swift`) est déduite du nom du symbole : « bolt » donne violet, « snow » turquoise, « rain » bleu, « sun » orange, « cloud » ou « fog » gris. Choisis un symbole dont le nom correspond, ou ajoute une condition.
4. Mettre à jour `HelpView.swift` si le comportement visible change.

## 15. Build et distribution

- **Configuration** : *General* : version 1.2.1, build 1, App Icon `AppIcon`. *Info* : `Localizations` contient le français (pour que les fenêtres système, comme le panneau d'enregistrement, s'affichent en français) ; la clé `CFBundleLocalizations` est dans `WildHiki-Info.plist`. Catégorie d'application : Voyage.
- **Signature** : « Sign to Run Locally » (signature ad hoc). Il n'y a pas de compte Apple Developer payant, donc **pas de notarisation**.
- **Architectures** : *Standard Architectures* (Apple Silicon et Intel), *Build Active Architecture Only* à `No` en Release.
- **Fabrication** : *Product > Archive*. L'assistant *Distribute App* propose « Direct Distribution » (qui exige un compte payant) ; la méthode utilisable est *Custom > Copy App*, ou bien copier l'app depuis l'archive (clic droit sur le `.xcarchive` > *Afficher le contenu du paquet* > `Products/Applications`).
- **Emballage** : zip (clic droit > Compresser) ou DMG (`hdiutil create`, signalé obsolète dans macOS 27 avec `diskutil image` comme remplaçant).
- **Installation chez un utilisateur** : au premier lancement, macOS bloque l'app non notarisée. Aller dans *Réglages Système > Confidentialité et sécurité > Ouvrir quand même*, puis autoriser l'accès au dossier Documents.
- **Mise à jour** : remplacer l'app dans *Applications* ; les données ne sont pas touchées. Incrémenter la version à chaque livraison.

## 16. Liste de contrôle avant livraison

1. Créer une randonnée avec GPX : les valeurs se remplissent avec **Appliquer** ; la carte et le profil s'affichent ; le survol du profil déplace le point bleu sur la carte (et inversement dans la grande carte).
2. Ajouter des photos par glisser-déposer dans le formulaire ; retirer l'une d'elles ; choisir une couverture (étoile) ; enregistrer. Vérifier la vignette dans la liste et que le fichier retiré est dans la Corbeille.
3. Annuler un formulaire après ajout de photos : les photos ajoutées ont disparu du dossier. Annuler après avoir retiré une photo existante : elle est toujours là.
4. Renseigner « marmottes » : visible dans la fiche et dans le PDF.
5. Créer deux randonnées avec le même départ : une seule épingle violette « 2 » sur la carte globale, qui liste les deux.
6. Ouvrir la visionneuse : navigation, zoom, lecture d'une vidéo, suppression d'un fichier.
7. Ouvrir le bilan : totaux, graphique par année et par mois, records.
8. Exporter un PDF (avec et sans remarque longue, avec et sans réseau, avec et sans photos : le sélecteur ne s'ouvre pas si la randonnée n'a aucune image). Sans réseau, l'export réussit mais une alerte « PDF créé, avec une réserve » signale que la carte est absente.
9. Créer une sauvegarde manuelle, exporter un zip, puis restaurer chacun.
10. Corrompre volontairement une **copie** de `randos.json` : l'alerte de récupération doit apparaître et rien ne doit être écrasé.
11. Vérifier le mode sombre, le menu Aide et le titre de la fenêtre d'aide (qui doivent afficher « Aide pour l'app WildHiki ») et les raccourcis (⌘N, ⌘F, ⌘E, ⌘⌫, ⌘?).
12. Installer l'app sur un second compte macOS et lancer le premier démarrage.
13. Déposer sur la fiche un dossier contenant des photos et un PDF : seules les photos sont ajoutées. Déposer deux fois la même photo : la seconde est numérotée.
14. Avec le tri par date et beaucoup de photos : l'interface reste fluide, et fermer la visionneuse ne réordonne pas la grille.
15. Masquer puis afficher les repères kilométriques après un zoom : la carte ne bouge pas.
16. Ouvrir la grande carte d'une randonnée dont le GPX contient des heures : les repères kilométriques, le sommet et le curseur de survol affichent l'heure ; avec un GPX sans heures, ils n'affichent que le kilométrage ou l'altitude. Le style de carte et les repères kilométriques restent identiques à ceux de la fiche.
17. Dans le sélecteur de photos du PDF : choisir et retirer des photos (6 au maximum), réordonner par glisser-déposer, utiliser « Par défaut » et « Tout retirer », exporter. Les photos du PDF suivent l'ordre choisi.
18. Ouvrir la carte globale : le menu « Période » et les repères « Faites / Prévues » filtrent les tracés, et un clic sur une épingle ouvre la fiche correspondante.
19. Créer une randonnée avec un canton vide : ni la liste, ni la fiche, ni le PDF n'affichent de séparateur orphelin.
20. Saisir un nom contenant « / » ou « : » : le message du formulaire apparaît et le dossier créé a un nom valide.
21. Saisir un départ avec virgule décimale (46,330880, 7,290696) : la fiche et la carte globale le reconnaissent.
22. Activer un filtre qui exclut une randonnée, puis l'ouvrir depuis la carte globale : les filtres sont vidés et la fiche est visible dans la liste.

## Annexe : glossaire

- **Échelle CAS** : échelle de cotation des randonnées du Club Alpin Suisse, de T1 (randonnée) à T6 (randonnée alpine difficile). Une cotation composée comme `T3/T4` signifie un itinéraire entre deux niveaux.
- **GPX** : format de fichier de traces GPS.
- **WMTS** : service de tuiles cartographiques ; swisstopo y publie ses cartes nationales.
- **Notarisation** : contrôle d'Apple sur une app distribuée hors App Store, réservé aux membres du programme développeur payant.