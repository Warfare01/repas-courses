# Repas et courses

Application Flutter, en français, pour planifier les repas de la semaine et
obtenir une liste de courses triée par rayon.

- Fonctionne sans internet, sans compte et sans serveur.
- Un seul code source : Android, iOS, Windows, macOS, Linux et web.
- Les données restent sur l'appareil (`shared_preferences`).

## Écrans

- **Semaine** : 7 jours et 3 repas par jour, navigation entre les semaines,
  résumé du nombre de repas, remplissage automatique des repas vides, copie
  de la semaine précédente, vidage de la semaine.
- **Plats** : 60 plats d'exemple modifiables, recherche, filtres par catégorie
  et favoris, fiche recette (ingrédients et étapes), formulaire complet
  (ingrédients, quantités, unités, rayon, catégorie, étapes).
- **Courses** : lignes groupées par rayon, rayons réordonnables, cases à cocher,
  cumul des ingrédients identiques, articles ajoutés à la main, retrait d'une
  ligne, partage en texte.
- **Réglages** : nombre de portions, ordre des rayons, rappel hebdomadaire,
  transferts, synchronisation Wi-Fi, mode sombre.

## Sécurité et légèreté

- Les fichiers et textes importés sont limités à 5 Mo et leur contenu est
  nettoyé : noms coupés, quantités ramenées dans des bornes raisonnables,
  semaines et repas invalides ignorés, types inattendus remplacés par une
  valeur sûre.
- La synchronisation Wi-Fi chiffre chaque message (AES-256-GCM, PBKDF2
  210 000 tours, code à 8 chiffres), limite la taille des messages, refuse les
  requêtes venues d'un navigateur et bloque l'appareil qui se trompe pendant
  30 secondes après 5 codes faux. Seuls les échecs de déchiffrement comptent
  comme essais : une requête mal formée est refusée sans bloquer la réception.
  La réception n'écoute que sur une seule adresse locale (Wi-Fi ou câble).
- Rien n'est chiffré dans le stockage local ni dans les exports (fichier JSON,
  texte, QR code) : les données restent lisibles par quelqu'un qui accède au
  téléphone ou à l'ordinateur. Sur Android, les sauvegardes automatiques et le
  transfert vers un autre appareil sont désactivés dans le manifeste.
- Les écrans ne construisent que ce qui est visible, les notifications et les
  fuseaux horaires ne sont chargés que si un rappel est activé, et les
  sauvegardes sont regroupées pour éviter les écritures inutiles.

## Télécharger la version 1.0

Les fichiers installables sont sur la page
[Releases](https://github.com/Warfare01/repas-courses/releases/latest) :

- `repas-courses-v1.0-windows-setup.exe` : installeur Windows.
- `repas-courses-v1.0-android.apk` : application Android.
- `repas-courses-v1.0-macos.dmg` : application macOS.
- `repas-courses-v1.0-linux-x64.tar.gz` : application Linux.
- `repas-courses-v1.0-ios.ipa` : application iOS, non signée.
- `repas-courses-v1.0-web.zip` : version web hors ligne.

## Installer

### Windows (fichier EXE)

1. Télécharger `repas-courses-v1.0-windows-setup.exe`.
2. Double-cliquer sur le fichier.
3. Si Windows SmartScreen affiche un avertissement : **Informations
   complémentaires**, puis **Exécuter quand même**.
4. Suivre l'installeur : **Suivant**, puis **Installer**.
5. Lancer **Repas et courses** depuis le menu Démarrer.

Windows 10 ou 11, en 64 bits. L'installeur copie l'application, ajoute une
entrée dans le menu Démarrer et propose un raccourci sur le Bureau. Pour
désinstaller : **Paramètres**, **Applications**, **Repas et courses**,
**Désinstaller**. Les données restent dans le profil Windows.

### Android (fichier APK)

1. Télécharger `repas-courses-v1.0-android.apk`.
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

### macOS (fichier DMG)

1. Télécharger `repas-courses-v1.0-macos.dmg`.
2. Ouvrir le fichier, puis glisser **Repas et courses** dans **Applications**.
3. Premier lancement : clic droit sur l'application, puis **Ouvrir**.

L'application n'est pas signée par Apple. Sans le clic droit, macOS affiche un
message de sécurité et refuse le lancement.

### Linux (fichier TAR.GZ)

1. Télécharger `repas-courses-v1.0-linux-x64.tar.gz`.
2. Décompresser : `tar -xzf repas-courses-v1.0-linux-x64.tar.gz`.
3. Lancer `bundle/repas_courses`.

Les bibliothèques GTK 3 doivent être installées sur la machine.

### iOS (fichier IPA)

Le fichier `.ipa` n'est pas signé. iOS refuse une application non signée : il
faut une signature Apple (compte gratuit ou payant) et un outil comme AltStore,
SideStore ou Xcode pour l'installer sur un iPhone.

## Compilation automatique

Le fichier `.github/workflows/build.yml` construit les versions sur GitHub
Actions, sans machine locale :

- Android (APK), Windows (EXE et installeur Inno Setup), Linux (tar.gz), macOS
  (DMG) et iOS (IPA non signé).
- Les fichiers sont joints à la version GitHub (page Releases).

Pour lancer la compilation à la main : onglet **Actions**, **Construire les
versions**, **Run workflow**, puis un tag de version (par exemple `v1.0`). Un
envoi de tag `v1.0` déclenche aussi la compilation.

L'installeur Windows est décrit dans `installer/windows/repas_courses.iss`.

Sécurité de la chaîne : chaque action GitHub est épinglée sur un commit précis
(un commentaire donne le numéro de version). Le jeton n'a que le droit de
lecture, sauf pour le travail **publier** qui peut écrire la release. Une
release n'est publiée que si les cinq compilations réussissent.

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
`repas-courses-v1.0-web.zip` de la page Releases contient déjà ce dossier.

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

## Synchroniser deux appareils

Deux appareils sur le même Wi-Fi échangent leurs données directement, sans
internet et sans compte.

1. Sur le premier appareil : **Réglages**, **Synchroniser deux appareils**,
   **Recevoir sur cet appareil**. L'écran affiche une adresse (par exemple
   `http://192.168.1.12:8737`) et un code à 8 chiffres.
