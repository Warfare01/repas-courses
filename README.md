# Repas et courses

Application Flutter, en français, pour planifier les repas de la semaine et
obtenir une liste de courses triée par rayon.

- Fonctionne sans internet, sans compte et sans serveur.
- Un seul code source : Android, iOS, Windows, macOS, Linux et web.
- Les données restent sur l'appareil (`shared_preferences`).

## Écrans

- **Semaine** : 7 jours et 3 repas par jour, navigation entre les semaines,
  résumé du nombre de repas, vidage de la semaine.
- **Plats** : 60 plats d'exemple modifiables, recherche, formulaire complet
  (ingrédients, quantités, unités, rayon, catégorie, étapes).
- **Courses** : lignes groupées par rayon, rayons réordonnables, cases à cocher,
  cumul des ingrédients identiques, articles ajoutés à la main, partage en texte.
- **Réglages** : nombre de portions, ordre des rayons, rappel hebdomadaire,
  transferts, mode sombre.

## Télécharger la version 1.0

Les fichiers installables sont sur la page
[Releases](https://github.com/Warfare01/repas-courses/releases/latest) :

- `repas-courses-1.0-android.apk` : application Android.
- `repas-courses-1.0-web.zip` : version web hors ligne, à décompresser.

## Télécharger et installer

### Android (fichier APK)

Le fichier est aussi dans le dépôt :
[dist/repas-courses-android.apk](dist/repas-courses-android.apk).

1. Ouvrir la page [Releases](https://github.com/Warfare01/repas-courses/releases/latest)
   et télécharger `repas-courses-1.0-android.apk`.
2. Copier le fichier sur le téléphone (câble USB, ou téléchargement direct).
3. Ouvrir le fichier depuis le téléphone.
4. Si Android le demande, autoriser l'installation depuis cette source, puis
   appuyer sur **Installer**.
5. Ouvrir **Repas et courses**.

Android 7.0 ou plus récent (API 24). L'application demande l'autorisation des
notifications seulement quand le rappel est activé.

Remarque : ce fichier est signé avec la clé de débogage de Flutter. Il
s'installe très bien, mais il faut créer une clé de signature avant une
publication sur le Play Store.

### Windows (fichier EXE)

Le fichier n'est pas dans la version 1.0. Le build Windows a besoin de deux
éléments sur la machine de compilation : le mode développeur Windows (les
plugins Flutter utilisent des liens symboliques) et le composant C++ ATL de
Visual Studio. Voir « Construire le fichier EXE » plus bas.

Quand le dossier est produit, il contient `repas_courses.exe`, les DLL et le
dossier `data`. Pour l'installer :

1. Copier le dossier complet sur l'ordinateur, ou décompresser le `.zip`.
2. Garder tous les fichiers ensemble : le `.exe` ne marche pas tout seul.
3. Double-cliquer sur `repas_courses.exe`.
4. Si Windows SmartScreen affiche un avertissement : **Informations
   complémentaires**, puis **Exécuter quand même**.

Les données sont enregistrées dans le profil Windows, donc une mise à jour se
fait en remplaçant le dossier sans perdre les plats et les repas. Pour une
entrée dans le menu Démarrer, faire un clic droit sur `repas_courses.exe` puis
**Créer un raccourci**.

## Construire le fichier EXE (Windows)

Prérequis :

- Visual Studio 2022 avec « Développement Desktop en C++ ».
- Mode développeur Windows : **Paramètres**, **Système**, **Pour les
  développeurs**, puis activer **Mode développeur**. Sans ce réglage, le build
  s'arrête sur « Building with plugins requires symlink support ».

```bash
flutter build windows --release
```

Le résultat est dans `build/windows/x64/runner/Release/`. Pour en faire un
fichier à partager :

```bash
cd build/windows/x64/runner
tar -a -c -f repas-courses-windows.zip Release
```

## Version web

```bash
flutter build web --release --no-web-resources-cdn
```

Pour la version prête à partager, le fichier
`repas-courses-1.0-web.zip` de la page Releases contient déjà ce dossier.

Le dossier `build/web` est autonome : CanvasKit et la police Roboto sont
embarqués, donc la version web fonctionne hors ligne après la première visite.

Pour la servir en local :

```bash
cd build/web
python -m http.server 8080
```

Puis ouvrir `http://127.0.0.1:8080`.

Pour l'ajouter à l'écran d'accueil d'un téléphone, la page doit être servie en
HTTPS (ou en localhost) : dans Chrome, menu ⋮ puis « Ajouter à l'écran
d'accueil ». Sur iPhone, Safari : bouton Partager puis « Sur l'écran
d'accueil ».

## Prérequis de développement

- Flutter 3.50 ou plus récent (`flutter --version`).
- Pour Android : Android SDK, plateforme 37 et build-tools à jour.
- Pour iOS et macOS : Mac avec Xcode.
- Pour Linux : `clang`, `cmake`, `ninja-build`, `libgtk-3-dev` et `libnotify`.

Puis, dans le dossier du projet :

```bash
flutter pub get
```

## Lancer sur un téléphone Android en développement

1. Activer le mode développeur et le débogage USB sur le téléphone.
2. Brancher le téléphone, puis vérifier la détection :

   ```bash
   flutter devices
   ```

3. Lancer l'application sur le téléphone :

   ```bash
   flutter run -d <identifiant-appareil>
   ```

Pour reconstruire le fichier installable :

```bash
flutter build apk --release
```

Gradle installe tout seul la plateforme Android 37 demandée par les plugins
(les licences du SDK doivent être acceptées). Le fichier se trouve dans
`build/app/outputs/flutter-apk/app-release.apk`.

## Autres plateformes

```bash
flutter build macos
flutter build linux
```

## Notifications

Le rappel est planifié sur l'appareil (aucun serveur). Sur Android 13 et plus,
l'application demande l'autorisation au moment d'activer le rappel. Si les
notifications sont bloquées, l'écran Réglages affiche le message et le bouton
« Ouvrir les réglages » (Android, Windows). Dans le navigateur, les rappels ne
sont pas disponibles : l'écran Réglages l'indique.

## Transfert entre appareils

- **Exporter un fichier** / **Importer un fichier** : fichier JSON.
- **Copier en texte** / **Coller du texte** : plan et liste lisibles, avec une
  ligne `REPAS-CODE:` qui permet de tout réimporter.
- **Afficher un QR code** : QR code de la liste de courses de la semaine.

À l'import, l'application demande toujours « Remplacer » ou « Fusionner ».

L'application ne se synchronise pas toute seule. Un export est nécessaire pour
transférer les données.

## Tests

```bash
flutter analyze
flutter test
```

## Structure du projet

- `lib/models.dart` : modèles, unités, conversions, semaines.
- `lib/shopping.dart` : cumul des ingrédients, groupes par rayon, textes.
- `lib/store.dart` : état de l'application, sauvegarde, import et export.
- `lib/sample_dishes.dart` : les 60 plats d'exemple.
- `lib/services/` : fichiers, QR code, rappels.
- `lib/screens/` : Semaine, Plats, Courses, Réglages.
- `test/` : tests des conversions, du cumul, de l'import et de l'interface.
- `dist/` : fichiers installables (APK).
