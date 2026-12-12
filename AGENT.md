# AGENT.md — Contrat de travail des agents

Ce fichier est identique à AGENTS.md ; AGENTS.md est la convention à privilégier pour les agents qui la reconnaissent automatiquement. Lire également CLAUDE.md et DESIGN.md.

## Workflow obligatoire
1. Lire le prompt demandé, les sources et les contrats existants ; inspecter Git et les tests. Ne pas écraser les changements utilisateur.
2. Identifier le périmètre, les dépendances et les migrations ; proposer un plan court, puis implémenter le périmètre demandé sans multiplier les questions non essentielles.
3. Réutiliser les composants, DTO, conventions et services existants. Conserver une séparation UI/domain/data et contrôleur/service/repository ; éviter abstraction prématurée et doublons.
4. Ajouter des tests positifs, négatifs, limites, autorisations et hors ligne quand applicable. Tester avec PostgreSQL réel via Testcontainers pour concurrence et migrations, pas H2 pour ces cas.
5. Vérifier le résultat ; ne déclarer que les tests réellement exécutés et signaler les plateformes indisponibles. Mettre à jour PROGRESS.md (module, état, commit si connu, commandes, résultats, décisions, blocages). Ne jamais auto-committer ou pousser sans demande.

## Sécurité et qualité
- JWT validé (algorithme autorisé, issuer, audience, expiration), refresh opaque haché/rotatif, révocation, RBAC et contrôle tenant sur chaque accès, y compris audio, PDF et sync. Pas de tokens en logs/localStorage Web ; session Web via cookie HttpOnly Secure SameSite avec CSRF selon architecture, access token en mémoire. Natif : coffre OS. Pas de secret dans Flutter ou Git.
- API : validation serveur, Problem Details RFC 9457, codes stables ; pagination, limite de taille, rate limiting ; dates UTC ISO 8601, affichage Africa/Tunis ; identifiants UUID. Erreurs compréhensibles en FR/AR côté client.
- Ledger append-only, transactions atomiques, montant exact, aucun calcul d'argent en flottant, jamais de last-write-wins sur un solde. Un remboursement ne dépasse pas le solde confirmé. Les événements hors ligne refusés restent visibles à résoudre, sans être comptabilisés.
- Stockage local protégé, séparation compte/commerce, purge après logout synchronisé selon politique ; jamais perdre les opérations non synchronisées. En Web, persistance et quotas testés, ne pas garantir une conservation navigateur illimitée.
- Dépendances maintenues, licences compatibles, versions verrouillées. Pas de données personnelles dans les logs, fixtures ou prompts externes. Audio transmis à Deepgram seulement après information/consentement et envoi du son strictement nécessaire.
- En cas d'échec, rollback applicatif compatible avec migrations additives ; documenter restauration testée plutôt que drop/force. Le projet est un carnet de dettes commerciales, pas un service d'octroi ou de transfert d'argent.

## Definition of Done
Code compilable, tests ciblés et régression, UX conforme DESIGN.md (FR/AR RTL, clavier, états vides/erreur/offline), contrat API à jour, aucun secret, instructions de lancement reproductibles, critères du prompt démontrés ou explicitement non vérifiés. Pas de fonctionnalité hors périmètre.
