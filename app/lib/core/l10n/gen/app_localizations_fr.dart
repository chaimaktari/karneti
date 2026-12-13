// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'Karneti';

  @override
  String get tagline => 'Votre carnet, dans votre poche.';

  @override
  String get tabHome => 'Accueil';

  @override
  String get tabCustomers => 'Clients';

  @override
  String get tabSettings => 'Réglages';

  @override
  String get currency => 'DT';

  @override
  String get statusOwes => 'Reste à payer';

  @override
  String get statusNearLimit => 'Attention : plafond proche';

  @override
  String get statusBlocked => 'Plafond dépassé';

  @override
  String get statusPaid => 'Tout est payé';

  @override
  String get offlineBanner =>
      'Sans Internet. Vous pouvez continuer à travailler.';

  @override
  String get confirm => 'Confirmer';

  @override
  String get cancel => 'Annuler';

  @override
  String get comingSoon => 'Écran en préparation.';

  @override
  String get emptyCustomers => 'Aucun client pour l\'instant.';

  @override
  String get designPreview => 'Aperçu du design';

  @override
  String get amountLabel => 'Montant';

  @override
  String get amountInvalid => 'Montant invalide';

  @override
  String get amountTooPrecise => 'Trois décimales au maximum';

  @override
  String get amountTooLarge => 'Montant trop grand';

  @override
  String get addCredit => 'Ajouter un crédit';

  @override
  String get receiveMoney => 'Recevoir de l’argent';

  @override
  String get welcomeBack => 'Bon retour !';

  @override
  String get loginSubtitle => 'Retrouvez les crédits de votre magasin.';

  @override
  String get loginField => 'Téléphone ou e-mail';

  @override
  String get loginHint => 'Votre identifiant';

  @override
  String get passwordField => 'Mot de passe';

  @override
  String get passwordHint => 'Votre mot de passe';

  @override
  String get forgotPassword => 'Mot de passe oublié ?';

  @override
  String get signIn => 'Se connecter';

  @override
  String get createAccount => 'Créer un compte';

  @override
  String get showPassword => 'Afficher le mot de passe';

  @override
  String get hidePassword => 'Masquer le mot de passe';

  @override
  String get registerTitle => 'Créer son compte';

  @override
  String get registerSubtitle => 'Quelques informations, et c’est parti.';

  @override
  String get firstName => 'Votre prénom';

  @override
  String get passwordRule => '8 caractères ou plus';

  @override
  String get confirmPassword => 'Confirmer le mot de passe';

  @override
  String get confirmHint => 'Répéter le mot de passe';

  @override
  String get createMyAccount => 'Créer mon compte';

  @override
  String get alreadyRegistered => 'Déjà inscrit ? Se connecter';

  @override
  String get forgotTitle => 'Mot de passe oublié ?';

  @override
  String get forgotSubtitle =>
      'Indiquez votre téléphone ou e-mail pour récupérer votre compte.';

  @override
  String get sendCode => 'Envoyer le code';

  @override
  String get codeSingleUse => 'Le code est à usage unique.';

  @override
  String get resetTitle => 'Choisir un mot de passe';

  @override
  String get resetSubtitle =>
      'Saisissez le code reçu et choisissez un nouveau mot de passe.';

  @override
  String get codeField => 'Code de vérification';

  @override
  String get newPassword => 'Nouveau mot de passe';

  @override
  String get save => 'Enregistrer';

  @override
  String get resendCode => 'Renvoyer le code';

  @override
  String get forgotSent => 'Si un compte existe, un code a été envoyé.';

  @override
  String get resetDone => 'Mot de passe modifié. Connectez-vous.';

  @override
  String get sessionClosed => 'Session fermée';

  @override
  String get seeYou => 'À bientôt !';

  @override
  String get loggedOutText =>
      'Vous êtes déconnecté. Reconnectez-vous pour retrouver votre magasin.';

  @override
  String get fieldRequired => 'Champ obligatoire';

  @override
  String get passwordsDiffer => 'Les mots de passe ne correspondent pas';

  @override
  String get errBadCredentials => 'Identifiant ou mot de passe incorrect.';

  @override
  String get errLoginTaken => 'Un compte existe déjà avec cet identifiant.';

  @override
  String get errWeakPassword =>
      'Le mot de passe doit contenir 8 caractères ou plus.';

  @override
  String get errInvalidLogin => 'Numéro de téléphone ou e-mail invalide.';

  @override
  String get errPhoneNotSupported =>
      'L’inscription par téléphone n’est pas encore disponible. Utilisez un e-mail.';

  @override
  String get errInvalidCode => 'Code invalide ou expiré.';

  @override
  String get errRateLimited => 'Trop d’essais. Réessayez plus tard.';

  @override
  String get errNetwork => 'Pas de connexion au serveur. Vérifiez Internet.';

  @override
  String get errSession => 'Session expirée. Reconnectez-vous.';

  @override
  String get errGeneric => 'Une erreur est survenue. Réessayez.';

  @override
  String welcomeName(String name) {
    return 'Bienvenue, $name !';
  }

  @override
  String get onboardingSubtitle => 'Un seul choix et la langue';

  @override
  String get tradeQuestion => 'Quel est votre métier ?';

  @override
  String get tradeHelp =>
      'Pour adapter les mots reconnus dans vos notes vocales.';

  @override
  String get tradeGROCERY => 'Épicerie';

  @override
  String get tradePRODUCE => 'Fruits et légumes';

  @override
  String get tradeCLOTHING => 'Vêtements';

  @override
  String get tradeMECHANIC => 'Mécanique';

  @override
  String get tradeHARDWARE => 'Quincaillerie';

  @override
  String get tradeOTHER => 'Autre';

  @override
  String get languageLabel => 'Langue';

  @override
  String get french => 'Français';

  @override
  String get arabic => 'Arabe';

  @override
  String get start => 'Commencer';

  @override
  String get chooseTrade => 'Choisissez un métier.';

  @override
  String get myCustomers => 'Mes clients';

  @override
  String get searchCustomer => 'Chercher un client';

  @override
  String get newCustomer => 'Nouveau client';

  @override
  String get onlyNameRequired => 'Seul le nom est obligatoire';

  @override
  String get nameEnough => 'Le prénom suffit pour commencer.';

  @override
  String get customerName => 'Nom du client';

  @override
  String get phoneOptional => 'Téléphone (facultatif)';

  @override
  String get phoneHint => 'Ex. 20 123 456';

  @override
  String get noteOptional => 'Note (facultative)';

  @override
  String get noteHint => 'Ex. voisin du magasin';

  @override
  String get addCustomer => 'Ajouter le client';

  @override
  String get owesYou => 'Il vous doit';

  @override
  String get hePaid => 'Il a payé';

  @override
  String get lastOperations => 'Dernières opérations';

  @override
  String get seeAll => 'Voir tout';

  @override
  String get pickCustomer => 'Choisir un client';

  @override
  String get tapAName => 'Touchez un nom';

  @override
  String get tapHint => 'Touchez un client pour saisir le montant.';

  @override
  String get editCustomer => 'Modifier le client';

  @override
  String get archiveCustomer => 'Archiver le client';

  @override
  String get archiveOnlyZero =>
      'Archivage possible seulement si tout est payé.';

  @override
  String get statusLimitReached => 'Ajout de crédit bloqué';

  @override
  String get noResults => 'Aucun client ne correspond.';

  @override
  String get errVersionConflict => 'Modifié sur un autre appareil. Rechargez.';

  @override
  String get errHasBalance => 'Ce client doit encore de l’argent.';

  @override
  String get retry => 'Réessayer';

  @override
  String get noOperations => 'Aucune opération pour l’instant.';

  @override
  String get archiveConfirm =>
      'Le client disparaîtra de la liste. Son historique est conservé.';

  @override
  String get creditAmount => 'Montant du crédit';

  @override
  String get purchaseNote => 'Note des achats (facultative)';

  @override
  String get purchaseNoteHint => 'Ex. 2 kg de tomates, 3 pains';

  @override
  String get newBalance => 'Nouveau solde';

  @override
  String get saveCredit => 'Enregistrer le crédit';

  @override
  String get selectedCustomer => 'Client sélectionné';

  @override
  String canStillTake(String amount) {
    return 'Il peut encore prendre $amount DT';
  }

  @override
  String afterCreditReached(String amount) {
    return 'Après ce crédit : $amount DT. Le plafond sera atteint.';
  }

  @override
  String get needPaymentFirst =>
      'Il faudra un paiement avant un nouvel achat à crédit.';

  @override
  String creditBlocked(String limit) {
    return 'Crédit bloqué : maximum $limit DT.';
  }

  @override
  String youCanAddAtMost(String amount) {
    return 'Vous pouvez ajouter $amount DT au plus.';
  }

  @override
  String get balanceAfter => 'Solde après ajout';

  @override
  String get creditAdded => 'Crédit ajouté !';

  @override
  String nowOwes(String name, String amount) {
    return '$name vous doit maintenant $amount DT.';
  }

  @override
  String limitNearAlert(String limit) {
    return 'Attention : plafond de $limit DT proche.';
  }

  @override
  String get amountReference => 'Le montant saisi fait foi';

  @override
  String get done => 'Terminé';

  @override
  String get seeDetail => 'Voir le détail';

  @override
  String get limitTitle => 'Plafond de crédit';

  @override
  String get limitSubtitle => 'Une règle pour tous les clients';

  @override
  String get sameLimitAll => 'Même limite pour tous vos clients.';

  @override
  String get limitEnabled => 'Plafond activé';

  @override
  String get appliedToShop => 'Appliqué à tout le magasin';

  @override
  String get maxPerCustomer => 'Maximum par client';

  @override
  String alertFrom90(String amount) {
    return 'Alerte automatique à partir de 90 % ($amount DT).';
  }

  @override
  String get beyondLimitNoCredit =>
      'Au-delà du plafond, aucun nouveau crédit ne peut être ajouté.';

  @override
  String lowerLimitWarning(String count) {
    return '$count client(s) dépassent déjà ce plafond : leur solde est conservé, seuls les paiements restent possibles.';
  }

  @override
  String get limitSaved => 'Plafond enregistré.';

  @override
  String get errLimitExceeded => 'Plafond dépassé.';

  @override
  String get paymentSaved => 'Paiement enregistré';

  @override
  String get shareReceipt => 'Partager le reçu';

  @override
  String get howMuchPaid => 'Combien a-t-il payé ?';

  @override
  String payAll(String amount) {
    return 'Tout régler : $amount DT';
  }

  @override
  String get remainingToPay => 'Il reste à payer';

  @override
  String get confirmPayment => 'Confirmer le paiement';

  @override
  String paymentTooHigh(String amount) {
    return 'Le paiement dépasse ce qu’il doit ($amount DT).';
  }

  @override
  String get nothingToPay => 'Ce client ne doit rien.';

  @override
  String historyOf(String name) {
    return 'Historique de $name';
  }

  @override
  String get allOperations => 'Toutes les opérations';

  @override
  String get loadMore => 'Afficher plus';

  @override
  String get entryCredit => 'Achat à crédit';

  @override
  String get entryPayment => 'Argent reçu';

  @override
  String get entryReversal => 'Correction';

  @override
  String get reversedTag => 'Corrigé';

  @override
  String get creditDetail => 'Détail de l’achat';

  @override
  String get paymentDetail => 'Détail du paiement';

  @override
  String get correctionDetail => 'Détail de la correction';

  @override
  String get creditRecorded => 'Crédit enregistré';

  @override
  String get purchaseNoteTitle => 'Note des achats';

  @override
  String recordedOn(String date) {
    return 'Enregistré par le serveur le $date';
  }

  @override
  String get reportError => 'Signaler une erreur';

  @override
  String get correctError => 'Corriger une erreur';

  @override
  String get creditConcerned => 'Crédit concerné';

  @override
  String get why => 'Pourquoi ?';

  @override
  String get whyHint => 'Ex. mauvais montant';

  @override
  String get reversalExplain =>
      'Le crédit initial reste dans l’historique. La correction annule son montant.';

  @override
  String get confirmCorrection => 'Confirmer la correction';

  @override
  String get reasonRequired => 'Indiquez la raison de la correction.';

  @override
  String correctionReason(String reason) {
    return 'Raison : $reason';
  }

  @override
  String get correctionSaved => 'Correction enregistrée';

  @override
  String get alreadyCorrected => 'Ce crédit a déjà été corrigé.';

  @override
  String get cannotCorrect =>
      'Correction impossible : le solde deviendrait négatif. Enregistrez d’abord la situation réelle.';

  @override
  String get myShop => 'Mon magasin';

  @override
  String get customersOweMe => 'Mes clients me doivent';

  @override
  String debtorsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clients ont un crédit',
      one: '1 client a un crédit',
      zero: 'Aucun client n’a de crédit',
    );
    return '$_temp0';
  }

  @override
  String debtorsLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'clients avec crédit',
      one: 'client avec crédit',
    );
    return '$_temp0';
  }

  @override
  String get addFirstCustomer => 'Ajouter mon premier client';

  @override
  String get noCustomersYet =>
      'Votre carnet est vide. Commencez par ajouter un client.';

  @override
  String get checkVoice => 'Vérifier le vocal';

  @override
  String get recognizedText => 'Texte reconnu — à vérifier';

  @override
  String get detectedPurchases => 'Achats détectés';

  @override
  String get quantityAndUnit => 'Quantité et unité';

  @override
  String get toCheck => 'À vérifier';

  @override
  String get unknownProduct => 'Produit non reconnu';

  @override
  String get editText => 'Modifier le texte';

  @override
  String get useThisNote => 'Utiliser cette note';

  @override
  String get ignoreItem => 'Ignorer';

  @override
  String get noDetected => 'Aucun achat reconnu. Le texte reste dans la note.';

  @override
  String get quantity => 'Quantité';

  @override
  String get unit => 'Unité';

  @override
  String get noUnit => 'Sans unité';

  @override
  String get quantityInvalid => 'Quantité invalide (3 décimales au plus).';

  @override
  String get unit_kg => 'kg';

  @override
  String get unit_g => 'g';

  @override
  String get unit_l => 'litre';

  @override
  String get unit_piece => 'pièce(s)';

  @override
  String get unit_tray => 'plateau';

  @override
  String get unit_pack => 'paquet';

  @override
  String get unit_box => 'boîte';

  @override
  String get unit_bottle => 'bouteille';

  @override
  String get amountUnchanged => 'Le montant saisi reste inchangé.';

  @override
  String get voiceNoteTitle => 'Note vocale';

  @override
  String get speakNaturally => 'Parlez naturellement';

  @override
  String get inTunisianDialect => 'En dialecte tunisien';

  @override
  String get voiceWillBeText => 'Votre vocal sera transformé en texte.';

  @override
  String get startRecording => 'Commencer l’enregistrement';

  @override
  String get stopRecording => 'Arrêter l’enregistrement';

  @override
  String get recordVoice => 'Enregistrer un vocal';

  @override
  String get voiceConsentTitle => 'Envoyer le vocal ?';

  @override
  String get voiceConsentText =>
      'L’audio est envoyé à notre serveur puis à un service de transcription. Il est gardé 30 jours au plus puis supprimé. Le montant n’est jamais modifié.';

  @override
  String get accept => 'J’accepte';

  @override
  String get micDenied => 'Micro refusé. Vous pouvez écrire la note à la main.';

  @override
  String get recordingUnsupported =>
      'L’enregistrement n’est pas disponible sur cet appareil. Écrivez la note.';

  @override
  String get writeNote => 'Écrire la note';

  @override
  String get sendingVoice => 'Envoi du vocal…';

  @override
  String get transcribing => 'Transcription en cours…';

  @override
  String get pendingTitle => 'Transcription en attente';

  @override
  String get pendingText =>
      'Le vocal est gardé sur l’appareil. Réessayez quand le réseau revient.';

  @override
  String get retrySend => 'Réessayer l’envoi';

  @override
  String get continueWithout => 'Continuer sans transcription';

  @override
  String get voiceFailed => 'La transcription a échoué.';

  @override
  String get voiceEmpty =>
      'Rien n’a été compris. Réessayez ou écrivez la note.';

  @override
  String get voiceQuota => 'Quota vocal atteint ce mois-ci. Écrivez la note.';

  @override
  String get voiceUnavailable =>
      'Vocal indisponible pour le moment. Écrivez la note.';

  @override
  String get listenVoice => 'Écouter le vocal';

  @override
  String get replayVoice => 'Réécouter le vocal';

  @override
  String get settingsTitle => 'Réglages';

  @override
  String get account => 'Compte';

  @override
  String get tradeLabel => 'Métier';

  @override
  String get tradeChanged => 'Métier enregistré. Vos notes ne changent pas.';

  @override
  String get creditLimit => 'Plafond global';

  @override
  String get limitOff => 'Désactivé';

  @override
  String get security => 'Sécurité';

  @override
  String get backup => 'Sauvegarde';

  @override
  String get backupText =>
      'Vos opérations sont enregistrées sur le serveur Karneti.';

  @override
  String get logout => 'Se déconnecter';

  @override
  String get logoutConfirm => 'Se déconnecter de cet appareil ?';

  @override
  String get languageTitle => 'Langue de l’application';

  @override
  String get languageHelp => 'L’arabe s’affiche de droite à gauche.';

  @override
  String get languageSaved => 'Langue enregistrée.';

  @override
  String get changePassword => 'Changer le mot de passe';

  @override
  String get currentPassword => 'Mot de passe actuel';

  @override
  String get passwordChanged =>
      'Mot de passe changé. Les autres appareils sont déconnectés.';

  @override
  String get errWrongPassword => 'Mot de passe actuel incorrect.';

  @override
  String get errForbidden => 'Action réservée au propriétaire.';

  @override
  String get localLock => 'Verrouillage de l’application';

  @override
  String get localLockHelp =>
      'Code PIN demandé à l’ouverture de Karneti sur cet appareil.';

  @override
  String get lockUnsupported =>
      'Verrouillage local indisponible ici. Votre session reste protégée par le serveur.';

  @override
  String get choosePin => 'Choisir un code PIN';

  @override
  String get confirmPin => 'Confirmer le code PIN';

  @override
  String get pinRule => '4 à 6 chiffres';

  @override
  String get pinsDiffer => 'Les codes ne correspondent pas';

  @override
  String get pinEnabled => 'Verrouillage activé.';

  @override
  String get pinDisabled => 'Verrouillage désactivé.';

  @override
  String get biometricUnlock => 'Déverrouiller par empreinte ou visage';

  @override
  String get biometricUnavailable => 'Biométrie indisponible sur cet appareil.';

  @override
  String get unlockTitle => 'Karneti est verrouillé';

  @override
  String get enterPin => 'Entrez votre code PIN';

  @override
  String get unlock => 'Déverrouiller';

  @override
  String wrongPin(int count) {
    return 'Code incorrect. $count essais restants.';
  }

  @override
  String pinThrottled(int seconds) {
    return 'Trop d’essais. Réessayez dans $seconds s.';
  }

  @override
  String get pinWiped =>
      'Trop d’essais. Reconnectez-vous avec votre mot de passe.';

  @override
  String get offlineExpired => 'Connexion requise : reconnectez-vous en ligne.';

  @override
  String get useBiometrics => 'Utiliser la biométrie';

  @override
  String get unlockReason => 'Déverrouiller Karneti';

  @override
  String get usePassword => 'Se reconnecter avec le mot de passe';

  @override
  String get statementTitle => 'Relevé';

  @override
  String statementOf(String name) {
    return 'Relevé de $name';
  }

  @override
  String statementDate(String date) {
    return 'Établi le $date';
  }

  @override
  String get seeStatement => 'Voir le relevé';

  @override
  String get totalPurchases => 'Total des achats';

  @override
  String get moneyReceived => 'Argent reçu';

  @override
  String get correctionsTotal => 'Corrections';

  @override
  String get balanceDue => 'Solde à payer';

  @override
  String get openingBalance => 'Solde au début de la période';

  @override
  String get periodAll => 'Tout';

  @override
  String get periodMonth => 'Ce mois';

  @override
  String get period30 => '30 jours';

  @override
  String get shareWhatsApp => 'Partager sur WhatsApp';

  @override
  String get savePdf => 'Enregistrer PDF';

  @override
  String get pdfSaved => 'PDF enregistré.';

  @override
  String get shareHint =>
      'Rien n’est envoyé automatiquement : vous choisissez l’application.';

  @override
  String get notSynced =>
      'Non synchronisé : chiffres de la dernière consultation.';

  @override
  String get statementTruncated =>
      'Seules les 1000 dernières opérations sont listées ; les totaux couvrent toute la période.';

  @override
  String get generatedBy => 'Établi avec Karneti';

  @override
  String get receiptTitle => 'Reçu';

  @override
  String get dateLabel => 'Date';

  @override
  String get operation => 'Opération';

  @override
  String get balanceLabel => 'Solde';

  @override
  String get amountsInDt => 'Montants en dinars tunisiens (DT), 3 décimales.';

  @override
  String get statementFile => 'releve';

  @override
  String get receiptFile => 'recu';

  @override
  String get syncTitle => 'Synchronisation';

  @override
  String pendingOps(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count opérations en attente d’envoi',
      one: '1 opération en attente d’envoi',
    );
    return '$_temp0';
  }

  @override
  String rejectedOps(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count opérations refusées par le serveur',
      one: '1 opération refusée par le serveur',
    );
    return '$_temp0';
  }

  @override
  String get syncNow => 'Synchroniser maintenant';

  @override
  String get allSynced => 'Tout est à jour.';

  @override
  String get pendingTag => 'À sauvegarder';

  @override
  String get rejectedTag => 'À vérifier';

  @override
  String get savedOnDevice =>
      'Enregistré sur cet appareil. Envoi automatique au retour d’Internet.';

  @override
  String confirmedBalance(String amount) {
    return 'Solde confirmé : $amount DT';
  }

  @override
  String get removeRejected => 'Retirer';

  @override
  String get rejectedHelp =>
      'Une opération refusée ne compte pas dans le solde. Retirez-la puis refaites-la si besoin.';

  @override
  String get webOnlineOnly =>
      'Sur le Web, Karneti fonctionne seulement avec Internet.';

  @override
  String get offlineReadOnly =>
      'Sans Internet, ce réglage est en lecture seule.';

  @override
  String get recreateOp => 'Refaire';

  @override
  String get logoutBlockedTitle => 'Pas encore sauvegardé';

  @override
  String get logoutBlockedText =>
      'Des opérations de cet appareil ne sont pas encore sur le serveur. Restez connecté jusqu’à ce que tout soit à jour.';

  @override
  String get stayConnected => 'Rester connecté';

  @override
  String get logoutNeedsNetwork =>
      'Connexion Internet requise pour se déconnecter.';

  @override
  String get logoutOfflineLocked =>
      'Sans Internet : Karneti est verrouillé au lieu d’être déconnecté.';
}
