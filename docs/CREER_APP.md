# Randonnée — Créer et installer l'application (.app)

*Mémo rédigé le 9 décembre 2026.*

Ce document explique comment compiler l'application pour obtenir `Randonnée.app`. Les commandes sont à copier-coller dans le Terminal sous MacOs.

## 1. Avant de commencer

1. Vérifier que l'app compile et fonctionne : nettoyer avec ⇧⌘K, compiler avec ⌘B, puis faire un essai complet.
2. Augmenter la version : cible > *General* > **Version** (et **Build**).
3. Faire une copie du dossier du projet, et exporter une sauvegarde complète au format zip depuis l'app.

## 2. Méthode A : avec Xcode

1. Dans le menu, choisir **Product > Archive**.
2. Dans l'Organizer, cliquer sur **Distribute App**, puis sur **Custom > Copy App**.
3. Choisir un dossier de destination. Le fichier `Randonnée.app` y est créé.

Autre accès : clic droit sur l'archive > *Afficher dans le Finder*, puis clic droit sur le `.xcarchive` > *Afficher le contenu du paquet* > `Products/Applications`.

À éviter : « Direct Distribution », qui exige un compte Apple Developer payant.

## 3. Méthode B : en Terminal

Lancer une compilation Release. Le `.app` se trouve ensuite dans `build/Build/Products/Release/`.

```bash
cd ~/chemin/vers/le/projet
xcodebuild -project "Randonnée.xcodeproj" -scheme "Randonnée" \
  -configuration Release -derivedDataPath build build
```

Si la commande signale un schéma introuvable, afficher les schémas disponibles avec `xcodebuild -list -project "Randonnée.xcodeproj"`.

## 4. Emballer l'app

### Zip (recommandé)

`ditto` conserve mieux la signature qu'un `zip` classique :

```bash
cd build/Build/Products/Release
ditto -c -k --keepParent "Randonnée.app" ~/Desktop/Randonnee.zip
```

Alternative : clic droit sur `Randonnée.app` > *Compresser*.

### DMG (facultatif)

```bash
mkdir -p ~/Desktop/dmg && cp -R "Randonnée.app" ~/Desktop/dmg/
hdiutil create -volname "Randonnée" -srcfolder ~/Desktop/dmg \
  -ov -format UDZO ~/Desktop/Randonnee.dmg
```

`hdiutil create` est signalé comme obsolète dans macOS 27, avec `diskutil image` comme remplaçant. Le zip est donc plus sûr.

## 5. Installer sur un autre Mac

L'app est signée « Sign to Run Locally » et **n'est pas notarisée** : macOS la bloque au premier lancement.

1. Copier `Randonnée.app` dans **Applications**.
2. Essayer de l'ouvrir : macOS refuse.
3. Ouvrir **Réglages Système > Confidentialité et sécurité** et cliquer sur **Ouvrir quand même**.
4. Autoriser l'accès au dossier **Documents** : l'app y enregistre ses données dans `~/Documents/MesRandos/`.

## 6. Mise à jour

Remplacer l'app dans **Applications** : les données ne sont pas modifiées. Incrémenter la version à chaque livraison.