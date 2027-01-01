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
            HelpText("WildHiki est ton carnet de randonnées : chaque randonnée a une fiche avec ses chiffres, sa carte, son profil d'altitude, ses photos et ses remarques. Tout est enregistré automatiquement sur ton Mac, dans **Documents/MesRandos**.")
            HelpStep(1, "Clique sur **Nouvelle randonnée** en haut de la fenêtre (ou ⌘N).")
            HelpStep(2, "Si tu as le fichier GPX, choisis-le : l'app propose de remplir le départ, l'arrivée, la distance, les dénivelés et la durée en un clic (bouton **Appliquer**).")
            HelpStep(3, "Donne un nom à la randonnée. C'est la seule information obligatoire.")
            HelpStep(4, "Clique sur **Enregistrer** (ou Entrée). La randonnée apparaît dans la liste à gauche.")
            HelpText("Pour une sortie pas encore faite, choisis le statut **Prévue** dans le formulaire : elle apparaît dans la section « Prévues » et un bouton **Marquer comme faite** s'affiche sur sa fiche. Si sa date est dans le futur, elle passe à aujourd'hui.")
        }
    }
    
    private var formPage: some View {
        HelpPage(title: "Créer et modifier", icon: "square.and.pencil") {
            HelpText("Pour modifier une randonnée existante : sélectionne-la puis clique sur **Modifier** (ou ⌘E). Un clic droit sur la liste propose aussi Modifier et Supprimer.")
            HelpBullet("**Fichier GPX** : il est copié dans MesRandos/GPX. Si les valeurs du GPX diffèrent de ce que tu as saisi, un encadré les affiche avec le bouton **Appliquer**. La durée proposée vient des heures du GPX : elle inclut les pauses, donc elle peut être plus longue que ton temps de marche. Si le fichier contient à la fois une trace et une route, seule la trace est lue.")
            HelpBullet("**Cotation** : échelle CAS de T1 à T6. Couleurs : jaune pour T1, rouge pour T2 et T3, bleu pour T4 et plus.")
            HelpBullet("**Statut** : *Faite* ou *Prévue*. Une randonnée prévue n'a pas encore de marmottes ni de météo à noter.")
            HelpBullet("**Nom de la randonnée** : il est obligatoire. Les espaces au début et à la fin sont retirés, et un nom fait seulement d'espaces est refusé. Les caractères « / » et « : » ne peuvent pas figurer dans le nom d'un dossier : l'app les remplace automatiquement et te le signale dans le formulaire.")
            HelpBullet("**Départ et arrivée** : coordonnées au format « latitude, longitude ». Les parenthèses sont facultatives et tu peux écrire les décimales avec un point ou une virgule (par exemple 46,330880, 7,290696). Si le texte n'est pas reconnu, un message orange sous le champ rappelle le format. Elles servent pour la carte globale. Tu peux aussi laisser ces champs vides.")
            HelpBullet("**Distance et dénivelés** : tu peux écrire un point ou une virgule. Les valeurs sont toujours positives : un signe « - » est ignoré.")
            HelpBullet("**Météo** : écris librement ou clique sur les boutons proposés.")
            HelpBullet("**Marmottes** : dans la carte **Animaux**, choisis *Observées* ou *Non vues*. Ça apparaît sur la fiche et dans le PDF.")
            HelpBullet("**Remarque** : tape « - » puis espace (ou clique sur **Liste à puces**) pour créer une liste. Entrée continue la liste, Entrée sur une puce vide la termine.")
            HelpText("**Photos et vidéos**")
            HelpBullet("Le champ **Dossier photos** contient seulement le nom du dossier, pas un chemin. Il est créé dans MesRandos/Medias. Laisse-le vide pour utiliser le nom proposé. Renommer la randonnée ne renomme pas ce dossier : il garde son nom.")
            HelpBullet("Sous le champ, glisse tes photos, tes vidéos ou un dossier entier dans la zone en pointillés, ou clique sur **Ajouter…**. Les fichiers sont copiés dans le dossier de la randonnée ; si un fichier du même nom existe déjà, la copie reçoit un numéro au lieu de le remplacer. Renseigne d'abord le nom de la randonnée.")
            HelpBullet("La **croix** sur une vignette retire le fichier de la grille. Un fichier que tu viens d'ajouter part tout de suite à la Corbeille ; un fichier qui existait déjà ne part à la Corbeille que quand tu cliques sur **Enregistrer** : avec **Annuler**, il reste en place. L'**étoile** choisit la photo de couverture, utilisée dans la liste et dans le PDF. Un second clic sur l'étoile revient à la couverture automatique.")
            HelpBullet("**Annuler** (ou Échap) : si tu as modifié quelque chose (un champ, ou une photo ajoutée ou retirée), l'app demande confirmation avant d'abandonner. Sans modification, le formulaire se ferme directement. En abandonnant, les fichiers ajoutés pendant cette session partent à la Corbeille.")
            HelpText("Avant d'enregistrer, l'app te prévient si une randonnée faite a une durée ou une distance à zéro. Tu peux enregistrer quand même. En revanche, une randonnée faite ne peut pas avoir une date dans le futur : le bouton **Enregistrer** reste grisé tant que tu n'as pas corrigé la date ou choisi le statut **Prévue**.")
        }
    }
    
    private var detailPage: some View {
        HelpPage(title: "La fiche d'une randonnée", icon: "doc.text.image") {
            HelpBullet("**Infos** : les coordonnées de départ et d'arrivée ont un bouton pour les afficher dans Plans et un bouton pour les copier ; si elles sont vides, ces lignes n'apparaissent pas. Le lien du topo s'ouvre dans ton navigateur et peut aussi être copié.")
            HelpBullet("**Carte** : trois styles (Plan, swisstopo, Sentiers). Les boutons à droite agrandissent la carte, la recentrent, affichent ou masquent les repères kilométriques (avec l'heure de passage si le GPX en contient), ouvrent le départ dans Plans ou lancent l'itinéraire à pied jusqu'au départ.")
            HelpBullet("**Grande carte** : le bouton d'agrandissement ouvre une fenêtre avec la carte et le profil d'altitude. Survole le tracé pour voir le kilomètre, l'altitude et l'heure ; le sommet est indiqué sur la carte. Échap ferme la fenêtre.")
            HelpBullet("**Profil d'altitude** : survole le graphique pour voir l'altitude et la position correspondante sur la carte. Le point le plus haut est en rouge et le plus bas en bleu.")
            HelpBullet("**Photos et vidéos** : clique sur une vignette pour l'agrandir. Le curseur règle la taille des vignettes et le sélecteur trie par nom ou par date de prise de vue.")
            HelpBullet("**Visionneuse** : ← et → passent d'un média à l'autre, le pincement, le double-clic ou les touches + et − zooment sur une photo, **I** affiche les informations du fichier, l'étoile définit la couverture, ⌘⌫ met le fichier à la corbeille, Espace lance ou arrête une vidéo et Échap ferme la fenêtre.")
            HelpBullet("Tu peux glisser des fichiers directement sur la fiche pour les ajouter, ou utiliser **Ajouter…**.")
            HelpBullet("**Clic droit sur une vignette** : définir comme photo de couverture (étoile jaune) ou mettre à la corbeille.")
            HelpBullet("**Ouvrir le dossier** ouvre le dossier des médias dans le Finder.")
            HelpBullet("La barre d'outils propose **Modifier**, **Exporter en PDF** et **Supprimer**.")
        }
    }
    
    private var listPage: some View {
        HelpPage(title: "Liste, recherche et filtres", icon: "list.bullet") {
            HelpBullet("La liste regroupe les randonnées par année, avec les randonnées prévues en haut. Clique sur la liste, puis utilise ↑ et ↓ pour passer d'une randonnée à l'autre.")
            HelpBullet("**Rechercher** (⌘F) cherche dans le nom, le canton, les accompagnants et la remarque, sans tenir compte des majuscules ni des accents. En écrivant « marmotte », la liste affiche aussi les randonnées où tu as vu des marmottes.")
            HelpBullet("Le sélecteur **Toutes / Faites / Prévues** filtre par statut.")
            HelpBullet("Le menu **Trier et filtrer** change l'ordre (date, distance, dénivelé, durée, nom) et filtre par difficulté et par canton. L'icône est pleine quand un de ces filtres est actif. **Réinitialiser les filtres** les enlève tous, y compris le statut.")
            HelpBullet("Quand tu ouvres une randonnée depuis la carte globale ou que tu en crées une, et qu'un filtre ou une recherche la cache, les filtres sont enlevés automatiquement pour qu'elle apparaisse dans la liste.")
            HelpBullet("Le compteur « 12 / 40 » indique combien de randonnées sont affichées sur le total.")
            HelpBullet("**Supprimer** (⌘⌫) demande confirmation et te laisse choisir de garder ou de mettre à la corbeille les photos, vidéos et GPX. Un dossier de photos ou un GPX utilisé aussi par une autre randonnée est toujours conservé. Si la mise à la corbeille est impossible, la randonnée n'est pas supprimée et l'app t'explique pourquoi.")
        }
    }
    
    private var mapPage: some View {
        HelpPage(title: "Carte et bilan", icon: "map") {
            HelpText("**Carte globale** (icône carte à droite de la recherche)")
            HelpBullet("Elle affiche tous les tracés GPX, colorés selon la cotation. Les randonnées prévues sont en pointillés.")
            HelpBullet("Chaque point de départ a une épingle. Il vient du GPX ou, à défaut, des coordonnées de la fiche (point ou virgule décimale). Si plusieurs randonnées partent du même endroit (à moins de 150 m), l'épingle est violette avec leur nombre. Les randonnées sans position sont comptées « sans position » en haut de la fenêtre.")
            HelpBullet("Clique sur une épingle : la carte zoome sur les randonnées de ce départ et une carte en liste les détaille. Survole une ligne pour mettre son tracé en évidence, puis clique dessus pour ouvrir sa fiche.")
            HelpBullet("Le menu **Période** filtre par année, le sélecteur **Toutes / Faites / Prévues** filtre par statut, et le bouton cible recentre la carte.")
            HelpBullet("L'icône **i** (ou la touche I) affiche la légende des couleurs et des symboles.")
            HelpText("**Bilan** (icône graphique)")
            HelpBullet("Statistiques de tes randonnées **faites** : nombre de sorties, distance, dénivelé et durée totaux, records, et répartition par difficulté.")
            HelpBullet("Le menu **Période** limite le bilan à une année. Le graphique choisit entre distance et dénivelé, par année ou par mois ; survole une barre pour mettre sa valeur en avant.")
        }
    }
    
    private var pdfPage: some View {
        HelpPage(title: "Export PDF", icon: "doc.richtext") {
            HelpText("Sélectionne une randonnée, puis clique sur l'icône **document** de la barre d'outils.")
            HelpStep(1, "Si la randonnée a des photos, une fenêtre te laisse choisir celles du PDF : 6 au maximum. Clique sur une photo pour l'ajouter ou la retirer.")
            HelpStep(2, "Dans l'aperçu à gauche, glisse les photos pour changer leur ordre ou leur place. La **croix** retire une photo, **Par défaut** revient à la sélection automatique (couverture en premier) et **Tout retirer** exporte sans photos.")
            HelpStep(3, "Clique sur **Exporter en PDF…**, choisis où l'enregistrer : le fichier s'affiche ensuite dans le Finder.")
            HelpBullet("**Première page** : chiffres clés, infos (météo, accompagnants, marmottes, départ et arrivée s'ils sont renseignés, topo), carte swisstopo avec le tracé, profil d'altitude avec repères d'altitude, et remarque.")
            HelpBullet("Une remarque longue passe sur une page dédiée pour ne jamais être coupée.")
            HelpBullet("**Page photos** : les photos choisies, dans l'ordre que tu as défini.")
            HelpBullet("La carte est téléchargée au moment de l'export : une connexion Internet est nécessaire pour qu'elle apparaisse.")
            HelpBullet("Si la carte n'a pas pu être téléchargée (pas de connexion, GPX illisible, randonnée hors de Suisse) ou si une photo est illisible, le PDF est quand même créé et une alerte **PDF créé, avec une réserve** t'explique ce qui manque.")
        }
    }
    
    private var backupPage: some View {
        HelpPage(title: "Sauvegardes et données", icon: "externaldrive") {
            HelpText("Tes données sont dans **Documents/MesRandos** : le fichier randos.json (la liste), et les dossiers Medias, GPX et Sauvegardes. L'icône disque au-dessus de la liste ouvre le menu des sauvegardes.")
            HelpBullet("**Copie automatique** : une copie de randos.json est faite chaque jour, à l'ouverture de l'app, et aussi quand tu y reviens après un changement de jour. Les 7 plus récentes sont gardées. Si la copie ne peut pas être créée, l'app te le signale.")
            HelpBullet("**Exporter une sauvegarde complète (zip)** : c'est la sauvegarde manuelle. Elle contient tout : la liste, les photos, les vidéos et les GPX. Tu choisis où l'enregistrer, en dehors du dossier MesRandos, et l'app ne la supprime jamais. Si tu remplaces un zip existant, l'ancien n'est remplacé qu'une fois le nouveau terminé. Fais-le de temps en temps et garde le zip ailleurs que sur ton Mac.")
            HelpBullet("Les anciennes copies manuelles de la liste, faites avec une version antérieure à la 1.3.0, restent proposées dans le menu des copies et ne sont jamais supprimées.")
            HelpBullet("Pendant une sauvegarde ou une restauration, un message de progression s'affiche et les boutons et raccourcis qui modifient les randonnées sont désactivés jusqu'à la fin.")
            HelpBullet("Si randos.json est illisible, l'app ne l'écrase pas et te propose de restaurer la dernière sauvegarde valide ou de reconstituer la liste depuis tes GPX et tes dossiers de médias.")
            HelpBullet("Tant que les données n'ont pas pu être chargées, une bannière orange **Données non chargées** s'affiche au-dessus de la liste : rien n'est enregistré, et le bouton **Réparer…** rouvre les options de récupération.")
            HelpBullet("Si l'enregistrement devient impossible (disque plein, dossier inaccessible), une bannière orange **Enregistrement impossible** s'affiche. Les modifications, les imports de photos et de GPX et les suppressions sont refusés, pour que l'app ne montre jamais autre chose que ce qui est enregistré. Tu peux continuer à consulter tes randonnées et à exporter un PDF ou un zip. Une fois le problème réglé, le bouton **Réessayer** lève le blocage.")
        }
    }
    
    private var shortcutsPage: some View {
        HelpPage(title: "Raccourcis clavier", icon: "command") {
            VStack(alignment: .leading, spacing: 8) {
                ShortcutRow(keys: "⌘N", label: "Nouvelle randonnée")
                ShortcutRow(keys: "⌘F", label: "Rechercher")
                ShortcutRow(keys: "⌘E", label: "Modifier la randonnée sélectionnée")
                ShortcutRow(keys: "⌘⌫", label: "Supprimer la randonnée sélectionnée (avec confirmation). Si la mise à la corbeille est impossible, la randonnée n'est pas supprimée et l'app t'explique pourquoi.")
                ShortcutRow(keys: "↑ ↓", label: "Passer à la randonnée précédente ou suivante (liste active)")
                ShortcutRow(keys: "⌘?", label: "Ouvrir cette aide")
                Divider().padding(.vertical, 4)
                ShortcutRow(keys: "Entrée", label: "Enregistrer (dans le formulaire)")
                ShortcutRow(keys: "Échap", label: "Annuler et fermer (formulaire, cartes, visionneuse, fenêtres). Le formulaire demande confirmation si tu as modifié quelque chose.")
                Divider().padding(.vertical, 4)
                ShortcutRow(keys: "← →", label: "Média précédent ou suivant (visionneuse)")
                ShortcutRow(keys: "+ −", label: "Zoomer ou dézoomer sur une photo (visionneuse)")
                ShortcutRow(keys: "Espace", label: "Lecture ou pause d'une vidéo (visionneuse)")
                ShortcutRow(keys: "I", label: "Informations du fichier (visionneuse) ou légende (carte globale)")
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
