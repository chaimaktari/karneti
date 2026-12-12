# Sécurité locale Karneti (P11)

Le verrouillage local est un confort par-dessus la session serveur, jamais un remplacement :
l'identité, le business_id et les droits viennent toujours du jeton serveur.

## Code PIN
- 4 à 6 chiffres, jamais stocké en clair : `v1:itérations:sel:hash`, PBKDF2-HMAC-SHA256,
  100 000 itérations, sel aléatoire de 16 octets, comparaison en temps constant.
- Stocké dans le coffre de l'OS via `flutter_secure_storage` (Keychain iOS/macOS, Keystore Android,
  DPAPI Windows, libsecret Linux).
- **Web** : pas de coffre fiable, le verrouillage n'est pas proposé ; la session reste protégée par le
  serveur (refresh en cookie HttpOnly, accès court en mémoire).

## Essais
| Échecs | Effet |
|---|---|
| 1–4 | « Code incorrect, N essais restants » |
| 5 | attente 30 s, puis doublée à chaque nouvel échec (60 s, 120 s…) ; le bon code est refusé pendant l'attente |
| 10 | PIN effacé, déconnexion : reconnexion par mot de passe obligatoire |

Les compteurs sont dans le coffre : un redémarrage ne les remet pas à zéro.

## Quand l'app se verrouille
Au démarrage si un PIN existe, et au retour après plus d'une minute en arrière-plan. L'écran
verrouillé recouvre l'app sans la détruire (les brouillons restent). Une connexion par mot de passe
déverrouille et remet les compteurs à zéro.

## Biométrie
Proposée seulement si l'appareil a une biométrie enrôlée (`local_auth`, `biometricOnly`) ; sinon
l'interrupteur est désactivé avec « Biométrie indisponible ». Le PIN reste toujours possible.
Android : `FlutterFragmentActivity`, thème AppCompat, permission `USE_BIOMETRIC`. iOS : `NSFaceIDUsageDescription`.

## Déverrouillage hors ligne
Le PIN seul déverrouille hors ligne pendant **72 h** après le dernier contact réussi avec le serveur
(connexion, restauration de session, changement de mot de passe). Au-delà : `OfflineExpired`,
reconnexion en ligne exigée. La détection réseau arrive avec P13 ; d'ici là l'écran appelle le
déverrouillage en mode « en ligne ».

## Mot de passe
Changement : mot de passe actuel exigé (réauthentification), limite 10 / 15 min par utilisateur.
Politique : toutes les autres sessions sont révoquées, cet appareil reçoit une nouvelle session.
Réglages (`PATCH /business/settings`) : rôle OWNER exigé, version optimiste, business_id issu du jeton.

## Déconnexion (P15)
- **UI 33** : opérations « À sauvegarder », vocaux en attente ou opérations « À vérifier » → déconnexion impossible.
  Boutons « Réessayer » (synchronise) et « Rester connecté ». Aucune action destructive. Une opération refusée se
  règle sur l'écran Synchronisation (Refaire / Retirer).
- **UI 34** : état sûr → confirmation / annulation.
- **UI 35** : retour à la connexion après succès serveur uniquement. L'appareil oublie alors le compte : jetons
  (stockage sécurisé), copie locale Drift, outbox, file vocale, curseur, réglages en cache, cache des relevés, PIN.
- **Sans réseau** : la session n'est pas révoquée, donc pas de faux logout. Avec PIN, l'app se verrouille ; sans PIN,
  message « Connexion Internet requise ».
- **Sortie forcée** (10 PIN faux, fenêtre hors ligne de 72 h dépassée) : jetons oubliés sur l'appareil, données gardées
  (chiffrées par l'OS, rattachées au commerce) pour que les opérations en attente ne soient pas perdues ; seul ce compte
  les rouvre après connexion.
- **Serveur** : `POST /auth/logout` révoque toute la famille de refresh (idempotent, 204 même pour un jeton inconnu),
  journalise `LOGOUT` sans secret. Le jeton d'accès porte `sid` (famille) ; chaque requête vérifie que la session est
  ouverte, donc un access token de 15 min cesse de marcher **immédiatement** après logout ou changement de mot de passe.
  Les autres appareils restent connectés.
