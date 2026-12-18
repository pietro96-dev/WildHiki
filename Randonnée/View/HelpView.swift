import SwiftUI

private enum HelpTopic: String, CaseIterable, Identifiable {
    case start, form, detail, list, map, pdf, backup, shortcuts
    var id: String { rawValue }

    var title: String {
        switch self {
        case .start: return "Premiers pas"
        case .form: return "Créer et modifier"
        case .detail: return "La fiche d'une randonnée"
        case .list: return "Liste, recherche et filtres"
        case .map: return "Carte et bilan"
        case .pdf: return "Export PDF"
        case .backup: return "Sauvegardes et données"
        case .shortcuts: return "Raccourcis clavier"
        }
    }

    var icon: String {
        switch self {
        case .start: return "flag"
        case .form: return "square.and.pencil"
        case .detail: return "doc.text.image"
        case .list: return "list.bullet"
        case .map: return "map"
        case .pdf: return "doc.richtext"
        case .backup: return "externaldrive"
        case .shortcuts: return "command"
        }
    }
}

struct HelpView: View {
    @State private var topic: HelpTopic? = .start

    var body: some View {
        NavigationSplitView {
            List(selection: $topic) {
                ForEach(HelpTopic.allCases) { t in
                    Label(t.title, systemImage: t.icon).tag(t)
                }
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 220)
        } detail: {
            ScrollView {
                page(for: topic ?? .start)
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minWidth: 780, minHeight: 520)
    }

    @ViewBuilder
    private func page(for t: HelpTopic) -> some View {
        switch t {
        case .start: startPage
        case .form: formPage
        case .detail: detailPage
        case .list: listPage
        case .map: mapPage
        case .pdf: pdfPage
        case .backup: backupPage
        case .shortcuts: shortcutsPage
        }
    }

    // MARK: Pages

    private var startPage: some View {
        HelpPage(title: "Premiers pas", icon: "flag") {
            HelpText("Randonnée est ton carnet de randonnées : chaque randonnée a une fiche avec ses chiffres, sa carte, son profil d'altitude, ses photos et ses remarques. Tout est enregistré automatiquement sur ton Mac, dans **Documents/MesRandos**.")
            HelpStep(1, "Clique sur **Nouvelle randonnée** en haut de la fenêtre (ou ⌘N).")
            HelpStep(2, "Si tu as le fichier GPX, choisis-le : l'app propose de remplir le départ, l'arrivée, la distance, les dénivelés et la durée en un clic (bouton **Appliquer**).")
            HelpStep(3, "Donne un nom à la randonnée. C'est la seule information obligatoire.")
            HelpStep(4, "Clique sur **Enregistrer** (ou Entrée). La randonnée apparaît dans la liste à gauche.")
            HelpText("Pour une sortie pas encore faite, active **Prévue (pas encore faite)** : elle apparaît dans la section « Prévues » et un bouton **Marquer comme faite** s'affiche sur sa fiche.")
        }
    }

    private var formPage: some View {
        HelpPage(title: "Créer et modifier", icon: "square.and.pencil") {
            HelpText("Pour modifier une randonnée existante : sélectionne-la puis clique sur **Modifier** (ou ⌘E). Un clic droit sur la liste propose aussi Modifier et Supprimer.")
            HelpBullet("**Fichier GPX** : il est copié dans MesRandos/GPX. Si les valeurs du GPX diffèrent de ce que tu as saisi, un encadré les affiche avec le bouton **Appliquer**.")
            HelpBullet("**Cotation** : échelle CAS de T1 à T6. Couleurs : jaune pour T1, rouge pour T2 et T3, bleu pour T4 et plus.")
            HelpBullet("**Départ et arrivée** : coordonnées au format « latitude, longitude ». Elles servent pour la carte globale.")
            HelpBullet("**Distance et dénivelés** : tu peux écrire un point ou une virgule.")
            HelpBullet("**Météo** : écris librement ou clique sur les boutons proposés.")
            HelpBullet("**Marmottes** : un interrupteur pour noter si tu en as vu. Ça apparaît sur la fiche et dans le PDF.")
            HelpBullet("**Remarque** : tape « - » puis espace (ou clique sur **Liste à puces**) pour créer une liste. Entrée continue la liste, Entrée sur une puce vide la termine.")
            HelpText("**Photos et vidéos**")
            HelpBullet("Le champ **Dossier photos** contient seulement le nom du dossier, pas un chemin. Il est créé dans MesRandos/Medias. Laisse-le vide pour utiliser le nom proposé.")
            HelpBullet("Sous le champ, glisse tes photos, tes vidéos ou un dossier entier dans la zone en pointillés, ou clique sur **Ajouter…**. Les fichiers sont copiés dans le dossier de la randonnée ; si un fichier du même nom existe déjà, la copie reçoit un numéro au lieu de le remplacer. Renseigne d'abord le nom de la randonnée.")
            HelpBullet("La **croix** sur une vignette retire le fichier de la grille. Il ne part à la Corbeille que quand tu cliques sur **Enregistrer** : avec **Annuler**, il reste en place. L'**étoile** choisit la photo de couverture, utilisée dans la liste et dans le PDF. Un second clic sur l'étoile revient à la couverture automatique.")
            HelpBullet("**Annuler** met à la corbeille les fichiers que tu viens d'ajouter pendant cette session.")
            HelpText("Avant d'enregistrer, l'app te prévient si une randonnée faite a une durée ou une distance à zéro, ou si sa date est dans le futur. Tu peux enregistrer quand même.")
        }
    }

    private var detailPage: some View {
        HelpPage(title: "La fiche d'une randonnée", icon: "doc.text.image") {
            HelpBullet("**Carte** : trois styles (Plan, swisstopo, Sentiers). Les boutons à droite recentrent la carte, affichent ou masquent les repères kilométriques, ouvrent le départ dans Plans ou lancent l'itinéraire à pied jusqu'au départ.")
            HelpBullet("**Profil d'altitude** : survole le graphique pour voir l'altitude et la position correspondante sur la carte.")
            HelpBullet("**Photos et vidéos** : clique sur une vignette pour l'agrandir. Le curseur règle la taille des vignettes et le sélecteur trie par nom ou par date de prise de vue.")
            HelpBullet("**Visionneuse** : ← et → passent d'un média à l'autre, le pincement ou le double-clic zoome sur une photo, ⌘⌫ met le fichier à la corbeille et Échap ferme la fenêtre.")
            HelpBullet("Tu peux glisser des fichiers directement sur la fiche pour les ajouter, ou utiliser **Ajouter…**.")
            HelpBullet("**Clic droit sur une vignette** : définir comme photo de couverture (étoile jaune) ou mettre à la corbeille.")
            HelpBullet("**Ouvrir le dossier** ouvre le dossier des médias dans le Finder.")
            HelpBullet("La barre d'outils propose **Modifier**, **Exporter en PDF** et **Supprimer**.")
        }
    }
    
    private var listPage: some View {
        HelpPage(title: "Liste, recherche et filtres", icon: "list.bullet") {
            HelpBullet("La liste regroupe les randonnées par année, avec les randonnées prévues en haut.")
            HelpBullet("**Rechercher** (⌘F) cherche dans le nom et le canton.")
            HelpBullet("Le menu **Trier et filtrer** change l'ordre (date, distance, dénivelé, durée, nom) et filtre par statut, difficulté et canton. L'icône est pleine quand un filtre est actif. **Réinitialiser les filtres** les enlève tous.")
            HelpBullet("Le compteur « 12 / 40 » indique combien de randonnées sont affichées sur le total.")
            HelpBullet("**Supprimer** (⌘⌫) demande confirmation et te laisse choisir de garder ou de mettre à la corbeille les photos, vidéos et GPX. Un dossier de photos ou un GPX utilisé aussi par une autre randonnée est toujours conservé.")
        }
    }

    private var mapPage: some View {
        HelpPage(title: "Carte et bilan", icon: "map") {
            HelpText("**Carte globale** (icône carte au-dessus de la liste)")
            HelpBullet("Elle affiche tous les tracés GPX, colorés selon la cotation. Les randonnées prévues sont en pointillés.")
            HelpBullet("Chaque point de départ a une épingle. Si plusieurs randonnées partent du même endroit (à moins de 150 m), l'épingle est violette avec leur nombre.")
            HelpBullet("Clique sur une épingle pour lister les randonnées de ce départ, puis clique sur une ligne pour ouvrir sa fiche.")
            HelpBullet("Le menu **Période** filtre par année, le bouton cible recentre la carte.")
            HelpText("**Bilan** (icône graphique)")
            HelpBullet("Statistiques de tes randonnées **faites** : nombre de sorties, distance, dénivelé et durée totaux, records, et répartition par difficulté.")
            HelpBullet("Le menu **Période** limite le bilan à une année. Le graphique choisit entre distance et dénivelé, par année ou par mois.")
        }
    }

    private var pdfPage: some View {
        HelpPage(title: "Export PDF", icon: "doc.richtext") {
            HelpText("Sélectionne une randonnée, puis clique sur l'icône **document** de la barre d'outils.")
            HelpBullet("**Première page** : chiffres clés, carte swisstopo avec le tracé, profil d'altitude avec repères d'altitude, et remarque.")
            HelpBullet("Une remarque longue passe sur une page dédiée pour ne jamais être coupée.")
            HelpBullet("**Page photos** : jusqu'à 6 photos, la photo de couverture en premier.")
            HelpBullet("La carte est téléchargée au moment de l'export : une connexion Internet est nécessaire pour qu'elle apparaisse.")
        }
    }

    private var backupPage: some View {
        HelpPage(title: "Sauvegardes et données", icon: "externaldrive") {
            HelpText("Tes données sont dans **Documents/MesRandos** : le fichier randos.json (la liste), et les dossiers Medias, GPX et Sauvegardes. L'icône disque au-dessus de la liste ouvre le menu des sauvegardes.")
            HelpBullet("**Sauvegarde automatique** : une copie de randos.json est faite chaque jour à l'ouverture. Les 14 plus récentes sont gardées.")
            HelpBullet("**Créer une sauvegarde maintenant** : copie la liste des randonnées (sans les photos, vidéos et GPX).")
            HelpBullet("**Exporter une sauvegarde complète (zip)** : tout est inclus. Fais-le de temps en temps et garde le zip ailleurs que sur ton Mac.")
            HelpBullet("**Restaurer** : depuis une sauvegarde de la liste ou depuis un zip. L'état d'avant est toujours gardé dans un fichier à part, et aucun fichier existant n'est écrasé.")
            HelpBullet("Si randos.json est illisible, l'app ne l'écrase pas et te propose de restaurer la dernière sauvegarde valide ou de reconstituer la liste depuis tes GPX et tes dossiers de médias.")
        }
    }

    private var shortcutsPage: some View {
        HelpPage(title: "Raccourcis clavier", icon: "command") {
            VStack(alignment: .leading, spacing: 8) {
                ShortcutRow(keys: "⌘N", label: "Nouvelle randonnée")
                ShortcutRow(keys: "⌘F", label: "Rechercher")
                ShortcutRow(keys: "⌘E", label: "Modifier la randonnée sélectionnée")
                ShortcutRow(keys: "⌘⌫", label: "Supprimer la randonnée sélectionnée (avec confirmation)")
                ShortcutRow(keys: "⌘?", label: "Ouvrir cette aide")
                Divider().padding(.vertical, 4)
                ShortcutRow(keys: "Entrée", label: "Enregistrer (dans le formulaire)")
                ShortcutRow(keys: "Échap", label: "Annuler et fermer (formulaire, carte, fenêtres)")
            }
        }
    }
}

// MARK: - Briques

private struct HelpPage<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: icon).font(.title.bold())
            content
        }
        .frame(maxWidth: 640, alignment: .leading)
    }
}

private struct HelpText: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text).fixedSize(horizontal: false, vertical: true)
    }
}

private struct HelpBullet: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("•").foregroundStyle(.tint)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct HelpStep: View {
    let number: Int
    let text: LocalizedStringKey
    init(_ number: Int, _ text: LocalizedStringKey) {
        self.number = number
        self.text = text
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number)")
                .font(.caption.bold())
                .frame(width: 20, height: 20)
                .background(Color.accentColor, in: Circle())
                .foregroundStyle(.white)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ShortcutRow: View {
    let keys: String
    let label: String

    var body: some View {
        HStack(spacing: 12) {
            Text(keys)
                .font(.system(.body, design: .monospaced).bold())
                .padding(.horizontal, 8).padding(.vertical, 3)
                .frame(minWidth: 70)
                .background(Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
            Text(label)
        }
    }
}
