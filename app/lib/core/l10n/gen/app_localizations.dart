import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('fr'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In fr, this message translates to:
  /// **'Karneti'**
  String get appTitle;

  /// No description provided for @tagline.
  ///
  /// In fr, this message translates to:
  /// **'Votre carnet, dans votre poche.'**
  String get tagline;

  /// No description provided for @tabHome.
  ///
  /// In fr, this message translates to:
  /// **'Accueil'**
  String get tabHome;

  /// No description provided for @tabCustomers.
  ///
  /// In fr, this message translates to:
  /// **'Clients'**
  String get tabCustomers;

  /// No description provided for @tabSettings.
  ///
  /// In fr, this message translates to:
  /// **'Réglages'**
  String get tabSettings;

  /// No description provided for @currency.
  ///
  /// In fr, this message translates to:
  /// **'DT'**
  String get currency;

  /// No description provided for @statusOwes.
  ///
  /// In fr, this message translates to:
  /// **'Reste à payer'**
  String get statusOwes;

  /// No description provided for @statusNearLimit.
  ///
  /// In fr, this message translates to:
  /// **'Attention : plafond proche'**
  String get statusNearLimit;

  /// No description provided for @statusBlocked.
  ///
  /// In fr, this message translates to:
  /// **'Plafond dépassé'**
  String get statusBlocked;

  /// No description provided for @statusPaid.
  ///
  /// In fr, this message translates to:
  /// **'Tout est payé'**
  String get statusPaid;

  /// No description provided for @offlineBanner.
  ///
  /// In fr, this message translates to:
  /// **'Sans Internet. Vous pouvez continuer à travailler.'**
  String get offlineBanner;

  /// No description provided for @confirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer'**
  String get confirm;

  /// No description provided for @cancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancel;

  /// No description provided for @comingSoon.
  ///
  /// In fr, this message translates to:
  /// **'Écran en préparation.'**
  String get comingSoon;

  /// No description provided for @emptyCustomers.
  ///
  /// In fr, this message translates to:
  /// **'Aucun client pour l\'instant.'**
  String get emptyCustomers;

  /// No description provided for @designPreview.
  ///
  /// In fr, this message translates to:
  /// **'Aperçu du design'**
  String get designPreview;

  /// No description provided for @amountLabel.
  ///
  /// In fr, this message translates to:
  /// **'Montant'**
  String get amountLabel;

  /// No description provided for @amountInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Montant invalide'**
  String get amountInvalid;

  /// No description provided for @amountTooPrecise.
  ///
  /// In fr, this message translates to:
  /// **'Trois décimales au maximum'**
  String get amountTooPrecise;

  /// No description provided for @amountTooLarge.
  ///
  /// In fr, this message translates to:
  /// **'Montant trop grand'**
  String get amountTooLarge;

  /// No description provided for @addCredit.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un crédit'**
  String get addCredit;

  /// No description provided for @receiveMoney.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir de l’argent'**
  String get receiveMoney;

  /// No description provided for @welcomeBack.
  ///
  /// In fr, this message translates to:
  /// **'Bon retour !'**
  String get welcomeBack;

  /// No description provided for @loginSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Retrouvez les crédits de votre magasin.'**
  String get loginSubtitle;

  /// No description provided for @loginField.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone ou e-mail'**
  String get loginField;

  /// No description provided for @loginHint.
  ///
  /// In fr, this message translates to:
  /// **'Votre identifiant'**
  String get loginHint;

  /// No description provided for @passwordField.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe'**
  String get passwordField;

  /// No description provided for @passwordHint.
  ///
  /// In fr, this message translates to:
  /// **'Votre mot de passe'**
  String get passwordHint;

  /// No description provided for @forgotPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe oublié ?'**
  String get forgotPassword;

  /// No description provided for @signIn.
  ///
  /// In fr, this message translates to:
  /// **'Se connecter'**
  String get signIn;

  /// No description provided for @createAccount.
  ///
  /// In fr, this message translates to:
  /// **'Créer un compte'**
  String get createAccount;

  /// No description provided for @showPassword.
  ///
  /// In fr, this message translates to:
  /// **'Afficher le mot de passe'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In fr, this message translates to:
  /// **'Masquer le mot de passe'**
  String get hidePassword;

  /// No description provided for @registerTitle.
  ///
  /// In fr, this message translates to:
  /// **'Créer son compte'**
  String get registerTitle;

  /// No description provided for @registerSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Quelques informations, et c’est parti.'**
  String get registerSubtitle;

  /// No description provided for @firstName.
  ///
  /// In fr, this message translates to:
  /// **'Votre prénom'**
  String get firstName;

  /// No description provided for @passwordRule.
  ///
  /// In fr, this message translates to:
  /// **'8 caractères ou plus'**
  String get passwordRule;

  /// No description provided for @confirmPassword.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer le mot de passe'**
  String get confirmPassword;

  /// No description provided for @confirmHint.
  ///
  /// In fr, this message translates to:
  /// **'Répéter le mot de passe'**
  String get confirmHint;

  /// No description provided for @createMyAccount.
  ///
  /// In fr, this message translates to:
  /// **'Créer mon compte'**
  String get createMyAccount;

  /// No description provided for @alreadyRegistered.
  ///
  /// In fr, this message translates to:
  /// **'Déjà inscrit ? Se connecter'**
  String get alreadyRegistered;

  /// No description provided for @forgotTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe oublié ?'**
  String get forgotTitle;

  /// No description provided for @forgotSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez votre téléphone ou e-mail pour récupérer votre compte.'**
  String get forgotSubtitle;

  /// No description provided for @sendCode.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le code'**
  String get sendCode;

  /// No description provided for @codeSingleUse.
  ///
  /// In fr, this message translates to:
  /// **'Le code est à usage unique.'**
  String get codeSingleUse;

  /// No description provided for @resetTitle.
  ///
  /// In fr, this message translates to:
  /// **'Choisir un mot de passe'**
  String get resetTitle;

  /// No description provided for @resetSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez le code reçu et choisissez un nouveau mot de passe.'**
  String get resetSubtitle;

  /// No description provided for @codeField.
  ///
  /// In fr, this message translates to:
  /// **'Code de vérification'**
  String get codeField;

  /// No description provided for @newPassword.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau mot de passe'**
  String get newPassword;

  /// No description provided for @save.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get save;

  /// No description provided for @resendCode.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer le code'**
  String get resendCode;

  /// No description provided for @forgotSent.
  ///
  /// In fr, this message translates to:
  /// **'Si un compte existe, un code a été envoyé.'**
  String get forgotSent;

  /// No description provided for @resetDone.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe modifié. Connectez-vous.'**
  String get resetDone;

  /// No description provided for @sessionClosed.
  ///
  /// In fr, this message translates to:
  /// **'Session fermée'**
  String get sessionClosed;

  /// No description provided for @seeYou.
  ///
  /// In fr, this message translates to:
  /// **'À bientôt !'**
  String get seeYou;

  /// No description provided for @loggedOutText.
  ///
  /// In fr, this message translates to:
  /// **'Vous êtes déconnecté. Reconnectez-vous pour retrouver votre magasin.'**
  String get loggedOutText;

  /// No description provided for @fieldRequired.
  ///
  /// In fr, this message translates to:
  /// **'Champ obligatoire'**
  String get fieldRequired;

  /// No description provided for @passwordsDiffer.
  ///
  /// In fr, this message translates to:
  /// **'Les mots de passe ne correspondent pas'**
  String get passwordsDiffer;

  /// No description provided for @errBadCredentials.
  ///
  /// In fr, this message translates to:
  /// **'Identifiant ou mot de passe incorrect.'**
  String get errBadCredentials;

  /// No description provided for @errLoginTaken.
  ///
  /// In fr, this message translates to:
  /// **'Un compte existe déjà avec cet identifiant.'**
  String get errLoginTaken;

  /// No description provided for @errWeakPassword.
  ///
  /// In fr, this message translates to:
  /// **'Le mot de passe doit contenir 8 caractères ou plus.'**
  String get errWeakPassword;

  /// No description provided for @errInvalidLogin.
  ///
  /// In fr, this message translates to:
  /// **'Numéro de téléphone ou e-mail invalide.'**
  String get errInvalidLogin;

  /// No description provided for @errPhoneNotSupported.
  ///
  /// In fr, this message translates to:
  /// **'L’inscription par téléphone n’est pas encore disponible. Utilisez un e-mail.'**
  String get errPhoneNotSupported;

  /// No description provided for @errInvalidCode.
  ///
  /// In fr, this message translates to:
  /// **'Code invalide ou expiré.'**
  String get errInvalidCode;

  /// No description provided for @errRateLimited.
  ///
  /// In fr, this message translates to:
  /// **'Trop d’essais. Réessayez plus tard.'**
  String get errRateLimited;

  /// No description provided for @errNetwork.
  ///
  /// In fr, this message translates to:
  /// **'Pas de connexion au serveur. Vérifiez Internet.'**
  String get errNetwork;

  /// No description provided for @errSession.
  ///
  /// In fr, this message translates to:
  /// **'Session expirée. Reconnectez-vous.'**
  String get errSession;

  /// No description provided for @errGeneric.
  ///
  /// In fr, this message translates to:
  /// **'Une erreur est survenue. Réessayez.'**
  String get errGeneric;

  /// No description provided for @welcomeName.
  ///
  /// In fr, this message translates to:
  /// **'Bienvenue, {name} !'**
  String welcomeName(String name);

  /// No description provided for @onboardingSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Un seul choix et la langue'**
  String get onboardingSubtitle;

  /// No description provided for @tradeQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Quel est votre métier ?'**
  String get tradeQuestion;

  /// No description provided for @tradeHelp.
  ///
  /// In fr, this message translates to:
  /// **'Pour adapter les mots reconnus dans vos notes vocales.'**
  String get tradeHelp;

  /// No description provided for @tradeGROCERY.
  ///
  /// In fr, this message translates to:
  /// **'Épicerie'**
  String get tradeGROCERY;

  /// No description provided for @tradePRODUCE.
  ///
  /// In fr, this message translates to:
  /// **'Fruits et légumes'**
  String get tradePRODUCE;

  /// No description provided for @tradeCLOTHING.
  ///
  /// In fr, this message translates to:
  /// **'Vêtements'**
  String get tradeCLOTHING;

  /// No description provided for @tradeMECHANIC.
  ///
  /// In fr, this message translates to:
  /// **'Mécanique'**
  String get tradeMECHANIC;

  /// No description provided for @tradeHARDWARE.
  ///
  /// In fr, this message translates to:
  /// **'Quincaillerie'**
  String get tradeHARDWARE;

  /// No description provided for @tradeOTHER.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get tradeOTHER;

  /// No description provided for @languageLabel.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get languageLabel;

  /// No description provided for @french.
  ///
  /// In fr, this message translates to:
  /// **'Français'**
  String get french;

  /// No description provided for @arabic.
  ///
  /// In fr, this message translates to:
  /// **'Arabe'**
  String get arabic;

  /// No description provided for @start.
  ///
  /// In fr, this message translates to:
  /// **'Commencer'**
  String get start;

  /// No description provided for @chooseTrade.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez un métier.'**
  String get chooseTrade;

  /// No description provided for @myCustomers.
  ///
  /// In fr, this message translates to:
  /// **'Mes clients'**
  String get myCustomers;

  /// No description provided for @searchCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Chercher un client'**
  String get searchCustomer;

  /// No description provided for @newCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau client'**
  String get newCustomer;

  /// No description provided for @onlyNameRequired.
  ///
  /// In fr, this message translates to:
  /// **'Seul le nom est obligatoire'**
  String get onlyNameRequired;

  /// No description provided for @nameEnough.
  ///
  /// In fr, this message translates to:
  /// **'Le prénom suffit pour commencer.'**
  String get nameEnough;

  /// No description provided for @customerName.
  ///
  /// In fr, this message translates to:
  /// **'Nom du client'**
  String get customerName;

  /// No description provided for @phoneOptional.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone (facultatif)'**
  String get phoneOptional;

  /// No description provided for @phoneHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. 20 123 456'**
  String get phoneHint;

  /// No description provided for @noteOptional.
  ///
  /// In fr, this message translates to:
  /// **'Note (facultative)'**
  String get noteOptional;

  /// No description provided for @noteHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. voisin du magasin'**
  String get noteHint;

  /// No description provided for @addCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter le client'**
  String get addCustomer;

  /// No description provided for @owesYou.
  ///
  /// In fr, this message translates to:
  /// **'Il vous doit'**
  String get owesYou;

  /// No description provided for @hePaid.
  ///
  /// In fr, this message translates to:
  /// **'Il a payé'**
  String get hePaid;

  /// No description provided for @lastOperations.
  ///
  /// In fr, this message translates to:
  /// **'Dernières opérations'**
  String get lastOperations;

  /// No description provided for @seeAll.
  ///
  /// In fr, this message translates to:
  /// **'Voir tout'**
  String get seeAll;

  /// No description provided for @pickCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Choisir un client'**
  String get pickCustomer;

  /// No description provided for @tapAName.
  ///
  /// In fr, this message translates to:
  /// **'Touchez un nom'**
  String get tapAName;

  /// No description provided for @tapHint.
  ///
  /// In fr, this message translates to:
  /// **'Touchez un client pour saisir le montant.'**
  String get tapHint;

  /// No description provided for @editCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le client'**
  String get editCustomer;

  /// No description provided for @archiveCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Archiver le client'**
  String get archiveCustomer;

  /// No description provided for @archiveOnlyZero.
  ///
  /// In fr, this message translates to:
  /// **'Archivage possible seulement si tout est payé.'**
  String get archiveOnlyZero;

  /// No description provided for @statusLimitReached.
  ///
  /// In fr, this message translates to:
  /// **'Ajout de crédit bloqué'**
  String get statusLimitReached;

  /// No description provided for @noResults.
  ///
  /// In fr, this message translates to:
  /// **'Aucun client ne correspond.'**
  String get noResults;

  /// No description provided for @errVersionConflict.
  ///
  /// In fr, this message translates to:
  /// **'Modifié sur un autre appareil. Rechargez.'**
  String get errVersionConflict;

  /// No description provided for @errHasBalance.
  ///
  /// In fr, this message translates to:
  /// **'Ce client doit encore de l’argent.'**
  String get errHasBalance;

  /// No description provided for @retry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get retry;

  /// No description provided for @noOperations.
  ///
  /// In fr, this message translates to:
  /// **'Aucune opération pour l’instant.'**
  String get noOperations;

  /// No description provided for @archiveConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Le client disparaîtra de la liste. Son historique est conservé.'**
  String get archiveConfirm;

  /// No description provided for @creditAmount.
  ///
  /// In fr, this message translates to:
  /// **'Montant du crédit'**
  String get creditAmount;

  /// No description provided for @purchaseNote.
  ///
  /// In fr, this message translates to:
  /// **'Note des achats (facultative)'**
  String get purchaseNote;

  /// No description provided for @purchaseNoteHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. 2 kg de tomates, 3 pains'**
  String get purchaseNoteHint;

  /// No description provided for @newBalance.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau solde'**
  String get newBalance;

  /// No description provided for @saveCredit.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer le crédit'**
  String get saveCredit;

  /// No description provided for @selectedCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Client sélectionné'**
  String get selectedCustomer;

  /// No description provided for @canStillTake.
  ///
  /// In fr, this message translates to:
  /// **'Il peut encore prendre {amount} DT'**
  String canStillTake(String amount);

  /// No description provided for @afterCreditReached.
  ///
  /// In fr, this message translates to:
  /// **'Après ce crédit : {amount} DT. Le plafond sera atteint.'**
  String afterCreditReached(String amount);

  /// No description provided for @needPaymentFirst.
  ///
  /// In fr, this message translates to:
  /// **'Il faudra un paiement avant un nouvel achat à crédit.'**
  String get needPaymentFirst;

  /// No description provided for @creditBlocked.
  ///
  /// In fr, this message translates to:
  /// **'Crédit bloqué : maximum {limit} DT.'**
  String creditBlocked(String limit);

  /// No description provided for @youCanAddAtMost.
  ///
  /// In fr, this message translates to:
  /// **'Vous pouvez ajouter {amount} DT au plus.'**
  String youCanAddAtMost(String amount);

  /// No description provided for @balanceAfter.
  ///
  /// In fr, this message translates to:
  /// **'Solde après ajout'**
  String get balanceAfter;

  /// No description provided for @creditAdded.
  ///
  /// In fr, this message translates to:
  /// **'Crédit ajouté !'**
  String get creditAdded;

  /// No description provided for @nowOwes.
  ///
  /// In fr, this message translates to:
  /// **'{name} vous doit maintenant {amount} DT.'**
  String nowOwes(String name, String amount);

  /// No description provided for @limitNearAlert.
  ///
  /// In fr, this message translates to:
  /// **'Attention : plafond de {limit} DT proche.'**
  String limitNearAlert(String limit);

  /// No description provided for @amountReference.
  ///
  /// In fr, this message translates to:
  /// **'Le montant saisi fait foi'**
  String get amountReference;

  /// No description provided for @done.
  ///
  /// In fr, this message translates to:
  /// **'Terminé'**
  String get done;

  /// No description provided for @seeDetail.
  ///
  /// In fr, this message translates to:
  /// **'Voir le détail'**
  String get seeDetail;

  /// No description provided for @limitTitle.
  ///
  /// In fr, this message translates to:
  /// **'Plafond de crédit'**
  String get limitTitle;

  /// No description provided for @limitSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Une règle pour tous les clients'**
  String get limitSubtitle;

  /// No description provided for @sameLimitAll.
  ///
  /// In fr, this message translates to:
  /// **'Même limite pour tous vos clients.'**
  String get sameLimitAll;

  /// No description provided for @limitEnabled.
  ///
  /// In fr, this message translates to:
  /// **'Plafond activé'**
  String get limitEnabled;

  /// No description provided for @appliedToShop.
  ///
  /// In fr, this message translates to:
  /// **'Appliqué à tout le magasin'**
  String get appliedToShop;

  /// No description provided for @maxPerCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Maximum par client'**
  String get maxPerCustomer;

  /// No description provided for @alertFrom90.
  ///
  /// In fr, this message translates to:
  /// **'Alerte automatique à partir de 90 % ({amount} DT).'**
  String alertFrom90(String amount);

  /// No description provided for @beyondLimitNoCredit.
  ///
  /// In fr, this message translates to:
  /// **'Au-delà du plafond, aucun nouveau crédit ne peut être ajouté.'**
  String get beyondLimitNoCredit;

  /// No description provided for @lowerLimitWarning.
  ///
  /// In fr, this message translates to:
  /// **'{count} client(s) dépassent déjà ce plafond : leur solde est conservé, seuls les paiements restent possibles.'**
  String lowerLimitWarning(String count);

  /// No description provided for @limitSaved.
  ///
  /// In fr, this message translates to:
  /// **'Plafond enregistré.'**
  String get limitSaved;

  /// No description provided for @errLimitExceeded.
  ///
  /// In fr, this message translates to:
  /// **'Plafond dépassé.'**
  String get errLimitExceeded;

  /// No description provided for @paymentSaved.
  ///
  /// In fr, this message translates to:
  /// **'Paiement enregistré'**
  String get paymentSaved;

  /// No description provided for @shareReceipt.
  ///
  /// In fr, this message translates to:
  /// **'Partager le reçu'**
  String get shareReceipt;

  /// No description provided for @howMuchPaid.
  ///
  /// In fr, this message translates to:
  /// **'Combien a-t-il payé ?'**
  String get howMuchPaid;

  /// No description provided for @payAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout régler : {amount} DT'**
  String payAll(String amount);

  /// No description provided for @remainingToPay.
  ///
  /// In fr, this message translates to:
  /// **'Il reste à payer'**
  String get remainingToPay;

  /// No description provided for @confirmPayment.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer le paiement'**
  String get confirmPayment;

  /// No description provided for @paymentTooHigh.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement dépasse ce qu’il doit ({amount} DT).'**
  String paymentTooHigh(String amount);

  /// No description provided for @nothingToPay.
  ///
  /// In fr, this message translates to:
  /// **'Ce client ne doit rien.'**
  String get nothingToPay;

  /// No description provided for @historyOf.
  ///
  /// In fr, this message translates to:
  /// **'Historique de {name}'**
  String historyOf(String name);

  /// No description provided for @allOperations.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les opérations'**
  String get allOperations;

  /// No description provided for @loadMore.
  ///
  /// In fr, this message translates to:
  /// **'Afficher plus'**
  String get loadMore;

  /// No description provided for @entryCredit.
  ///
  /// In fr, this message translates to:
  /// **'Achat à crédit'**
  String get entryCredit;

  /// No description provided for @entryPayment.
  ///
  /// In fr, this message translates to:
  /// **'Argent reçu'**
  String get entryPayment;

  /// No description provided for @entryReversal.
  ///
  /// In fr, this message translates to:
  /// **'Correction'**
  String get entryReversal;

  /// No description provided for @reversedTag.
  ///
  /// In fr, this message translates to:
  /// **'Corrigé'**
  String get reversedTag;

  /// No description provided for @creditDetail.
  ///
  /// In fr, this message translates to:
  /// **'Détail de l’achat'**
  String get creditDetail;

  /// No description provided for @paymentDetail.
  ///
  /// In fr, this message translates to:
  /// **'Détail du paiement'**
  String get paymentDetail;

  /// No description provided for @correctionDetail.
  ///
  /// In fr, this message translates to:
  /// **'Détail de la correction'**
  String get correctionDetail;

  /// No description provided for @creditRecorded.
  ///
  /// In fr, this message translates to:
  /// **'Crédit enregistré'**
  String get creditRecorded;

  /// No description provided for @purchaseNoteTitle.
  ///
  /// In fr, this message translates to:
  /// **'Note des achats'**
  String get purchaseNoteTitle;

  /// No description provided for @recordedOn.
  ///
  /// In fr, this message translates to:
  /// **'Enregistré par le serveur le {date}'**
  String recordedOn(String date);

  /// No description provided for @reportError.
  ///
  /// In fr, this message translates to:
  /// **'Signaler une erreur'**
  String get reportError;

  /// No description provided for @correctError.
  ///
  /// In fr, this message translates to:
  /// **'Corriger une erreur'**
  String get correctError;

  /// No description provided for @creditConcerned.
  ///
  /// In fr, this message translates to:
  /// **'Crédit concerné'**
  String get creditConcerned;

  /// No description provided for @why.
  ///
  /// In fr, this message translates to:
  /// **'Pourquoi ?'**
  String get why;

  /// No description provided for @whyHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. mauvais montant'**
  String get whyHint;

  /// No description provided for @reversalExplain.
  ///
  /// In fr, this message translates to:
  /// **'Le crédit initial reste dans l’historique. La correction annule son montant.'**
  String get reversalExplain;

  /// No description provided for @confirmCorrection.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer la correction'**
  String get confirmCorrection;

  /// No description provided for @reasonRequired.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez la raison de la correction.'**
  String get reasonRequired;

  /// No description provided for @correctionReason.
  ///
  /// In fr, this message translates to:
  /// **'Raison : {reason}'**
  String correctionReason(String reason);

  /// No description provided for @correctionSaved.
  ///
  /// In fr, this message translates to:
  /// **'Correction enregistrée'**
  String get correctionSaved;

  /// No description provided for @alreadyCorrected.
  ///
  /// In fr, this message translates to:
  /// **'Ce crédit a déjà été corrigé.'**
  String get alreadyCorrected;

  /// No description provided for @cannotCorrect.
  ///
  /// In fr, this message translates to:
  /// **'Correction impossible : le solde deviendrait négatif. Enregistrez d’abord la situation réelle.'**
  String get cannotCorrect;

  /// No description provided for @myShop.
  ///
  /// In fr, this message translates to:
  /// **'Mon magasin'**
  String get myShop;

  /// No description provided for @customersOweMe.
  ///
  /// In fr, this message translates to:
  /// **'Mes clients me doivent'**
  String get customersOweMe;

  /// No description provided for @debtorsCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun client n’a de crédit} =1{1 client a un crédit} other{{count} clients ont un crédit}}'**
  String debtorsCount(int count);

  /// Home: label under the number of customers who owe money
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{client avec crédit} other{clients avec crédit}}'**
  String debtorsLabel(int count);

  /// No description provided for @addFirstCustomer.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter mon premier client'**
  String get addFirstCustomer;

  /// No description provided for @noCustomersYet.
  ///
  /// In fr, this message translates to:
  /// **'Votre carnet est vide. Commencez par ajouter un client.'**
  String get noCustomersYet;

  /// No description provided for @checkVoice.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier le vocal'**
  String get checkVoice;

  /// No description provided for @recognizedText.
  ///
  /// In fr, this message translates to:
  /// **'Texte reconnu — à vérifier'**
  String get recognizedText;

  /// No description provided for @detectedPurchases.
  ///
  /// In fr, this message translates to:
  /// **'Achats détectés'**
  String get detectedPurchases;

  /// No description provided for @quantityAndUnit.
  ///
  /// In fr, this message translates to:
  /// **'Quantité et unité'**
  String get quantityAndUnit;

  /// No description provided for @toCheck.
  ///
  /// In fr, this message translates to:
  /// **'À vérifier'**
  String get toCheck;

  /// No description provided for @unknownProduct.
  ///
  /// In fr, this message translates to:
  /// **'Produit non reconnu'**
  String get unknownProduct;

  /// No description provided for @editText.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le texte'**
  String get editText;

  /// No description provided for @useThisNote.
  ///
  /// In fr, this message translates to:
  /// **'Utiliser cette note'**
  String get useThisNote;

  /// No description provided for @ignoreItem.
  ///
  /// In fr, this message translates to:
  /// **'Ignorer'**
  String get ignoreItem;

  /// No description provided for @noDetected.
  ///
  /// In fr, this message translates to:
  /// **'Aucun achat reconnu. Le texte reste dans la note.'**
  String get noDetected;

  /// No description provided for @quantity.
  ///
  /// In fr, this message translates to:
  /// **'Quantité'**
  String get quantity;

  /// No description provided for @unit.
  ///
  /// In fr, this message translates to:
  /// **'Unité'**
  String get unit;

  /// No description provided for @noUnit.
  ///
  /// In fr, this message translates to:
  /// **'Sans unité'**
  String get noUnit;

  /// No description provided for @quantityInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Quantité invalide (3 décimales au plus).'**
  String get quantityInvalid;

  /// No description provided for @unit_kg.
  ///
  /// In fr, this message translates to:
  /// **'kg'**
  String get unit_kg;

  /// No description provided for @unit_g.
  ///
  /// In fr, this message translates to:
  /// **'g'**
  String get unit_g;

  /// No description provided for @unit_l.
  ///
  /// In fr, this message translates to:
  /// **'litre'**
  String get unit_l;

  /// No description provided for @unit_piece.
  ///
  /// In fr, this message translates to:
  /// **'pièce(s)'**
  String get unit_piece;

  /// No description provided for @unit_tray.
  ///
  /// In fr, this message translates to:
  /// **'plateau'**
  String get unit_tray;

  /// No description provided for @unit_pack.
  ///
  /// In fr, this message translates to:
  /// **'paquet'**
  String get unit_pack;

  /// No description provided for @unit_box.
  ///
  /// In fr, this message translates to:
  /// **'boîte'**
  String get unit_box;

  /// No description provided for @unit_bottle.
  ///
  /// In fr, this message translates to:
  /// **'bouteille'**
  String get unit_bottle;

  /// No description provided for @amountUnchanged.
  ///
  /// In fr, this message translates to:
  /// **'Le montant saisi reste inchangé.'**
  String get amountUnchanged;

  /// No description provided for @voiceNoteTitle.
  ///
  /// In fr, this message translates to:
  /// **'Note vocale'**
  String get voiceNoteTitle;

  /// No description provided for @speakNaturally.
  ///
  /// In fr, this message translates to:
  /// **'Parlez naturellement'**
  String get speakNaturally;

  /// No description provided for @inTunisianDialect.
  ///
  /// In fr, this message translates to:
  /// **'En dialecte tunisien'**
  String get inTunisianDialect;

  /// No description provided for @voiceWillBeText.
  ///
  /// In fr, this message translates to:
  /// **'Votre vocal sera transformé en texte.'**
  String get voiceWillBeText;

  /// No description provided for @startRecording.
  ///
  /// In fr, this message translates to:
  /// **'Commencer l’enregistrement'**
  String get startRecording;

  /// No description provided for @stopRecording.
  ///
  /// In fr, this message translates to:
  /// **'Arrêter l’enregistrement'**
  String get stopRecording;

  /// No description provided for @recordVoice.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer un vocal'**
  String get recordVoice;

  /// No description provided for @voiceConsentTitle.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le vocal ?'**
  String get voiceConsentTitle;

  /// No description provided for @voiceConsentText.
  ///
  /// In fr, this message translates to:
  /// **'L’audio est envoyé à notre serveur puis à un service de transcription. Il est gardé 30 jours au plus puis supprimé. Le montant n’est jamais modifié.'**
  String get voiceConsentText;

  /// No description provided for @accept.
  ///
  /// In fr, this message translates to:
  /// **'J’accepte'**
  String get accept;

  /// No description provided for @micDenied.
  ///
  /// In fr, this message translates to:
  /// **'Micro refusé. Vous pouvez écrire la note à la main.'**
  String get micDenied;

  /// No description provided for @recordingUnsupported.
  ///
  /// In fr, this message translates to:
  /// **'L’enregistrement n’est pas disponible sur cet appareil. Écrivez la note.'**
  String get recordingUnsupported;

  /// No description provided for @writeNote.
  ///
  /// In fr, this message translates to:
  /// **'Écrire la note'**
  String get writeNote;

  /// No description provided for @sendingVoice.
  ///
  /// In fr, this message translates to:
  /// **'Envoi du vocal…'**
  String get sendingVoice;

  /// No description provided for @transcribing.
  ///
  /// In fr, this message translates to:
  /// **'Transcription en cours…'**
  String get transcribing;

  /// No description provided for @pendingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Transcription en attente'**
  String get pendingTitle;

  /// No description provided for @pendingText.
  ///
  /// In fr, this message translates to:
  /// **'Le vocal est gardé sur l’appareil. Réessayez quand le réseau revient.'**
  String get pendingText;

  /// No description provided for @retrySend.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer l’envoi'**
  String get retrySend;

  /// No description provided for @continueWithout.
  ///
  /// In fr, this message translates to:
  /// **'Continuer sans transcription'**
  String get continueWithout;

  /// No description provided for @voiceFailed.
  ///
  /// In fr, this message translates to:
  /// **'La transcription a échoué.'**
  String get voiceFailed;

  /// No description provided for @voiceEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Rien n’a été compris. Réessayez ou écrivez la note.'**
  String get voiceEmpty;

  /// No description provided for @voiceQuota.
  ///
  /// In fr, this message translates to:
  /// **'Quota vocal atteint ce mois-ci. Écrivez la note.'**
  String get voiceQuota;

  /// No description provided for @voiceUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Vocal indisponible pour le moment. Écrivez la note.'**
  String get voiceUnavailable;

  /// No description provided for @listenVoice.
  ///
  /// In fr, this message translates to:
  /// **'Écouter le vocal'**
  String get listenVoice;

  /// No description provided for @replayVoice.
  ///
  /// In fr, this message translates to:
  /// **'Réécouter le vocal'**
  String get replayVoice;

  /// No description provided for @settingsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Réglages'**
  String get settingsTitle;

  /// No description provided for @account.
  ///
  /// In fr, this message translates to:
  /// **'Compte'**
  String get account;

  /// No description provided for @tradeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Métier'**
  String get tradeLabel;

  /// No description provided for @tradeChanged.
  ///
  /// In fr, this message translates to:
  /// **'Métier enregistré. Vos notes ne changent pas.'**
  String get tradeChanged;

  /// No description provided for @creditLimit.
  ///
  /// In fr, this message translates to:
  /// **'Plafond global'**
  String get creditLimit;

  /// No description provided for @limitOff.
  ///
  /// In fr, this message translates to:
  /// **'Désactivé'**
  String get limitOff;

  /// No description provided for @security.
  ///
  /// In fr, this message translates to:
  /// **'Sécurité'**
  String get security;

  /// No description provided for @backup.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegarde'**
  String get backup;

  /// No description provided for @backupText.
  ///
  /// In fr, this message translates to:
  /// **'Vos opérations sont enregistrées sur le serveur Karneti.'**
  String get backupText;

  /// No description provided for @logout.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter'**
  String get logout;

  /// No description provided for @logoutConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter de cet appareil ?'**
  String get logoutConfirm;

  /// No description provided for @languageTitle.
  ///
  /// In fr, this message translates to:
  /// **'Langue de l’application'**
  String get languageTitle;

  /// No description provided for @languageHelp.
  ///
  /// In fr, this message translates to:
  /// **'L’arabe s’affiche de droite à gauche.'**
  String get languageHelp;

  /// No description provided for @languageSaved.
  ///
  /// In fr, this message translates to:
  /// **'Langue enregistrée.'**
  String get languageSaved;

  /// No description provided for @changePassword.
  ///
  /// In fr, this message translates to:
  /// **'Changer le mot de passe'**
  String get changePassword;

  /// No description provided for @currentPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe actuel'**
  String get currentPassword;

  /// No description provided for @passwordChanged.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe changé. Les autres appareils sont déconnectés.'**
  String get passwordChanged;

  /// No description provided for @errWrongPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe actuel incorrect.'**
  String get errWrongPassword;

  /// No description provided for @errForbidden.
  ///
  /// In fr, this message translates to:
  /// **'Action réservée au propriétaire.'**
  String get errForbidden;

  /// No description provided for @localLock.
  ///
  /// In fr, this message translates to:
  /// **'Verrouillage de l’application'**
  String get localLock;

  /// No description provided for @localLockHelp.
  ///
  /// In fr, this message translates to:
  /// **'Code PIN demandé à l’ouverture de Karneti sur cet appareil.'**
  String get localLockHelp;

  /// No description provided for @lockUnsupported.
  ///
  /// In fr, this message translates to:
  /// **'Verrouillage local indisponible ici. Votre session reste protégée par le serveur.'**
  String get lockUnsupported;

  /// No description provided for @choosePin.
  ///
  /// In fr, this message translates to:
  /// **'Choisir un code PIN'**
  String get choosePin;

  /// No description provided for @confirmPin.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer le code PIN'**
  String get confirmPin;

  /// No description provided for @pinRule.
  ///
  /// In fr, this message translates to:
  /// **'4 à 6 chiffres'**
  String get pinRule;

  /// No description provided for @pinsDiffer.
  ///
  /// In fr, this message translates to:
  /// **'Les codes ne correspondent pas'**
  String get pinsDiffer;

  /// No description provided for @pinEnabled.
  ///
  /// In fr, this message translates to:
  /// **'Verrouillage activé.'**
  String get pinEnabled;

  /// No description provided for @pinDisabled.
  ///
  /// In fr, this message translates to:
  /// **'Verrouillage désactivé.'**
  String get pinDisabled;

  /// No description provided for @biometricUnlock.
  ///
  /// In fr, this message translates to:
  /// **'Déverrouiller par empreinte ou visage'**
  String get biometricUnlock;

  /// No description provided for @biometricUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Biométrie indisponible sur cet appareil.'**
  String get biometricUnavailable;

  /// No description provided for @unlockTitle.
  ///
  /// In fr, this message translates to:
  /// **'Karneti est verrouillé'**
  String get unlockTitle;

  /// No description provided for @enterPin.
  ///
  /// In fr, this message translates to:
  /// **'Entrez votre code PIN'**
  String get enterPin;

  /// No description provided for @unlock.
  ///
  /// In fr, this message translates to:
  /// **'Déverrouiller'**
  String get unlock;

  /// No description provided for @wrongPin.
  ///
  /// In fr, this message translates to:
  /// **'Code incorrect. {count} essais restants.'**
  String wrongPin(int count);

  /// No description provided for @pinThrottled.
  ///
  /// In fr, this message translates to:
  /// **'Trop d’essais. Réessayez dans {seconds} s.'**
  String pinThrottled(int seconds);

  /// No description provided for @pinWiped.
  ///
  /// In fr, this message translates to:
  /// **'Trop d’essais. Reconnectez-vous avec votre mot de passe.'**
  String get pinWiped;

  /// No description provided for @offlineExpired.
  ///
  /// In fr, this message translates to:
  /// **'Connexion requise : reconnectez-vous en ligne.'**
  String get offlineExpired;

  /// No description provided for @useBiometrics.
  ///
  /// In fr, this message translates to:
  /// **'Utiliser la biométrie'**
  String get useBiometrics;

  /// No description provided for @unlockReason.
  ///
  /// In fr, this message translates to:
  /// **'Déverrouiller Karneti'**
  String get unlockReason;

  /// No description provided for @usePassword.
  ///
  /// In fr, this message translates to:
  /// **'Se reconnecter avec le mot de passe'**
  String get usePassword;

  /// No description provided for @statementTitle.
  ///
  /// In fr, this message translates to:
  /// **'Relevé'**
  String get statementTitle;

  /// No description provided for @statementOf.
  ///
  /// In fr, this message translates to:
  /// **'Relevé de {name}'**
  String statementOf(String name);

  /// No description provided for @statementDate.
  ///
  /// In fr, this message translates to:
  /// **'Établi le {date}'**
  String statementDate(String date);

  /// No description provided for @seeStatement.
  ///
  /// In fr, this message translates to:
  /// **'Voir le relevé'**
  String get seeStatement;

  /// No description provided for @totalPurchases.
  ///
  /// In fr, this message translates to:
  /// **'Total des achats'**
  String get totalPurchases;

  /// No description provided for @moneyReceived.
  ///
  /// In fr, this message translates to:
  /// **'Argent reçu'**
  String get moneyReceived;

  /// No description provided for @correctionsTotal.
  ///
  /// In fr, this message translates to:
  /// **'Corrections'**
  String get correctionsTotal;

  /// No description provided for @balanceDue.
  ///
  /// In fr, this message translates to:
  /// **'Solde à payer'**
  String get balanceDue;

  /// No description provided for @openingBalance.
  ///
  /// In fr, this message translates to:
  /// **'Solde au début de la période'**
  String get openingBalance;

  /// No description provided for @periodAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout'**
  String get periodAll;

  /// No description provided for @periodMonth.
  ///
  /// In fr, this message translates to:
  /// **'Ce mois'**
  String get periodMonth;

  /// No description provided for @period30.
  ///
  /// In fr, this message translates to:
  /// **'30 jours'**
  String get period30;

  /// No description provided for @shareWhatsApp.
  ///
  /// In fr, this message translates to:
  /// **'Partager sur WhatsApp'**
  String get shareWhatsApp;

  /// No description provided for @savePdf.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer PDF'**
  String get savePdf;

  /// No description provided for @pdfSaved.
  ///
  /// In fr, this message translates to:
  /// **'PDF enregistré.'**
  String get pdfSaved;

  /// No description provided for @shareHint.
  ///
  /// In fr, this message translates to:
  /// **'Rien n’est envoyé automatiquement : vous choisissez l’application.'**
  String get shareHint;

  /// No description provided for @notSynced.
  ///
  /// In fr, this message translates to:
  /// **'Non synchronisé : chiffres de la dernière consultation.'**
  String get notSynced;

  /// No description provided for @statementTruncated.
  ///
  /// In fr, this message translates to:
  /// **'Seules les 1000 dernières opérations sont listées ; les totaux couvrent toute la période.'**
  String get statementTruncated;

  /// No description provided for @generatedBy.
  ///
  /// In fr, this message translates to:
  /// **'Établi avec Karneti'**
  String get generatedBy;

  /// No description provided for @receiptTitle.
  ///
  /// In fr, this message translates to:
  /// **'Reçu'**
  String get receiptTitle;

  /// No description provided for @dateLabel.
  ///
  /// In fr, this message translates to:
  /// **'Date'**
  String get dateLabel;

  /// No description provided for @operation.
  ///
  /// In fr, this message translates to:
  /// **'Opération'**
  String get operation;

  /// No description provided for @balanceLabel.
  ///
  /// In fr, this message translates to:
  /// **'Solde'**
  String get balanceLabel;

  /// No description provided for @amountsInDt.
  ///
  /// In fr, this message translates to:
  /// **'Montants en dinars tunisiens (DT), 3 décimales.'**
  String get amountsInDt;

  /// No description provided for @statementFile.
  ///
  /// In fr, this message translates to:
  /// **'releve'**
  String get statementFile;

  /// No description provided for @receiptFile.
  ///
  /// In fr, this message translates to:
  /// **'recu'**
  String get receiptFile;

  /// No description provided for @syncTitle.
  ///
  /// In fr, this message translates to:
  /// **'Synchronisation'**
  String get syncTitle;

  /// No description provided for @pendingOps.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 opération en attente d’envoi} other{{count} opérations en attente d’envoi}}'**
  String pendingOps(int count);

  /// No description provided for @rejectedOps.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 opération refusée par le serveur} other{{count} opérations refusées par le serveur}}'**
  String rejectedOps(int count);

  /// No description provided for @syncNow.
  ///
  /// In fr, this message translates to:
  /// **'Synchroniser maintenant'**
  String get syncNow;

  /// No description provided for @allSynced.
  ///
  /// In fr, this message translates to:
  /// **'Tout est à jour.'**
  String get allSynced;

  /// No description provided for @pendingTag.
  ///
  /// In fr, this message translates to:
  /// **'À sauvegarder'**
  String get pendingTag;

  /// No description provided for @rejectedTag.
  ///
  /// In fr, this message translates to:
  /// **'À vérifier'**
  String get rejectedTag;

  /// No description provided for @savedOnDevice.
  ///
  /// In fr, this message translates to:
  /// **'Enregistré sur cet appareil. Envoi automatique au retour d’Internet.'**
  String get savedOnDevice;

  /// No description provided for @confirmedBalance.
  ///
  /// In fr, this message translates to:
  /// **'Solde confirmé : {amount} DT'**
  String confirmedBalance(String amount);

  /// No description provided for @removeRejected.
  ///
  /// In fr, this message translates to:
  /// **'Retirer'**
  String get removeRejected;

  /// No description provided for @rejectedHelp.
  ///
  /// In fr, this message translates to:
  /// **'Une opération refusée ne compte pas dans le solde. Retirez-la puis refaites-la si besoin.'**
  String get rejectedHelp;

  /// No description provided for @webOnlineOnly.
  ///
  /// In fr, this message translates to:
  /// **'Sur le Web, Karneti fonctionne seulement avec Internet.'**
  String get webOnlineOnly;

  /// No description provided for @offlineReadOnly.
  ///
  /// In fr, this message translates to:
  /// **'Sans Internet, ce réglage est en lecture seule.'**
  String get offlineReadOnly;

  /// No description provided for @recreateOp.
  ///
  /// In fr, this message translates to:
  /// **'Refaire'**
  String get recreateOp;

  /// No description provided for @logoutBlockedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore sauvegardé'**
  String get logoutBlockedTitle;

  /// No description provided for @logoutBlockedText.
  ///
  /// In fr, this message translates to:
  /// **'Des opérations de cet appareil ne sont pas encore sur le serveur. Restez connecté jusqu’à ce que tout soit à jour.'**
  String get logoutBlockedText;

  /// No description provided for @stayConnected.
  ///
  /// In fr, this message translates to:
  /// **'Rester connecté'**
  String get stayConnected;

  /// No description provided for @logoutNeedsNetwork.
  ///
  /// In fr, this message translates to:
  /// **'Connexion Internet requise pour se déconnecter.'**
  String get logoutNeedsNetwork;

  /// No description provided for @logoutOfflineLocked.
  ///
  /// In fr, this message translates to:
  /// **'Sans Internet : Karneti est verrouillé au lieu d’être déconnecté.'**
  String get logoutOfflineLocked;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
