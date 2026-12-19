# WildHiki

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
- Carte par randonnée (plans Apple, cartes swisstopo), repères kilométriques et profil d'altitude interactif.
- Carte globale de tous les tracés, avec regroupement des départs identiques.
- Photos et vidéos : glisser-déposer, visionneuse avec zoom, choix de la photo de couverture.
- Recherche, tri, filtres (statut, cotation CAS, canton) et regroupement par année.
- Bilan statistique et export PDF d'une randonnée.
- Sauvegardes automatiques et manuelles, export et restauration par zip, reconstitution en cas de fichier illisible.
- Aide intégrée en français.

## Technologies

- Swift et SwiftUI, sans bibliothèque tierce.
- Persistance locale en JSON, avec un store partagé (`ObservableObject`) et une architecture de type MVVM léger.
- Cartes swisstopo (tuiles WMTS) et MapKit.

## Prérequis

- macOS 26 (cible de déploiement du projet).
- Xcode 26 ou plus récent.
- Une connexion Internet pour les cartes swisstopo et la carte du PDF.

## Compiler et lancer

1. Cloner le dépôt.
2. Ouvrir `WildHiki.xcodeproj` dans Xcode.
3. Choisir la cible « WildHiki », puis lancer avec ⌘R.

Pour fabriquer `WildHiki.app` et l'installer sur un autre Mac, voir [docs/CREER_APP.md](docs/CREER_APP.md). L'application n'est pas notarisée : macOS la bloque au premier lancement, et le guide explique comment l'autoriser.

## Données

Aucune donnée n'est envoyée sur Internet. L'application enregistre tout en local, dans `~/Documents/MesRandos/` : la liste des randonnées (`randos.json`), les fichiers GPX, les médias et les sauvegardes. Elle n'est pas sandboxée, donc macOS demande l'accès au dossier Documents au premier lancement.

Le dépôt ne contient aucune photo ni trace personnelle.

## Documentation

- [Documentation technique](docs/DOCUMENTATION_TECHNIQUE.md) : architecture, modèle de données, fonctionnement des cartes, du PDF et des sauvegardes, recettes pour faire évoluer l'application.
- [Créer et installer l'application](docs/CREER_APP.md) : compilation, emballage et installation.

## Structure du projet

```
WildHiki/
├── Model/ Modèle Hike, cotation CAS, lecture GPX
├── Data/ Store, cache des tracés, génération du PDF
└── View/ Vues SwiftUI (liste, fiche, formulaire, cartes, bilan, aide)
```

## Utilisation de l'IA dans ce projet

Débutant en Swift, j'ai choisi de me faire aider par l'assistant d'intelligence artificielle Perplexity pour ce projet personnel. Voici la répartition des rôles.

**Ce que l'assistant a fait**

- Générer une partie du code Swift et SwiftUI, et proposer des corrections
- Relire le code fichier par fichier et l'expliquer, pour m'aider à comprendre ce que j'intègre
- Aider à rédiger la documentation (documentation technique, guide de création de l'application, changelog)
- Me conseiller pour résoudre des problèmes précis avec Git et Xcode (bogues, erreurs de signature, problèmes de commit)

**Ce que j'ai fait**

- Définir les besoins et les fonctions de l'application
- Relire chaque proposition, la compiler et la tester moi-même avant de l'adopter
- Décider de toutes les modifications : rien n'est intégré au projet sans mon accord
- Structurer les fichiers du projet
- Gérer le dépôt (commits, versions, publication)
- Apporter des corrections mineures au code
- Mettre en place l'environnement de travail (GitHub, Xcode)

## Licence

Ce projet est distribué sous licence MIT. Consulte le fichier [LICENSE](LICENSE) pour plus de détails.

Cette licence ne couvre pas les données et fonds de carte de tiers, qui restent soumis aux conditions d'utilisation de leurs fournisseurs :

- les cartes swisstopo, soumises aux conditions d'utilisation de swisstopo ;
- les cartes Apple Plans (Apple Maps), soumises aux conditions d'utilisation d'Apple.