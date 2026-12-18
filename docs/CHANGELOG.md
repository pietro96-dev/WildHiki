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