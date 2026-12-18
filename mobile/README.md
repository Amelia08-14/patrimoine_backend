# Patrimoine Immobilier — application mobile (Flutter)

Application iOS et Android (y compris Xiaomi / HyperOS / MIUI) reliée **au même backend** que le site
`patrimoine-immobilier.dz`. Une annonce publiée sur le site apparaît dans l'application, et inversement ;
le compte, les favoris et les notifications sont les mêmes.

## Ce que fait l'application

| Écran | Contenu | API utilisée |
|---|---|---|
| Lancement / présentation | Logo animé, présentation en 3 points | — |
| Accueil | Recherche, Acheter / Louer, catégories, carrousel « À la une », dernières annonces | `GET /announces` |
| Rechercher | Texte libre, vente / location, catégories, filtres (type, wilaya, prix, surface), tri | `GET /announces` |
| Fiche annonce | Galerie plein écran, prix, critères, description, caractéristiques, équipements, annonceur, appel / WhatsApp / Viber, partage | `GET /announces/:id`, `POST /announces/:id/contact`, `POST /announces/:id/call` |
| Déposer | Formulaire en 5 étapes (bien, adresse, détails, prix, photos + contacts) | `POST /announces` (multipart, mêmes champs que le site) |
| Favoris | Liste synchronisée avec le site, glisser pour retirer | `GET /favorites/me`, `POST /favorites/:id` |
| Compte | Connexion, inscription particulier / pro, mes annonces, notifications, liens vers le site | `POST /auth/login`, `POST /auth/register`, `GET /users/me`, `GET /announces/user/my-announces`, `DELETE /announces/:id`, `/notifications` |

Les fiches très détaillées du site (hôtel, usine, chambre froide, immeuble…) restent à déposer sur le site ;
l'application propose les types les plus courants. Les wilayas et communes sont les mêmes que sur le site
(`assets/data/`, exportées de `src/data/wilayas.ts` et `communes.ts` du frontend).

Charte : turquoise `#00BFA6`, bleu pétrole `#003B4A`, bleu nuit `#022229`, police Montserrat, logo du site.
Barre de navigation « liquide » animée (bulle qui glisse et creuse la barre), transitions, squelettes de chargement.

## Prérequis

- Flutter **3.50 ou plus récent** (canal stable) : https://docs.flutter.dev/get-started/install
- Android : Android Studio (SDK Android). iOS : un Mac avec Xcode.

## Lancer l'application

```bash
cd mobile
flutter pub get
flutter run
```

Par défaut l'application parle à `https://api.patrimoine-immobilier.dz`. Pour un autre serveur :

```bash
flutter run --dart-define=API_URL=http://10.0.2.2:8000 --dart-define=SITE_URL=http://10.0.2.2:3001
```

(`10.0.2.2` = l'ordinateur vu depuis l'émulateur Android.)

## Construire les versions à publier

```bash
# Android (Google Play, Xiaomi GetApps, Huawei AppGallery…) — fichier .aab pour les stores
flutter build appbundle --release
# Android — fichier .apk à installer directement sur un téléphone (Xiaomi compris)
flutter build apk --release
# iOS (sur Mac)
flutter build ipa --release
```

Avant la publication sur les stores :
1. Créer une clé de signature Android et la déclarer dans `android/app/build.gradle.kts`
   (aujourd'hui la version « release » est signée avec la clé de debug, suffisant pour des tests).
2. Côté iOS, choisir l'équipe Apple Developer dans Xcode (`ios/Runner.xcworkspace`).
3. Identifiant de l'application : `dz.patrimoineimmobilier.app` (Android et iOS).

Xiaomi / HyperOS : l'application n'utilise pas les services Google (pas de Firebase), elle fonctionne donc
aussi sur les téléphones Xiaomi sans Google Play et peut être publiée sur Xiaomi GetApps.

## Organisation du code

```
lib/
  core/      config (adresse API), thème (charte), client HTTP, état (session, favoris, annonces)
  data/      modèles (Annonce…), catalogue (catégories, types, libellés — repris du site)
  widgets/   barre de navigation liquide, cartes d'annonce, composants communs
  screens/   un fichier par écran
```