2. Sur le second appareil : **Envoyer vers un autre appareil**, puis taper
   l'adresse et le code.
3. Les deux appareils fusionnent les plats, les repas et la liste de courses.
   Un message indique le nombre de plats et de repas.

À savoir :

- Le code protège l'échange : un appareil sans le bon code est refusé.
- Rien ne passe par internet : la connexion reste sur le réseau local.
- La réception n'écoute que sur une seule adresse locale : celle du Wi-Fi en
  priorité, sinon celle du câble. Seules les adresses privées d'un réseau
  local sont acceptées (10.x.x.x, 172.16 à 172.31.x.x, 192.168.x.x). Les
  interfaces virtuelles connues (VPN, machines virtuelles, conteneurs) sont
  ignorées, ainsi que toutes les autres plages. Si l'appareil n'a qu'un VPN
  comme réseau, ou un réseau qui n'utilise pas ces plages privées, aucune
  adresse n'est proposée.
- Les données sont chiffrées pendant l'échange, en AES-256-GCM. La clé est
  fabriquée à partir du code et d'un sel aléatoire (PBKDF2-HMAC-SHA256,
  210 000 tours). Le code circule seulement de l'écran à la main : il n'est
  jamais envoyé sur le réseau.
- Après 5 codes faux, les envois de cet appareil sont refusés pendant
  30 secondes (les autres appareils ne sont pas bloqués). Seuls les échecs de
  déchiffrement comptent : une requête mal formée, trop grosse ou venue d'une
  page web est refusée sans compter comme un essai. Au plus 64 appareils sont
  suivis à la fois ; au-delà, un nouvel appareil est refusé. Un corps de
  requête qui reste ouvert plus de 10 secondes sans rien envoyer, ou plus de
  30 secondes au total, est refusé aussi.
- La connexion elle-même reste en HTTP simple, sur le réseau local. Le contenu
  est chiffré, mais un ordinateur du même Wi-Fi peut voir qu'un échange a lieu.
- Un message refusé (code faux, ou message modifié en route) n'est pas
  appliqué, et un message déjà reçu n'est pas rejoué.
- Le code de 8 chiffres reste court : garde la réception ouverte seulement
  le temps de l'échange, puis appuie sur **Arrêter la réception**.
- Évite un Wi-Fi public : un appareil du réseau peut essayer des codes au
  hasard pendant que la réception est ouverte.
- Sur Windows, autoriser l'application dans le pare-feu la première fois.
- Dans le navigateur, la synchronisation n'est pas disponible : utiliser un
  fichier ou le texte.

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
