# CLAUDE.md — Karneti V1.0

## Mission
Construire un carnet de crédits ultra-simple pour les petits commerçants. Le montant saisi manuellement fait foi. Note écrite ou vocale facultative. Trois onglets : Accueil, Clients, Réglages. Ne jamais réintroduire panier, catalogue visible, gestion de produits, stock, intérêts ou simulation bancaire. UI 11 → UI 13 sans écran intermédiaire. Les écrans 12, 14–17 et 25–27 sont retirés.

## Sources et ordre
Lire AGENTS.md, DESIGN.md, docs/ARCHITECTURE.md et docs/Karneti_UI_UX_Design_Book_V2.pdf avant de coder. Exécuter un seul prompt numéroté à la fois dans prompts/. Consulter docs/PROGRESS.md et git status. Les règles écrites actuelles prévalent sur les données fictives des maquettes. Ne pas réécrire un module validé sans motif documenté. Si contradiction bloquante, isoler le changement et documenter la décision ; ne jamais inventer des résultats de tests.

## Stack imposée
Flutter/Dart stable épinglé, Riverpod, GoRouter, Dio, Drift/SQLite sur natif ; stockage Web persistant testé avec Drift/Wasm ou adaptateur compatible. Java 21, Spring Boot stable compatible, Maven Wrapper, Spring Security, JWT signé, refresh rotatif opaque, JPA, PostgreSQL, Flyway, OpenAPI, Testcontainers. REST HTTPS. Monolithe modulaire, pas de microservices. Dépendances compatibles vérifiées et verrouillées dans les fichiers du projet.

## Invariants
Montants TND exacts à 3 décimales, JSON sous forme de chaînes, Java BigDecimal, SQL NUMERIC(18,3), Dart entier de millimes (BigInt/chaîne aux frontières Web si nécessaire). Aucun double pour l'argent. Ledger append-only ; contre-écriture auditée, pas de suppression financière. Isolation business_id issue de l'identité authentifiée. Plafond global désactivable : proposition 100,000 DT initialement désactivé, activation explicite, alerte dès 90 %, autoriser égalité, refuser au-delà ; remboursements autorisés selon solde. Verrou transactionnel serveur, contrôle local provisoire ; pas de promesse de plafond strict inter-appareils hors ligne. Idempotence par UUID.

## Vocal
Deepgram Nova-3 ar-TN via backend seulement, clé DEEPGRAM_API_KEY hors Git, gratuité limitée au crédit initial. Stocker audio et transcription originale séparément de la note corrigée ; extraire produits/quantités/unités avec lexique interne et règles, sans inventer. Ne jamais modifier le montant via le vocal. Consentement, durée de conservation, limite de taille/durée, quota, mode sans réseau et erreurs 402/429. Saisie manuelle toujours disponible. Pas de requête réelle payante dans les tests automatisés.

## Fin de tâche
Exécuter les tests ciblés puis les régressions pertinentes, flutter analyze, formatage, Maven verify selon périmètre. Actualiser OpenAPI, migrations, README et docs/PROGRESS.md si nécessaire. Résumer fichiers modifiés, commandes exécutées, résultats réels, risques, procédure de retour arrière et prochain module. Ne pas pousser, déployer, supprimer une base ni appliquer une migration destructive sans autorisation. Aucun secret réel ou donnée client en fixtures/logs.
