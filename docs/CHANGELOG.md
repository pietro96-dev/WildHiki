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