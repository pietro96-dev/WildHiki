## [1.2.2] - 2026-12-29

### Bugs corrigés

- Visionneuse : le temps de pose et les dimensions des photos s'affichent correctement dans les informations.

### Modifié

- Carte : la carte globale s'ouvre plus vite, car les fichiers GPX sont lus en parallèle.
- Visionneuse : une photo déjà chargée reste en mémoire même si on change de média avant la fin du chargement.

## [1.2.1] - 2026-12-28

### Bugs corrigés
- Fenêtre : elle peut maintenant s'afficher sur la moitié de l'écran, et elle ne s'agrandit plus quand on replie la liste.
- Fiche d'une randonnée : la mise en page s'adapte à la largeur de la fenêtre.
- Fiche d'une randonnée : la corbeille est séparée des autres boutons et devient rouge au survol.
- Fiche d'une randonnée : les coordonnées s'affichent sans parenthèses.
- Liste : la largeur de la liste est fixe.
- Liste : la randonnée ouverte depuis la carte globale ou créée n'est plus cachée par un filtre ou une recherche.
- Formulaire : les valeurs proposées par le GPX utilisent la couleur du thème, et le formulaire précise que la durée du GPX comprend les pauses.
- Coordonnées : la virgule décimale est reconnue sur la fiche et sur la carte globale.
- Canton vide : la liste, la fiche et le PDF n'affichent plus de séparateur en trop.
- Départ et arrivée : les lignes sont masquées quand les deux coordonnées sont vides.
- Médias : les caractères interdits dans un nom de dossier sont remplacés.
- Météo : les négations dans la description du temps sont reconnues.
- Profil d'altitude : l'axe des kilomètres affiche les décimales, ce qui évite les repères en double sur les courtes randonnées.
- Export PDF : une alerte prévient quand la carte est absente du fichier.

### Modifié
- Liste : la vignette n'est calculée qu'une fois par randonnée.
- Aide : précisions sur les coordonnées, les filtres et l'export PDF.

## [1.2.0] - 2026-12-25

### Ajouté
- Fiche d'une randonnée : un bouton agrandit la carte dans une grande fenêtre avec le profil d'altitude. Le survol du tracé ou du profil suit le curseur sur l'autre, et le sommet est signalé avec son altitude.
- Cartes : si le GPX contient des heures, elles s'affichent sous les repères kilométriques, sur le sommet et sur le curseur de survol.
- Carte globale : légende (touche I), filtre Toutes / Faites / Prévues et zoom sur la randonnée sélectionnée.
- Export PDF : une fenêtre permet de choisir jusqu'à 6 photos, de les réordonner par glisser-déposer ou de revenir à la sélection automatique.
- Liste : écrans illustrés quand il n'y a aucune randonnée ou aucun résultat.

### Bugs corrigés
- Export PDF : les photos choisies sont bien transmises au PDF.
- Profil d'altitude : les étiquettes sont placées hors de la courbe et des axes.
- Fiche d'une randonnée : la grille des indicateurs retrouve ses deux colonnes.

### Modifié
- Application : renommée WildHiki.
- Fiche d'une randonnée : bannière photo en en-tête, cartes de chiffres redessinées, informations regroupées dans un bloc illustré, icône de météo colorée, photos sans bordure avec zoom au survol et miniatures arrondies.
- Profil d'altitude : présentation modernisée.
- Liste : sélection en vert, filtre segmenté, icônes colorées, valeurs alignées, cotation plus fiable sur les vignettes, navigation au clavier rétablie.
- Formulaire : champs et boutons harmonisés avec la fiche, survol vert.
- Bilan : couleurs harmonisées avec le thème de l'app.
- Visionneuse : photos chargées en arrière-plan et préchargées, fondu entre les photos, photo de couverture, panneau d'informations et raccourcis.
- Export PDF : mise en page refaite.
- Barre de recherche et icônes cliquables : survol vert.
- Code : ligne de liste déplacée dans `HikeRow.swift`, état de la visionneuse regroupé dans `MediaViewerModel`, images de la visionneuse mises en cache (`NSCache`), code inutilisé retiré.

## [1.1.0] - 2026-12-18

### Bugs corrigés
- Formulaire : le bouton Marmottes n'apparaissait que si une randonnée avait déjà des accompagnants.
- Formulaire : l'ordre des suggestions d'accompagnants changeait quand on activait un bouton ; il est maintenant stable (le plus fréquent d'abord, puis l'ordre alphabétique).
- Carte d'une randonnée : afficher ou masquer les repères kilométriques ne recentre plus la carte et n'annule plus le zoom.
- Fiche d'une randonnée : un dossier ou un fichier non média déposé sur la fiche n'est plus copié tel quel ; seules les photos et vidéos sont ajoutées, et les dossiers sont ouverts.
- Fiche d'une randonnée : le tri par date de prise de vue ne fige plus l'interface avec beaucoup de photos.
- Restauration d'un zip : la décompression ne peut plus rester bloquée quand `ditto` produit beaucoup de messages d'erreur.
- Visionneuse : après la suppression d'un média, la vidéo affichée ne redémarre plus.
- Visionneuse : après une suppression, la bande de miniatures n'affiche plus l'image d'un autre fichier.
- Suppression d'une randonnée : le dossier de photos n'est plus mis à la corbeille s'il est utilisé par une autre randonnée.
- Import de médias : un fichier portant le même nom qu'un fichier existant est ajouté sous un nom numéroté au lieu d'être ignoré.
- Choix d'un fichier GPX : un GPX différent portant le même nom qu'un GPX existant est ajouté sous un nom numéroté au lieu d'être lié au mauvais tracé, et un échec de copie est signalé.

### Modifié
- Aide : précisions sur les doublons et sur les dossiers partagés.
- Cotation : liste, niveaux et couleurs regroupés dans `Cotation.swift` ; fonctions globales supprimées. `Cotation.basic` remplace les listes de niveaux écrites en dur.
- Météo : déduction du temps et boutons rapides centralisés dans `Weather.swift`.
- Formatage : nombres, dates, mois abrégés et coordonnées centralisés dans `Formatting.swift`. Le profil d'altitude, le bilan et la visionneuse l'utilisent.
- Visionneuse : la date de prise de vue s'affiche avec le même format que les sauvegardes manuelles (peut différer légèrement de l'ancien).
- `GPX.swift` : nom du pas du profil clarifié et imports réduits à Foundation et CoreLocation. Les calculs ne changent pas.
- `Models.swift` renommé `Hike.swift`.

## [1.0.0] - 2026-12-13
- Première version.