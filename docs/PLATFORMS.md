# Matrice plateformes (P16) — état réel au 12/12/2026

Hôte de validation : Windows 11, Flutter 3.50.3, JDK 21. « Vérifié » = commande exécutée ici avec succès.
« En attente » = code prêt, mais l'OS ou l'appareil requis n'était pas disponible : rien n'est prétendu.

| Plateforme | Build | Tests auto | Micro / audio | Stockage hors ligne | PDF / partage | Coffre OS (jetons, PIN) | Biométrie |
|---|---|---|---|---|---|---|---|
| Android | **Vérifié** `flutter build apk --debug` | Vérifié (tests widget/unitaires communs) | En attente appareil (RECORD_AUDIO déclaré) | SQLite natif (vérifié en test) | En attente appareil (feuille de partage) | Keystore via flutter_secure_storage — en attente appareil | En attente appareil (USE_BIOMETRIC, FragmentActivity) |
| iOS | En attente (Mac + Xcode requis) | — | NSMicrophoneUsageDescription déclaré | SQLite natif | Feuille de partage | Keychain | Face ID (NSFaceIDUsageDescription) |
| Web | **Vérifié** `flutter build web` | Vérifié (mêmes tests) | Micro seulement en **HTTPS** ; sinon message « enregistrement indisponible » | **Oui** : SQLite WebAssembly (OPFS/IndexedDB), vérifié dans Chromium (rechargement + redémarrage) | Téléchargement du PDF | Pas de coffre : refresh en cookie HttpOnly SameSite=Strict + en-tête CSRF | Non (PIN désactivé, `lockSupportedProvider`) |
| Windows | **Bloqué** : `flutter build windows` exige le Mode développeur (liens symboliques des plugins) | Vérifié via `flutter test` (Windows) | record (WASAPI) — en attente build | SQLite natif | Boîte « Enregistrer sous » (file_selector) | Credential Manager — en attente build | Windows Hello — en attente build |
| macOS | En attente (Mac requis) | — | Entitlement audio-input déclaré | SQLite natif | Boîte « Enregistrer sous » | Keychain | Touch ID |
| Linux | En attente (Linux requis) | — | record (PulseAudio) | SQLite natif | Boîte « Enregistrer sous » | libsecret | Non disponible → option masquée |

Repli explicite quand une fonction manque : micro refusé/indisponible → saisie manuelle de la note (toujours possible) ;
biométrie absente → PIN seul ; Web → pas de PIN (base locale dans le navigateur, effacée à la déconnexion) ; partage absent → enregistrement du fichier.

## Vérifications communes (toutes plateformes, `flutter test`)
- `test/platform/responsive_a11y_test.dart` : 13 écrans × 360/390/768/1024/1440 dp, en français 100 % et en **arabe RTL à
  200 % de texte** : aucun débordement ; rail latéral ≥ 1024 dp, barre du bas en dessous.
- Règles Flutter d'accessibilité sur 13 écrans : cibles tactiles ≥ 48 dp (Android), libellés des cibles, contraste du texte.
- Clavier : Tab atteint le champ montant, **Échap = retour** (dialogues d'abord).
- Goldens P01 (FR/AR) toujours verts.

## Backend (identique pour tous les clients)
CORS en liste blanche (`KARNETI_CORS_ORIGINS`, test), cookie Web + en-tête CSRF (test), en-têtes `nosniff`,
`X-Frame-Options: DENY`, `Cache-Control: no-store`, HSTS en HTTPS (`SecurityHeadersTest`), 401 sans redirection,
taille d'upload limitée (413 testé, 10 Mo). URL d'API de l'app : `--dart-define=API_BASE_URL=https://…` ;
un build **release** sans URL HTTPS refuse de démarrer (pas de localhost codé en dur en prod).

## Ce qui reste à valider à la main
1. Activer le Mode développeur Windows puis `./scripts/build.ps1` (ajoute le build Windows).
2. Sur un Mac : `./scripts/build.ps1` (macOS + iOS sans signature), puis micro, Face ID, partage sur iPhone.
3. Sur Linux : `./scripts/build.ps1`, micro et « Enregistrer sous ».
4. Sur un téléphone Android : micro, empreinte, partage WhatsApp, TalkBack ; sur iPhone : VoiceOver.
5. Web en HTTPS : micro du navigateur.
