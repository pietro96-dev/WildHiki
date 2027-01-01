# WildHiki — Recettes

Procédures pour faire évoluer et publier l'application. Le fonctionnement général est décrit dans [DOCUMENTATION_TECHNIQUE.md](DOCUMENTATION_TECHNIQUE.md).

## 1. Ajouter un champ à une randonnée

```mermaid
flowchart LR
    A["Hike.swift<br/>propriété + decodeIfPresent"] --> B["HikeFormView<br/>contrôle de saisie"]
    B --> C["HikeDetailView<br/>affichage"]
    C --> D["HikePDF, StatsView<br/>si utile"]
    D --> E["HelpView"]
```

1. Ajouter la propriété avec une valeur par défaut, puis la ligne `decodeIfPresent … ?? valeurParDéfaut` dans `init(from:)`. Cette ligne protège les anciens fichiers.
2. Ne jamais renommer une propriété existante : son nom est sa clé dans `randos.json`.
3. Mettre à jour `DataFormatTests` : la liste des champs enregistrés, le test de lecture complète et le test `toutChampEcritEstRelu`.

## 2. Modifications courantes

| Je veux… | Où toucher |
|---|---|
| Ajouter un tri | Un cas de `SortOption` (libellé inclus) et le `switch` de `sorted(_:)` dans `ContentView` |
| Ajouter un filtre | Un `@State`, une condition dans `matches(_:)`, un sélecteur dans `filterBar`, puis `isFiltered`, « Réinitialiser les filtres » et `clearFilters()` |
| Ajouter un style de carte | Un cas de `RouteMapStyle` et ses couches dans `tileLayers`. Vérifier les trois cartes, la largeur des sélecteurs (240 à 250 pt) et la mention swisstopo (affichée pour tout style autre que `.plan`) |
| Ajouter une page au PDF | Une vue de 595 × 842 pt, fond blanc, `.environment(\.colorScheme, .light)`, ajoutée avec `add(MaVue(…))` dans `HikePDF.export`. Préparer les données lourdes avant d'ouvrir le `CGContext` |
| Changer une cotation ou une couleur | `Cotation.all` ; `Cotation.basic` en est déduite. Couleurs par niveau : jaune T1, rouge T2 et T3, bleu T4 et plus |
| Ajuster le calcul du dénivelé | `GPXLoader.gainLossThreshold` (3 m) ou le lissage (5 points). Les valeurs déjà enregistrées ne changent pas : « Appliquer » dans le formulaire |
| Changer le rayon de regroupement des départs | La valeur 150 (mètres) dans `clusters` de `GlobalMapSheet` |
| Ajouter un type de temps | `Weather.swift` : un cas, son icône, la condition dans `guess(from:)` (le premier test qui correspond gagne), éventuellement `Weather.chips`. La couleur (`WeatherStyle.swift`) se déduit du nom du symbole |
| Ajouter une préférence | `@AppStorage("nom") private var … = valeurParDéfaut` dans chaque vue qui la lit : même clé, même valeur |
| Changer le nombre de copies automatiques | `dailyCopiesToKeep` dans `Backup.swift`, la constante `promisedDailyCopies` de `HikeStoreTests`, `HelpView.swift` et le README |
| Ajouter une opération qui modifie les données | La commencer par `canModify()`, l'annuler entièrement si elle échoue, puis ajouter un test dans `HikeStoreTests` avec `Sandbox` |
| Changer le filtre Toutes / Faites / Prévues | `StatusFilter` (et `includes(_:)`) dans `ContentView` : la liste et la carte globale l'utilisent |
| Changer les champs cherchés ou la règle « marmotte » | `Hike.matches(search:)` et `isMarmotQuery`, puis l'aide et `HikeTests` |
| Ajouter une règle réutilisée sur les randonnées (année, date, dossier…) | L'extension de `Hike` dans `Hike.swift` (pas dans une vue), avec un test dans `HikeTests` |

Après toute modification de comportement visible, mettre à jour `HelpView.swift`.

## 3. Conventions Git

