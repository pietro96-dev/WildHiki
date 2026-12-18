## [Non publié]

### Modifié
- Cotation : liste, niveaux et couleurs regroupés dans `Cotation.swift` ; fonctions globales supprimées. `Cotation.basic` remplace les listes de niveaux écrites en dur.
- Météo : déduction du temps et boutons rapides centralisés dans `Weather.swift`.
- Formatage : nombres, dates, mois abrégés et coordonnées centralisés dans `Formatting.swift`. Le profil d'altitude, le bilan et la visionneuse l'utilisent.
- Visionneuse : la date de prise de vue s'affiche avec le même format que les sauvegardes manuelles (peut différer légèrement de l'ancien).
- `GPX.swift` : nom du pas du profil clarifié et imports réduits à Foundation et CoreLocation. Les calculs ne changent pas.
- `Models.swift` renommé `Hike.swift`.

## [1.0.0] - 2026-12-13
- Première version.