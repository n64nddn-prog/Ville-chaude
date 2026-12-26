# Ville Chaude

## Jouer (HTML)
Ouvre `index.html` dans un navigateur.

## Compiler avec GitHub (sans installer d'outils)
1. Crée un dépôt GitHub et envoie tout le contenu de ce dossier, y compris `.github`.
2. Onglet Actions > "Compiler APK et IPA" > Run workflow.
3. Télécharge VilleChaude-APK et VilleChaude-IPA en bas de la page du run.

## Compiler sur ton ordi
- APK : ouvre le dossier `android` dans Android Studio > Build > Build APK(s).
- IPA (Mac requis) : `cd ios && xcodegen generate`, puis ouvre le projet dans Xcode.

## Installation
- APK : autorise les sources inconnues. C'est un APK de test (debug).
- IPA : elle n'est PAS signée. Signe-la avec Sideloadly ou AltStore avec ton identifiant Apple.

Si tu modifies le jeu, change `index.html` à la racine (GitHub le recopie ; en local, copie-le
dans `android/app/src/main/assets/` et `ios/web/`).
