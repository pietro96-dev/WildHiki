# WildHiki — Documentation technique

*Mise à jour le 1er janvier 2027, pour la version 1.3.1.*

WildHiki est un carnet de randonnées pour macOS, écrit en SwiftUI, pour un usage personnel. Chaque randonnée a une fiche (chiffres, tracé GPX, profil d'altitude, photos, remarque) exportable en PDF. Les données sont des fichiers locaux : pas de compte, pas de serveur.

> **Nom historique.** L'app s'appelle WildHiki, mais le dossier de données reste `~/Documents/MesRandos/` et le point d'entrée `WildHikiApp.swift`. Ne pas renommer : les données existantes deviendraient introuvables.

| Élément | Valeur |
|---|---|
| Langage, IDE | Swift, SwiftUI, Xcode 26 ou plus récent |
| macOS minimum | 26 (`HoverSlider` utilise `glassEffect`) |
| Dépendances | Aucune : frameworks Apple uniquement |
| Réseau | Nécessaire pour les tuiles swisstopo (cartes et PDF) |
| Sandbox | Non : l'app écrit dans `Documents`, macOS demande l'accès au premier lancement. Pas de Mac App Store, pas de notarisation |

## Les documents du projet

| Document | Rôle | À mettre à jour quand… |
|---|---|---|
| `README.md` (racine) | Page d'accueil du dépôt : présentation, captures d'écran, fonctions, prérequis, compilation, données, utilisation de l'IA, licence | une fonction principale, un prérequis ou une capture change |
| `docs/DOCUMENTATION_TECHNIQUE.md` (ce document) | Comment l'app est construite : architecture, données, flux, règles à ne pas casser | l'architecture ou une règle change |
| `docs/RECETTES.md` | Procédures : faire évoluer l'app, conventions Git, publier une version, liste de contrôle | une procédure change |
| `docs/CREER_APP.md` | Fabriquer `WildHiki.app`, l'emballer en zip, l'installer sur un autre Mac | la méthode de fabrication change |
| `docs/CHANGELOG.md` | Historique des versions, généré avec `git-cliff` puis réécrit à la main | chaque release |
| `HelpView.swift` | Aide intégrée à l'app, pour l'utilisateur | un comportement visible change |
| `docs/exemple-randonnee.pdf` | Exemple d'export PDF | la mise en page du PDF change |

## 1. Architecture

```mermaid
flowchart LR
    classDef view fill:#eff6ff,stroke:#3b82f6,color:#1e3a8a
    classDef data fill:#ecfdf5,stroke:#10b981,color:#065f46
    classDef svc fill:#fffbeb,stroke:#f59e0b,color:#78350f

    App["WildHikiApp"]:::view
    Content["ContentView<br/>liste, filtres, menus"]:::view
    Detail["HikeDetailView<br/>fiche"]:::view
    Form["HikeFormView<br/>création, édition"]:::view
    Sheets["Feuilles<br/>carte globale, bilan,<br/>choix des photos du PDF"]:::view
    Maps["Cartes et profil<br/>RouteMapView, HikeMapSheet,<br/>ElevationProfileView"]:::view
    Viewer["MediaViewer<br/>+ MediaViewerModel"]:::view
    Store[("HikeStore<br/>source de vérité")]:::data
    Disk[("~/Documents/MesRandos")]:::data
    GPX["GPXLoader"]:::svc
    Cache["TrackCache"]:::svc
    PDF["HikePDF"]:::svc

    App --> Content
    App -. "environmentObject" .-> Store
    Content --> Detail
    Content --> Form
    Content --> Sheets
    Detail --> Maps
    Detail --> Viewer
    Store --> Disk
    Store --> GPX
    Sheets --> Cache --> GPX
    Content --> PDF --> Store
```

*Bleu : vues. Vert : données. Orange : services.*

- **Un seul objet d'état** : `HikeStore` (`@MainActor`, `ObservableObject`) est créé dans `WildHikiApp` et injecté. Les vues le lisent avec `@EnvironmentObject` et gardent leur état d'interface en `@State`.
- **Le formulaire travaille sur une copie** de `Hike` et la renvoie par `onSave`. Annuler ne modifie pas le store, sauf pour retirer les fichiers ajoutés pendant la session.
- Pour **ne pas relire le GPX plusieurs fois**, la fiche le lit une seule fois en arrière-plan (`loadRoute`) et transmet le résultat à la carte, au profil d'altitude et à la grande carte (`HikeMapSheet`).
- **La visionneuse** a son propre modèle (`MediaViewerModel`, `@Observable`), créé à chaque ouverture ; `stop()` annule les tâches et vide le cache.
- **Préférences** (`@AppStorage`) : `mapStyle` (`.swisstopo`), `showKm` (`true`), `thumbSize` (130, de 90 à 240), `mediaSort` (`.date`). Elles sont dans les réglages de l'app, donc absentes des sauvegardes.

| Dossier | Fichiers (rôle) |
|---|---|
| `Model/` | `Hike` (modèle, recherche, année, date future, dossier photos, couverture), `Cotation` (niveaux et couleurs CAS), `GPX` (lecture, profil, dénivelés), `Formatting` (nombres, dates, heures, coordonnées, étiquettes du profil), `Weather` (déduction du temps) |
| `Data/` | `HikeStore` (état, enregistrement, suppression, médias, GPX), `Backup` (copies automatiques, restaurations, zip), `Recovery` (fichier illisible, reconstitution), `TrackCache` (tracés de la carte globale), `HikePDF` (export), `ImageLoading` (réduction des images, `ImageCache`), `MediaMetadata` (infos d'un fichier, date de prise de vue, tri des photos) |
| `View/` | `ContentView`, `HikeDetailView`, `HikeFormView`, `HikeMapSheet`, `PDFPhotoPicker`, `RouteMapView`, `RouteMapStyle`, `GlobalMapView`, `ElevationProfileView`, `MediaViewer`, `MediaViewerModel`, `StatsView`, `HelpView` |
| `View/Components/` | `Hover…` (survol, menus, curseur), `FormField`, `FormCard` (`FormCard`, `FormRow`), `FormInputs` (`DecimalField`, `EditTile`, `DateField`), `FormMediaThumb`, `RemarkEditor` (`RemarkEditor`, `BulletList`), `HikeHeroHeader`, `HikeRow`, `PhotoTile`, `StatChip`, `StatTile`, `ViewerIconButton`, `WeatherStyle`, `SidebarCollapseFix` |
| `WildHikiTests/` | `HikeStoreTests`, `GPXLoaderTests`, `DataFormatTests`, `HikeTests`, `HikePDFTests`, `Support/TestSupport` (voir section 8) |

## 2. Données

### Une randonnée (`Hike`)

| Groupe | Champs |
|---|---|
| Identité | `id` (UUID), `date`, `name` (obligatoire), `canton` (plusieurs possibles, séparés par « / »), `isPlanned` |
| Itinéraire | `start`, `end` (`(lat, lon)`, 6 décimales), `gpxFile` (un **nom**, pas un chemin), `topoSource` |
| Effort | `difficulty` (cotation CAS, ex. `T3/T4`), `distanceKm`, `ascent`, `descent`, `durationMinutes` |
| Conditions | `weather` (texte libre, type déduit par mots-clés et négations), `companions`, `marmots` |
| Médias | `photoFolder` (un **nom** de sous-dossier de `Medias/`, vide = nom proposé), `coverFile` |
| Notes | `remark` (puces « • ») |

La lecture des coordonnées est unique : `coordinate(from:)` (`Formatting.swift`) accepte les parenthèses facultatives et le point ou la virgule décimale. Si `start` et `end` sont égaux, la fiche affiche « Départ et arrivée » ; s'ils sont vides, la ligne est masquée.

### Sur le disque

```
~/Documents/MesRandos/
├── randos.json                         Liste des randonnées (dates ISO 8601, clés triées)
├── GPX/                                GPX copiés (jamais déplacés)
├── Medias/<photoFolder>/               Photos et vidéos d'une randonnée
├── Sauvegardes/
│   ├── randos-AAAA-MM-JJ.json          Copie automatique du jour (à l'ouverture et au retour au premier plan, 7 gardées)
│   └── randos-AAAA-MM-JJ-HHmmss.json   Anciennes copies manuelles (avant 1.3.0), jamais supprimées
├── randos.avant-restauration-….json    État gardé avant une restauration
└── randos.corrompu-….json              Fichier illisible gardé avant réparation
```

```mermaid
flowchart LR
    subgraph Contenu
        L["Liste des randonnées<br/>randos.json"]
        M["Photos et vidéos<br/>Medias/"]
        G["Fichiers GPX<br/>GPX/"]
    end
    A["Copie automatique<br/>7 gardées"] --> L
    Z["Export zip complet<br/>tout le dossier MesRandos"] --> L
    Z --> M
    Z --> G
```

Un dossier de médias ou un GPX peut être partagé par plusieurs randonnées : à la suppression, il n'est mis à la corbeille que s'il n'est utilisé par aucune autre. Un `photoFolder` valant `.` ou `..` est remplacé par le nom proposé, pour ne jamais viser `Medias` ou `MesRandos`.

## 3. Le store et l'enregistrement

`HikeStore` est réparti en trois fichiers : `HikeStore.swift` (état, enregistrement, suppression, médias, GPX), `Backup.swift` (copies automatiques, restaurations, zip) et `Recovery.swift` (fichier illisible, reconstitution).

```mermaid
sequenceDiagram
    participant V as Vue
    participant S as HikeStore
    participant D as randos.json
    V->>S: modifie hikes (ajout, update, delete)
    S->>S: didSet
    alt isReadOnly (non chargé ou écriture en échec)
        S-->>V: modification annulée, message d'erreur
    else
        S->>D: réécriture complète, atomique
        alt échec d'écriture
            S-->>V: modification annulée, writeFailed, message d'erreur
        end
    end
```

```mermaid
stateDiagram-v2
    [*] --> Demarrage
    Demarrage --> Pret: fichier absent ou lu
    Demarrage --> NonCharge: randos.json illisible
    NonCharge --> Pret: restauration, zip ou reconstitution
    Pret --> EcritureEnEchec: écriture impossible
    EcritureEnEchec --> Pret: Réessayer réussit
    Pret : Prêt (écriture active)
    NonCharge : Données non chargées (aucune écriture)
    EcritureEnEchec : Enregistrement impossible (modifications refusées)
    Demarrage : Démarrage
```

Au démarrage (lecture réussie) et à chaque retour de l'app au premier plan, `dailySnapshot()` crée la copie du jour si elle manque (refaite si elle existe mais est illisible) ; les 7 plus récentes sont gardées, et un échec de copie est signalé. Une lecture ratée bloque l'écriture pour ne jamais écraser un fichier abîmé. Quand une écriture échoue, le changement est annulé, `writeFailed` passe à vrai et toute modification est refusée jusqu'à « Réessayer ». `isReadOnly` vaut vrai dans les deux cas.

| Méthode | Fichier | Rôle |
|---|---|---|
| `canModify()` | `HikeStore` | Garde de toute opération qui modifie les données : refuse, avec un message, si les données ne sont pas chargées ou si l'écriture est en échec |
| `canRestore()` | `HikeStore` | Idem pour les restaurations, refusées seulement si l'écriture est en échec (un fichier illisible doit pouvoir être réparé) |
| `retrySaving()` | `HikeStore` | Bouton « Réessayer » de la bannière |
| `update(_:)` | `HikeStore` | Remplace une randonnée (par `id`) |
| `delete(_:trashFiles:)` | `HikeStore` | Supprime la fiche ; corbeille optionnelle des médias et du GPX non partagés. Refusée avant d'agir si la corbeille est impossible ; si l'enregistrement échoue, les fichiers sont remis en place |
| `importMedia(_:into:)` | `HikeStore` | Copie les photos et vidéos (ouvre les dossiers, ignore le reste, renomme les doublons « nom 2 ») ; refuse si le dossier n'est pas inscriptible ; supprime le fichier partiel après un échec |
| `importGPX(_:)` | `HikeStore` | Copie dans `GPX/` ; un GPX différent de même nom reçoit un numéro ; `nil` si la copie échoue ou est refusée |
| `removeMedia(_:)`, `checkTrashable(_:)` | `HikeStore` | Mise à la corbeille d'un média, après vérification que le dossier est accessible en écriture |
| `restoreSnapshot` | `Backup` | Restaure une copie automatique ; le fichier actuel est gardé avant (`replaceKeepingCopy`) |
| `prepareZipRestore` puis `applyZipRestore` | `Backup` | Analysent puis restaurent un zip ; médias et GPX manquants sont déplacés depuis un dossier temporaire sans rien écraser, les échecs sont comptés et signalés |
| `makeZip(of:to:)` | `Backup` | Zip du dossier `MesRandos` (la seule sauvegarde manuelle, enregistrée où l'utilisateur choisit). Écrit d'abord un fichier provisoire, puis remplace l'ancien : un échec ne détruit jamais un zip existant |
| `restoreLatestSnapshot` | `Recovery` | Restaure la dernière copie valide ; le fichier abîmé est gardé |
| `reconstructFromFiles()` | `Recovery` | Reconstitue la liste depuis `Medias/` et `GPX/` (cotation T2 par défaut) |

Toute opération qui remplace la liste passe par `replaceKeepingCopy` : refus si l'écriture est déjà en échec, copie du fichier actuel, remplacement, puis annulation complète si l'écriture échoue. La vue refuse en plus d'enregistrer un zip à l'intérieur du dossier `MesRandos`.

## 4. GPX et cartes

```mermaid
flowchart LR
    F["Fichier GPX"] --> P["Lecture XMLParser tolérante<br/>trace (trkpt), sinon route (rtept),<br/>virgule décimale, dates ISO 8601"]
    P --> B["build"]
    B --> K["Repères km<br/>pas 1, 2, 5, 10, 20 ou 50 km<br/>12 repères au plus"]
    B --> PR["Profil<br/>400 à 800 points<br/>altitude lissée sur 5 points"]
    B --> D["Dénivelés<br/>seuil 3 m, arrondi 0,1 m"]
    B --> T["Durée<br/>dernier moins premier horodatage<br/>pauses incluses"]
```

Si le fichier contient une trace d'au moins deux points, la route est ignorée : les deux décrivent souvent le même parcours, et les lire ensemble doublerait les chiffres.

Les altitudes ne sont utilisées que si au moins 90 % des points en ont une. Sans altitude, le profil est vide, les dénivelés valent 0 et le formulaire ne les propose pas.

### Carte globale

```mermaid
flowchart LR
    H["store.hikes<br/>filtres année et statut"] --> L["loadTracks<br/>groupe de tâches :<br/>lectures en parallèle"]
    L --> C["TrackCache<br/>acteur : cache par chemin<br/>et date de modification"]
    C -->|"hors de l'acteur"| S["GPXLoader + simplification<br/>environ 400 points"]
    H --> O["Départ : 1er point du tracé,<br/>sinon coordinate(from:)"]
    O --> R["Regroupement<br/>à moins de 150 m"]
    C --> V["GlobalMapView"]
    R --> V
```

Le cache est en mémoire (vidé à chaque lancement). L'analyse du GPX doit rester **hors** de l'acteur : sinon `TrackCache` traiterait les fichiers un par un.

### Autres cartes et visionneuse

- `RouteMapView` sert la fiche et la grande carte (`HikeMapSheet`, mode `emphasized`). Le tracé et les épingles ne sont reconstruits (avec recadrage) que si la signature du tracé change ; les repères kilométriques ont leur propre signature, donc les afficher ou les masquer ne bouge pas la carte.
- Les fonds de carte (`RouteMapStyle` : Plan, swisstopo, Sentiers) sont partagés par les trois cartes. Les tuiles swisstopo sont des `MKTileOverlay` (zoom maximal 18).
- `MediaViewer` charge les images réduites à 4096 px dans un `ImageCache` (7 images, 400 Mo) et précharge la précédente et la suivante.

## 5. Export PDF

```mermaid
flowchart TD
    A["Exporter en PDF<br/>startPDF"] --> B{"Photos disponibles ?"}
    B -->|"non"| E
    B -->|"oui"| C["PDFPhotoPicker<br/>6 photos au plus"] --> E["exportPDF<br/>panneau d'enregistrement"]
    E --> F["HikePDF.export"]
    F --> G["GPX<br/>tâche détachée"]
    F --> H["mapImage<br/>tuiles swisstopo en parallèle"]
    F --> I["Miniatures<br/>800 px au plus"]
    G --> J["Pages A4"]
    H --> J
    I --> J
    J --> K["PDFExportOutcome<br/>error, warnings"]
    K --> M["Fichier révélé dans le Finder"]
    K -->|"si réserves"| L["Alerte : PDF créé,<br/>avec une réserve"]
```

- **Pages** (595 × 842 pt, rendues par `ImageRenderer`, mode clair forcé) : 1 fiche (chiffres, infos, carte, profil, remarque courte) ; 2 remarque longue (au-delà de 380 caractères ou 6 lignes, ou 200 caractères ou 4 lignes avec un topo) ; 3 photos.
- **Carte** : zoom 5 à 17, tuiles de 256 px assemblées dans 1030 × 420 px ; tracé en couleur de la cotation. La mention swisstopo doit y rester.
- **Réserves** (n'empêchent pas l'export) : GPX illisible ; carte non téléchargée ; tuiles manquantes (zones grises, fréquent hors de Suisse) ; photo illisible. Aucune réserve sans GPX.
- La date et le canton sont joints par « · » en ignorant les segments vides ; départ et arrivée sont masqués s'ils sont vides.

## 6. Règles à ne pas casser

| Règle | Raison |
|---|---|
| Ne pas renommer `MesRandos` ni une propriété de `Hike` | Le nom d'une propriété est sa clé dans `randos.json` |
| Lire chaque champ de `Hike` avec `decodeIfPresent … ?? défaut` | Les anciens fichiers restent lisibles |
| Noms de fichiers et dates EXIF : `posixFormatter`, `fileDayText`, `fileStampText` (locale `en_US_POSIX`) ; `appLocale` seulement pour l'affichage | Sinon le lien avec les anciens dossiers et sauvegardes est coupé |
| Ne jamais écrire quand `isReadOnly` est vrai (données non chargées ou écriture en échec) | Ne pas écraser un fichier abîmé |
| Toute opération qui modifie les données commence par `canModify()` (`canRestore()` pour une restauration) et, si elle échoue, laisse tout comme avant | Pas d'état à moitié modifié |
| Avant de remplacer la liste, garder une copie du fichier actuel (`replaceKeepingCopy`) | Retour en arrière toujours possible |
| Ne pas changer `randos.json`, `Medias`, `GPX`, `Sauvegardes`, `randos-AAAA-MM-JJ.json`, `randos.avant-restauration-` ni `randos.corrompu-` | Les données et sauvegardes existantes ne seraient plus reconnues ; les tests les protègent |
| `folder(for:)` ne doit jamais renvoyer `Medias` ni `MesRandos` | La suppression avec corbeille enverrait tout le dossier à la Corbeille |
| Travail lourd en `Task.detached` ; fonctions appelées de là marquées `nonisolated` | Le projet est isolé sur le thread principal par défaut ; l'oubli donne « Main actor-isolated … nonisolated context » |
| Lire les coordonnées uniquement avec `coordinate(from:)` | Une lecture locale divergerait entre fiche et carte |
| `photoFolder` est un nom ; `Hike.suggestedFolder` neutralise « / » et « : », et `folder(for:)` écarte « . » et « .. » | Noms de dossiers valides |
| Les valeurs de `RouteMapStyle` et `MediaSort` sont enregistrées dans `@AppStorage` | Changer un libellé réinitialise le choix des utilisateurs |
| Sélectionner une randonnée depuis ailleurs avec `select(_:)` | Vide les filtres qui la cacheraient |
| Dans `MediaViewer`, ne charger le média qu'une fois à la suppression | Un double appel relance les vidéos |
| Garder la mention swisstopo sur la carte du PDF | Attribution des données |
| Tout changement de comportement visible : mettre à jour `HelpView.swift` | L'aide doit rester exacte |
| Lire l'année avec `Hike.year`, la date future avec `Hike.isInFuture`, figer le dossier photos avec `pinPhotoFolder()` avant de changer le nom ou la date, et basculer la couverture avec `toggleCover(_:)` | Ces règles sont écrites une seule fois, testées dans `HikeTests` |
| Une randonnée faite ne peut pas avoir une date future (`isFutureDone` bloque l'enregistrement, « Marquer comme faite » ramène la date à aujourd'hui) ; les champs numériques gardent la valeur absolue (`DecimalField.parse`) | Cohérence de la liste, du bilan et des chiffres |
| Afficher dates, heures et nombres avec `appLocale` (`fr_CH`) ou `timeText`, jamais avec `.formatted(` sans locale | L'interface est en français, quelle que soit la langue du Mac |
| La recherche passe par `Hike.matches(search:)` | Un seul endroit pour les champs cherchés et la règle « marmotte » |

## 7. Limites connues et suite

- **Copies automatiques** : elles sont créées à l'ouverture et quand l'app revient au premier plan après un changement de jour. Si l'app reste au premier plan sans interruption au-delà de minuit, la copie du nouveau jour attend le prochain retour au premier plan. Si la copie échoue (disque plein), l'alerte peut réapparaître à chaque retour au premier plan.
- **Fichiers gardés** : `randos.avant-restauration-….json` et `randos.corrompu-….json` ne sont jamais supprimés par l'app (voulu) ; ils se nettoient à la main.
- **Restauration d'un zip** : le zip est entièrement décompressé dans un dossier temporaire avant la confirmation ; il faut donc de la place pour un gros zip. Les fichiers sont ensuite déplacés, pas copiés.
- **Fenêtres à taille fixe** (feuilles : formulaire 560 × 720, carte globale 1100 × 680, grande carte 1100 × 780, bilan 700 × 740, choix des photos 860 × 600) : macOS les replace pour qu'elles restent visibles. À revoir plus tard.
- **Durée GPX** : elle inclut les pauses (voulu, signalé dans le formulaire).
- **Distribution** : app non notarisée, signature locale (voir [CREER_APP.md](CREER_APP.md)).

## 8. Tests

Les tests utilisent Swift Testing et se lancent avec ⌘U.

| Fichier | Contenu |
|---|---|
| `HikeStoreTests` | Enregistrement, copies automatiques, restaurations, zip, reconstitution, imports, échecs d'écriture, suppression |
| `GPXLoaderTests` | Lecture, distance, repères, durée, altitude et dénivelé, uniquement par `GPXLoader.load(from:)` |
| `DataFormatTests` | Lecture d'un `randos.json` de la 1.2.2, valeurs par défaut des anciens fichiers, noms des champs enregistrés |
| `HikeTests` | Fonctions de `Hike` (cantons, recherche et « marmotte », année, date future, dossier photos, couverture, date et canton), filtre de statut, coordonnées, saisie numérique, liste à puces |
| `HikePDFTests` | Carte du PDF (zoom, tuiles, tracé, points, mention swisstopo) et export (nombre de pages, remarque longue, photo, photo illisible, GPX illisible, emplacement impossible) |
| `Support/TestSupport` | `Sandbox` (dossier temporaire, droits, nettoyage), `makeHike`, condition `permissionsEnforced` |

Règles pour écrire un test :

- **Vérifier un état** (liste, fichiers, drapeaux), jamais le texte d'un message.
- **Un `Sandbox` par test** : `let sb = Sandbox(); defer { sb.cleanUp() }`. Aucun test ne touche au vrai dossier `MesRandos`.
- **Écrire les copies de test directement** au format documenté (`writeSnapshot`), sans passer par la règle du lancement.
- **Éviter les valeurs limites** : ne pas tomber pile sur un seuil de l'algorithme (300 m, 90 %, 3 m).
- **Les tests de droits** (`chmod`) sont ignorés en administrateur (`.permissionsEnforced`).
- **Aucun test ne met de vrais fichiers à la corbeille** : à tester à la main.
- **Aucun test ne touche au réseau** : les tuiles de la carte du PDF sont fabriquées dans le test.
- **Modifier un test uniquement** quand on change volontairement un comportement promis. `lesNomsDesChampsEnregistresNeChangentPas` échoue volontairement quand on ajoute un champ à `Hike` : mettre à jour la liste et ajouter la ligne `decodeIfPresent` correspondante.