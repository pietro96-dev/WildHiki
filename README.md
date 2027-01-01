# WildHiki

[![Version](https://img.shields.io/github/v/release/pietro96-dev/WildHiki?label=version)](https://github.com/pietro96-dev/WildHiki/releases/latest)
[![Licence MIT](https://img.shields.io/github/license/pietro96-dev/WildHiki?label=licence)](LICENSE)
[![Plateforme](https://img.shields.io/badge/plateforme-macOS%2026-blue)](#prérequis)
[![Swift](https://img.shields.io/badge/Swift-SwiftUI-orange)](#technologies)

**[Télécharger la dernière version](https://github.com/pietro96-dev/WildHiki/releases/latest)**

Application macOS native, écrite en SwiftUI, qui sert de carnet personnel de randonnées. Chaque randonnée a une fiche avec ses chiffres, son tracé GPX sur une carte, son profil d'altitude, ses photos et vidéos, ses notes, la météo et les accompagnants.


## Aperçu

| | |
|---|---|
| <a href="docs/images/fiche-haut.png"><img src="docs/images/fiche-haut.png" alt="Fiche d'une randonnée" width="400"></a><br>**Fiche** | <a href="docs/images/fiche-photos.png"><img src="docs/images/fiche-photos.png" alt="Galerie de photos" width="400"></a><br>**Photos et vidéos** |
| <a href="docs/images/formulaire.png"><img src="docs/images/formulaire.png" alt="Formulaire" width="400"></a><br>**Formulaire** | <a href="docs/images/carte-globale.png"><img src="docs/images/carte-globale.png" alt="Carte globale" width="400"></a><br>**Carte globale** |
| <a href="docs/images/bilan.png"><img src="docs/images/bilan.png" alt="Bilan statistique" width="350"></a><br>**Bilan** | <a href="docs/images/sauvegardes.png"><img src="docs/images/sauvegardes.png" alt="Menu des sauvegardes" width="350"></a><br>**Sauvegardes** |
| <a href="docs/images/export-pdf.png"><img src="docs/images/export-pdf.png" alt="Exemple de PDF" width="350"></a><br>**Export PDF** | |

*Un [exemple de PDF généré par l'application](docs/exemple-randonnee.pdf) est disponible.*

## Fonctions

- Création, modification et suppression de randonnées, faites ou prévues.
- Import d'un fichier GPX et pré-remplissage de la distance, des dénivelés et de la durée.
- Carte par randonnée (plans Apple, cartes swisstopo) avec repères kilométriques et heure de passage, tracé coloré selon la cotation, survol du tracé et du sommet, et profil d'altitude interactif. La carte s'ouvre aussi en grand dans une fenêtre dédiée.
- Carte globale de tous les tracés, avec regroupement des départs identiques, légende, filtre et zoom.
- Photos et vidéos : glisser-déposer, grille arrondie avec zoom au survol, visionneuse avec zoom, fondu entre les photos, préchargement des voisines, choix de la photo de couverture et raccourcis clavier.
- Recherche (nom, canton, accompagnants, remarque, marmottes observées), tri, filtres (statut, cotation CAS, canton) et regroupement par année.
- Navigation au clavier dans la liste et interface harmonisée sur un thème vert (liste, fiche, formulaire, bilan).
- Bilan statistique et export PDF d'une randonnée (infos, carte swisstopo, profil, remarque et photos au choix).
- Enregistrement protégé : si le fichier ne peut pas être écrit, la modification est annulée et signalée. Copies automatiques de la liste (les 7 dernières), sauvegarde complète et restauration par zip, reconstitution en cas de fichier illisible.
- Aide intégrée en français.

## Technologies

- Swift et SwiftUI, sans bibliothèque tierce.
- Persistance locale en JSON, avec un store partagé (`ObservableObject`) et une architecture de type MVVM léger.
- Cartes swisstopo (tuiles WMTS) et MapKit.
- Tests unitaires avec Swift Testing.

## Prérequis

- macOS 26 (cible de déploiement du projet).
- Xcode 26 ou plus récent, seulement pour compiler l'app soi-même.
- Une connexion Internet pour les cartes swisstopo et la carte du PDF.

## Installer l'application

Pour utiliser WildHiki sans Xcode, télécharge l'app prête à l'emploi.

1. Ouvre la [dernière version](https://github.com/pietro96-dev/WildHiki/releases/latest) et télécharge le fichier `.zip` de la section « Assets ».
2. Double-clique sur le zip pour obtenir `WildHiki.app`.
3. Glisse `WildHiki.app` dans le dossier **Applications**.
4. Ouvre l'app. macOS la refuse la première fois, car elle n'est pas notarisée : va dans **Réglages Système > Confidentialité et sécurité**, puis clique sur **Ouvrir quand même**.
5. Autorise l'accès au dossier **Documents** quand macOS le demande : l'app y enregistre ses données dans `~/Documents/MesRandos/`.

Le blocage au premier lancement et la demande d'accès à Documents peuvent revenir après une mise à jour, car macOS contrôle de nouveau chaque fichier téléchargé.

**Mise à jour.** Télécharge le nouveau zip et remplace `WildHiki.app` dans **Applications**. Les données dans `~/Documents/MesRandos/` ne sont pas touchées. Avant une mise à jour, tu peux exporter une sauvegarde complète en zip depuis le menu des sauvegardes de l'app.

**Désinstaller.** Mets `WildHiki.app` à la corbeille. Tes randonnées restent dans `~/Documents/MesRandos/` : supprime ce dossier seulement si tu veux tout effacer.

## Compiler et lancer

1. Cloner le dépôt.
2. Ouvrir `WildHiki.xcodeproj` dans Xcode.
3. Choisir la cible « WildHiki », puis lancer avec ⌘R.

Pour fabriquer `WildHiki.app` et l'installer sur un autre Mac, voir [docs/CREER_APP.md](docs/CREER_APP.md). L'application n'est pas notarisée : macOS la bloque au premier lancement, et le guide explique comment l'autoriser.

## Données

Aucune donnée n'est envoyée sur Internet. L'application enregistre tout en local, dans `~/Documents/MesRandos/` : la liste des randonnées (`randos.json`), les fichiers GPX, les médias et les sauvegardes. Elle n'est pas sandboxée, donc macOS demande l'accès au dossier Documents au premier lancement.

Le dépôt ne contient aucune donnée de randonnée, à part l'exemple de PDF et les captures d'écran de la documentation.

Les copies automatiques protègent seulement la liste des randonnées. Pense à exporter de temps en temps une sauvegarde complète (zip) depuis le menu des sauvegardes de l'app, et à la garder ailleurs que sur ton Mac : elle contient aussi les photos, les vidéos et les GPX.

## Documentation

- [Documentation technique](docs/DOCUMENTATION_TECHNIQUE.md) : architecture, modèle de données, fonctionnement des cartes, du PDF, des sauvegardes et des tests, règles à ne pas casser.
- [Recettes](docs/RECETTES.md) : faire évoluer l'application, conventions Git, publier une version, liste de contrôle.
- [Créer et installer l'application](docs/CREER_APP.md) : compilation, emballage et installation.
- [Historique des versions](docs/CHANGELOG.md) : ce qui change à chaque version.

## Structure du projet

```
WildHiki/
├── Model/ Modèle Hike, cotation CAS, lecture GPX
├── Data/ HikeStore (avec Backup et Recovery), cache des tracés, génération du PDF, chargement des images et métadonnées
└── View/ Vues SwiftUI (liste, fiche, formulaire, cartes, visionneuse, bilan, aide)
    └── Components/ Composants réutilisables (survols, tuiles, indicateurs, champs)
WildHikiTests/ Tests unitaires (store, GPX, format des données, PDF)
```

## Utilisation de l'IA dans ce projet

Débutant en Swift, j'ai choisi de me faire aider par l'assistant d'intelligence artificielle Perplexity pour ce projet personnel. Voici la répartition des rôles.

**Ce que l'assistant a fait**

- Générer une partie du code Swift et SwiftUI, et proposer des corrections
- Relire le code fichier par fichier et l'expliquer, pour m'aider à comprendre ce que j'intègre
- Aider à rédiger la documentation (documentation technique, recettes, guide de création de l'application, changelog)
- Me conseiller pour résoudre des problèmes précis avec Git et Xcode (bugs, erreurs de signature, problèmes de commit)

**Ce que j'ai fait**

- Définir les besoins, les fonctions et les priorités : ce qui entre dans une version, ce qui est repoussé, et ce qui est un comportement voulu plutôt qu'un bug
- Tester chaque proposition moi-même dans Xcode avant de l'adopter, et signaler ce que je constate à l'usage : bogues (canton vide, nom de randonnée contenant « / », coordonnées avec virgule), fenêtre qui se déplace, message coupé, correctif sans effet. Plusieurs propositions de l'assistant ont été corrigées ou abandonnées à la suite de mes tests
- Décider de toutes les modifications : rien n'est intégré au projet sans mon accord
- Impose mes règles de travail (un bug à la fois, certains fichiers intouchables, pas d'élargissement du périmètre d'une version)
- Structurer les fichiers du projet et sa documentation
- Gérer le dépôt : branches `main` et `develop`, commits au format conventionnel, changelog généré, tags, compilation et publication des versions sur GitHub
- Apporter des corrections mineures au code
- Mettre en place l'environnement de travail (GitHub, Xcode)

## Licence

Ce projet est distribué sous licence MIT. Consulte le fichier [LICENSE](LICENSE) pour plus de détails.

Cette licence ne couvre pas les données et fonds de carte de tiers, qui restent soumis aux conditions d'utilisation de leurs fournisseurs :

- les cartes swisstopo, soumises aux conditions d'utilisation de swisstopo ;
- les cartes Apple Plans (Apple Maps), soumises aux conditions d'utilisation d'Apple.