- Branches : `main` (versions stables), `develop` (travail en cours).
- Message de commit : `type(portée): description` ; type en anglais, description en français à l'impératif, initiale minuscule, sans point.
- Le changelog est généré par `git-cliff` (`cliff.toml`) :

| Type | Section du changelog |
|---|---|
| `feat` | Ajouté (`feat(ui)` : Modifié) |
| `fix` | Bugs corrigés |
| `refactor`, `perf` | Modifié |
| `docs`, `build`, `chore`, `ci`, `test`, `style` | Exclus |

## 4. Publier une version

```mermaid
flowchart TD
    A["develop<br/>correctifs, un par un"] --> T["Tous les tests<br/>⌘U"]
    T --> B["Version dans Xcode<br/>Target > General"]
    B --> C["Documentation et HelpView"]
    C --> D["git cliff --unreleased --tag vX.Y.Z<br/>texte réécrit à la main"]
    D --> E["docs/CHANGELOG.md<br/>commit docs(changelog)"]
    E --> F["Fusion dans main"]
    F --> G["Tag vX.Y.Z<br/>sur main"]
    G --> H["Fabrication et zip de l'app<br/>voir CREER_APP.md"]
    H --> J["Release GitHub<br/>texte du changelog + zip"]
```

```
git switch main
git merge develop
git tag -a vX.Y.Z -m "WildHiki X.Y.Z"
git push origin main vX.Y.Z
git switch develop
```

- Le tag doit commencer par `v` (`tag_pattern` de `cliff.toml`).
- Pour fabriquer `WildHiki.app` et l'emballer en zip, suivre [CREER_APP.md](CREER_APP.md). Augmenter la **Version** et le **Build** avant de commencer.
- Titre de la release : « WildHiki X.Y.Z ». Description : l'entrée du changelog. Fichier joint : le zip de l'app.

## 5. Liste de contrôle avant livraison

1. Créer une randonnée avec un GPX : « Appliquer » remplit les valeurs ; le survol du profil déplace le point sur la carte, et inversement dans la grande carte.
2. Ajouter des photos (glisser-déposer), en retirer une, choisir une couverture ; annuler un formulaire retire les photos ajoutées.
3. Créer deux randonnées au même départ : une seule épingle violette « 2 » sur la carte globale.
4. Saisir un canton vide, un nom avec « / » ou « : », un départ à virgule décimale (`46,330880, 7,290696`).
5. Ouvrir la visionneuse : navigation, zoom, vidéo, suppression d'un fichier.
6. Exporter un PDF avec et sans photos, avec et sans remarque longue, avec et sans réseau (alerte « avec une réserve »).
7. Exporter un zip (aussi par-dessus un zip existant), puis le restaurer ; restaurer une copie automatique depuis le menu des sauvegardes.
8. Corrompre une copie de `randos.json` : l'alerte de récupération apparaît et rien n'est écrasé.
9. Vérifier le mode sombre, le menu Aide et les raccourcis (⌘N, ⌘F, ⌘E, ⌘⌫, ⌘?).
10. Installer l'app sur un second compte macOS et lancer le premier démarrage.
11. Rendre le dossier `MesRandos` non modifiable (`chmod 555`) : la bannière « Enregistrement impossible » apparaît et les modifications sont refusées ; après `chmod 755`, « Réessayer » la retire.
12. Supprimer une randonnée avec mise à la corbeille : le dossier de photos et le GPX sont dans la Corbeille (aucun test automatique ne le vérifie).
13. Un GPX qui contient une trace et une route : les chiffres ne sont pas doublés.
14. Une randonnée « Faite » avec une date future : « Enregistrer » est grisé. « Marquer comme faite » sur une sortie future passe la date à aujourd'hui.
15. Annuler un formulaire modifié demande confirmation ; sans modification, il se ferme directement.
16. Rechercher un accompagnant, un mot de la remarque et « marmotte ».
17. Lancer l'app avec `-AppleLanguages (en) -AppleLocale en_US` (Edit Scheme > Run > Arguments) : dates, heures, nombres et fenêtres système restent en français.
18. Saisir `-5,24` dans la distance : la valeur devient 5,24.
19. Lancer les tests (⌘U) : tous passent.
