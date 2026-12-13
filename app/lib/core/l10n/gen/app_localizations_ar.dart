// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'كرنتي';

  @override
  String get tagline => 'كرنيك في جيبك.';

  @override
  String get tabHome => 'الرئيسية';

  @override
  String get tabCustomers => 'الحرفاء';

  @override
  String get tabSettings => 'الإعدادات';

  @override
  String get currency => 'د.ت';

  @override
  String get statusOwes => 'باقي للخلاص';

  @override
  String get statusNearLimit => 'انتباه: قريب من السقف';

  @override
  String get statusBlocked => 'تجاوز السقف';

  @override
  String get statusPaid => 'خالص';

  @override
  String get offlineBanner => 'بدون إنترنت. يمكنك مواصلة العمل.';

  @override
  String get confirm => 'تأكيد';

  @override
  String get cancel => 'إلغاء';

  @override
  String get comingSoon => 'الشاشة قيد الإعداد.';

  @override
  String get emptyCustomers => 'لا يوجد حرفاء حاليا.';

  @override
  String get designPreview => 'معاينة التصميم';

  @override
  String get amountLabel => 'المبلغ';

  @override
  String get amountInvalid => 'مبلغ غير صالح';

  @override
  String get amountTooPrecise => 'ثلاثة أرقام بعد الفاصل كحد أقصى';

  @override
  String get amountTooLarge => 'المبلغ كبير جدا';

  @override
  String get addCredit => 'إضافة كريدي';

  @override
  String get receiveMoney => 'استلام فلوس';

  @override
  String get welcomeBack => 'مرحبا بعودتك!';

  @override
  String get loginSubtitle => 'لقى الكريديات متاع حانوتك.';

  @override
  String get loginField => 'الهاتف أو البريد الإلكتروني';

  @override
  String get loginHint => 'المعرّف متاعك';

  @override
  String get passwordField => 'كلمة السر';

  @override
  String get passwordHint => 'كلمة السر متاعك';

  @override
  String get forgotPassword => 'نسيت كلمة السر؟';

  @override
  String get signIn => 'دخول';

  @override
  String get createAccount => 'إنشاء حساب';

  @override
  String get showPassword => 'إظهار كلمة السر';

  @override
  String get hidePassword => 'إخفاء كلمة السر';

  @override
  String get registerTitle => 'إنشاء حسابك';

  @override
  String get registerSubtitle => 'شوية معلومات ونبداو.';

  @override
  String get firstName => 'الاسم';

  @override
  String get passwordRule => '8 حروف أو أكثر';

  @override
  String get confirmPassword => 'تأكيد كلمة السر';

  @override
  String get confirmHint => 'عاود كلمة السر';

  @override
  String get createMyAccount => 'إنشاء حسابي';

  @override
  String get alreadyRegistered => 'عندك حساب؟ ادخل';

  @override
  String get forgotTitle => 'نسيت كلمة السر؟';

  @override
  String get forgotSubtitle => 'اكتب الهاتف أو البريد باش تسترجع حسابك.';

  @override
  String get sendCode => 'ابعث الرمز';

  @override
  String get codeSingleUse => 'الرمز يُستعمل مرة واحدة.';

  @override
  String get resetTitle => 'اختار كلمة سر';

  @override
  String get resetSubtitle => 'اكتب الرمز اللي وصلك واختار كلمة سر جديدة.';

  @override
  String get codeField => 'رمز التحقق';

  @override
  String get newPassword => 'كلمة سر جديدة';

  @override
  String get save => 'حفظ';

  @override
  String get resendCode => 'عاود ابعث الرمز';

  @override
  String get forgotSent => 'إذا الحساب موجود، تبعث رمز.';

  @override
  String get resetDone => 'تبدلت كلمة السر. ادخل من جديد.';

  @override
  String get sessionClosed => 'تسكّرت الجلسة';

  @override
  String get seeYou => 'إلى اللقاء!';

  @override
  String get loggedOutText => 'خرجت من حسابك. ادخل من جديد باش تلقى حانوتك.';

  @override
  String get fieldRequired => 'خانة إجبارية';

  @override
  String get passwordsDiffer => 'كلمتا السر موش كيف كيف';

  @override
  String get errBadCredentials => 'المعرّف أو كلمة السر غالطين.';

  @override
  String get errLoginTaken => 'فما حساب بهذا المعرّف.';

  @override
  String get errWeakPassword => 'كلمة السر لازم 8 حروف أو أكثر.';

  @override
  String get errInvalidLogin => 'رقم هاتف أو بريد غير صالح.';

  @override
  String get errPhoneNotSupported =>
      'التسجيل بالهاتف موش متوفر توا. استعمل بريد إلكتروني.';

  @override
  String get errInvalidCode => 'الرمز غالط أو فات وقتو.';

  @override
  String get errRateLimited => 'برشا محاولات. عاود بعد شوية.';

  @override
  String get errNetwork => 'ما فماش اتصال بالسيرفر. ثبّت في الإنترنت.';

  @override
  String get errSession => 'الجلسة وفات. ادخل من جديد.';

  @override
  String get errGeneric => 'صار مشكل. عاود جرّب.';

  @override
  String welcomeName(String name) {
    return 'مرحبا، $name!';
  }

  @override
  String get onboardingSubtitle => 'اختيار واحد واللغة';

  @override
  String get tradeQuestion => 'شنوة خدمتك؟';

  @override
  String get tradeHelp => 'باش نفهمو خير الكلمات في الفوكالات متاعك.';

  @override
  String get tradeGROCERY => 'عطرية';

  @override
  String get tradePRODUCE => 'خضرة وغلة';

  @override
  String get tradeCLOTHING => 'حوايج';

  @override
  String get tradeMECHANIC => 'ميكانيك';

  @override
  String get tradeHARDWARE => 'قنقالري';

  @override
  String get tradeOTHER => 'آخر';

  @override
  String get languageLabel => 'اللغة';

  @override
  String get french => 'الفرنسية';

  @override
  String get arabic => 'العربية';

  @override
  String get start => 'ابدا';

  @override
  String get chooseTrade => 'اختار خدمة.';

  @override
  String get myCustomers => 'حرفائي';

  @override
  String get searchCustomer => 'لوّج على حريف';

  @override
  String get newCustomer => 'حريف جديد';

  @override
  String get onlyNameRequired => 'الاسم برك إجباري';

  @override
  String get nameEnough => 'الاسم يكفي باش تبدا.';

  @override
  String get customerName => 'اسم الحريف';

  @override
  String get phoneOptional => 'الهاتف (اختياري)';

  @override
  String get phoneHint => 'مثال 20 123 456';

  @override
  String get noteOptional => 'ملاحظة (اختيارية)';

  @override
  String get noteHint => 'مثال جار الحانوت';

  @override
  String get addCustomer => 'زيد الحريف';

  @override
  String get owesYou => 'عليه ليك';

  @override
  String get hePaid => 'خلّص';

  @override
  String get lastOperations => 'آخر العمليات';

  @override
  String get seeAll => 'شوف الكل';

  @override
  String get pickCustomer => 'اختار حريف';

  @override
  String get tapAName => 'انقر على اسم';

  @override
  String get tapHint => 'انقر على حريف باش تكتب المبلغ.';

  @override
  String get editCustomer => 'بدّل الحريف';

  @override
  String get archiveCustomer => 'أرشف الحريف';

  @override
  String get archiveOnlyZero => 'الأرشفة ممكنة كان إذا خلّص الكل.';

  @override
  String get statusLimitReached => 'الكريدي مسكّر';

  @override
  String get noResults => 'ما فماش حريف هكا.';

  @override
  String get errVersionConflict => 'تبدّل في جهاز آخر. عاود حمّل.';

  @override
  String get errHasBalance => 'الحريف هذا مازال عليه فلوس.';

  @override
  String get retry => 'عاود';

  @override
  String get noOperations => 'ما فماش عمليات توا.';

  @override
  String get archiveConfirm =>
      'الحريف باش يختفي من القائمة. التاريخ متاعو يبقى.';

  @override
  String get creditAmount => 'مبلغ الكريدي';

  @override
  String get purchaseNote => 'ملاحظة المشتريات (اختيارية)';

  @override
  String get purchaseNoteHint => 'مثال 2 كيلو طماطم، 3 خبزات';

  @override
  String get newBalance => 'الرصيد الجديد';

  @override
  String get saveCredit => 'سجّل الكريدي';

  @override
  String get selectedCustomer => 'الحريف المختار';

  @override
  String canStillTake(String amount) {
    return 'ينجم ياخذ زادة $amount د.ت';
  }

  @override
  String afterCreditReached(String amount) {
    return 'بعد الكريدي هذا: $amount د.ت. السقف باش يتعبّى.';
  }

  @override
  String get needPaymentFirst => 'لازم خلاص قبل كريدي جديد.';

  @override
  String creditBlocked(String limit) {
    return 'الكريدي مسكّر: الأقصى $limit د.ت.';
  }

  @override
  String youCanAddAtMost(String amount) {
    return 'تنجم تزيد $amount د.ت على الأكثر.';
  }

  @override
  String get balanceAfter => 'الرصيد بعد الزيادة';

  @override
  String get creditAdded => 'تزاد الكريدي!';

  @override
  String nowOwes(String name, String amount) {
    return '$name عليه توا $amount د.ت.';
  }

  @override
  String limitNearAlert(String limit) {
    return 'انتباه: قريب من سقف $limit د.ت.';
  }

  @override
  String get amountReference => 'المبلغ المكتوب هو المرجع';

  @override
  String get done => 'تمّ';

  @override
  String get seeDetail => 'شوف التفاصيل';

  @override
  String get limitTitle => 'سقف الكريدي';

  @override
  String get limitSubtitle => 'قاعدة وحدة لكل الحرفاء';

  @override
  String get sameLimitAll => 'نفس السقف لكل الحرفاء.';

  @override
  String get limitEnabled => 'السقف مفعّل';

  @override
  String get appliedToShop => 'على الحانوت الكل';

  @override
  String get maxPerCustomer => 'الأقصى لكل حريف';

  @override
  String alertFrom90(String amount) {
    return 'تنبيه أوتوماتيكي من 90% ($amount د.ت).';
  }

  @override
  String get beyondLimitNoCredit => 'فوق السقف، ما ينجم يتزاد حتى كريدي.';

  @override
  String lowerLimitWarning(String count) {
    return '$count حريف فاتو السقف هذا: الرصيد متاعهم يبقى، الخلاص برك ممكن.';
  }

  @override
  String get limitSaved => 'تسجّل السقف.';

  @override
  String get errLimitExceeded => 'تجاوز السقف.';

  @override
  String get paymentSaved => 'تسجّل الخلاص';

  @override
  String get shareReceipt => 'بعث الوصل';

  @override
  String get howMuchPaid => 'قدّاش خلّص؟';

  @override
  String payAll(String amount) {
    return 'خلّص الكل: $amount د.ت';
  }

  @override
  String get remainingToPay => 'باقي يخلّص';

  @override
  String get confirmPayment => 'أكّد الخلاص';

  @override
  String paymentTooHigh(String amount) {
    return 'الخلاص أكثر من اللي عليه ($amount د.ت).';
  }

  @override
  String get nothingToPay => 'الحريف هذا ما عليه شي.';

  @override
  String historyOf(String name) {
    return 'تاريخ $name';
  }

  @override
  String get allOperations => 'العمليات الكل';

  @override
  String get loadMore => 'زيد ورّي';

  @override
  String get entryCredit => 'شراء بالكريدي';

  @override
  String get entryPayment => 'فلوس وصلت';

  @override
  String get entryReversal => 'تصحيح';

  @override
  String get reversedTag => 'تصحّح';

  @override
  String get creditDetail => 'تفاصيل الشراء';

  @override
  String get paymentDetail => 'تفاصيل الخلاص';

  @override
  String get correctionDetail => 'تفاصيل التصحيح';

  @override
  String get creditRecorded => 'كريدي مسجّل';

  @override
  String get purchaseNoteTitle => 'ملاحظة المشتريات';

  @override
  String recordedOn(String date) {
    return 'تسجّل في السيرفر نهار $date';
  }

  @override
  String get reportError => 'بلّغ على غلطة';

  @override
  String get correctError => 'صلّح غلطة';

  @override
  String get creditConcerned => 'الكريدي المعني';

  @override
  String get why => 'علاش؟';

  @override
  String get whyHint => 'مثلا: مبلغ غالط';

  @override
  String get reversalExplain =>
      'الكريدي الأصلي يقعد في التاريخ. التصحيح يلغي مبلغو.';

  @override
  String get confirmCorrection => 'أكّد التصحيح';

  @override
  String get reasonRequired => 'اكتب سبب التصحيح.';

  @override
  String correctionReason(String reason) {
    return 'السبب: $reason';
  }

  @override
  String get correctionSaved => 'التصحيح تسجّل';

  @override
  String get alreadyCorrected => 'الكريدي هذا تصحّح قبل.';

  @override
  String get cannotCorrect => 'ما ينجمش يتصحّح: الرصيد يولّي ناقص.';

  @override
  String get myShop => 'حانوتي';

  @override
  String get customersOweMe => 'الحرفاء عليهم ليّ';

  @override
  String debtorsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count حرفاء عليهم كريدي',
      one: 'حريف واحد عليه كريدي',
      zero: 'حتى حريف ما عليه كريدي',
    );
    return '$_temp0';
  }

  @override
  String debtorsLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'حرفاء عليهم كريدي',
      one: 'حريف عليه كريدي',
    );
    return '$_temp0';
  }

  @override
  String get addFirstCustomer => 'زيد أوّل حريف';

  @override
  String get noCustomersYet => 'الكرني فارغ. ابدا بزيادة حريف.';

  @override
  String get checkVoice => 'راجع الفوكال';

  @override
  String get recognizedText => 'النص المفهوم — راجعو';

  @override
  String get detectedPurchases => 'المشتريات اللي تلقات';

  @override
  String get quantityAndUnit => 'الكمية والوحدة';

  @override
  String get toCheck => 'لازم تتراجع';

  @override
  String get unknownProduct => 'سلعة موش معروفة';

  @override
  String get editText => 'بدّل النص';

  @override
  String get useThisNote => 'استعمل الملاحظة هذي';

  @override
  String get ignoreItem => 'تجاهل';

  @override
  String get noDetected => 'ما تلقينا حتى شراء. النص يقعد في الملاحظة.';

  @override
  String get quantity => 'الكمية';

  @override
  String get unit => 'الوحدة';

  @override
  String get noUnit => 'بلا وحدة';

  @override
  String get quantityInvalid => 'كمية غالطة (3 أرقام بعد الفاصل أقصى حد).';

  @override
  String get unit_kg => 'كغ';

  @override
  String get unit_g => 'غ';

  @override
  String get unit_l => 'لتر';

  @override
  String get unit_piece => 'حبة';

  @override
  String get unit_tray => 'بلاطو';

  @override
  String get unit_pack => 'باكو';

  @override
  String get unit_box => 'علبة';

  @override
  String get unit_bottle => 'دبوزة';

  @override
  String get amountUnchanged => 'المبلغ اللي كتبتو ما يتبدّلش.';

  @override
  String get voiceNoteTitle => 'ملاحظة صوتية';

  @override
  String get speakNaturally => 'احكي على راحتك';

  @override
  String get inTunisianDialect => 'بالدارجة التونسية';

  @override
  String get voiceWillBeText => 'الفوكال متاعك باش يتحوّل لنص.';

  @override
  String get startRecording => 'ابدا التسجيل';

  @override
  String get stopRecording => 'وقّف التسجيل';

  @override
  String get recordVoice => 'سجّل فوكال';

  @override
  String get voiceConsentTitle => 'نبعثو الفوكال؟';

  @override
  String get voiceConsentText =>
      'الصوت يتبعث للسيرفر متاعنا ومبعد لخدمة تحويل لنص. يتخبّى 30 يوم أقصى حد ومبعد يتفسخ. المبلغ عمرو ما يتبدّل.';

  @override
  String get accept => 'موافق';

  @override
  String get micDenied => 'الميكرو ممنوع. تنجم تكتب الملاحظة بيدك.';

  @override
  String get recordingUnsupported =>
      'التسجيل موش متوفّر في الجهاز هذا. اكتب الملاحظة.';

  @override
  String get writeNote => 'اكتب الملاحظة';

  @override
  String get sendingVoice => 'قاعد نبعث في الفوكال…';

  @override
  String get transcribing => 'قاعد نحوّل في النص…';

  @override
  String get pendingTitle => 'التحويل لنص يستنّى';

  @override
  String get pendingText => 'الفوكال محفوظ في الجهاز. عاود كي ترجع الشبكة.';

  @override
  String get retrySend => 'عاود ابعث';

  @override
  String get continueWithout => 'كمّل بلا تحويل';

  @override
  String get voiceFailed => 'التحويل لنص ما نجحش.';

  @override
  String get voiceEmpty => 'ما فهمنا شي. عاود ولا اكتب الملاحظة.';

  @override
  String get voiceQuota => 'وصلت لحد الفوكال هالشهر. اكتب الملاحظة.';

  @override
  String get voiceUnavailable => 'الفوكال موش متوفّر توا. اكتب الملاحظة.';

  @override
  String get listenVoice => 'اسمع الفوكال';

  @override
  String get replayVoice => 'عاود اسمع الفوكال';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get account => 'الحساب';

  @override
  String get tradeLabel => 'الصنعة';

  @override
  String get tradeChanged => 'الصنعة تسجّلت. الملاحظات متاعك ما تتبدّلش.';

  @override
  String get creditLimit => 'السقف الجملي';

  @override
  String get limitOff => 'موقوف';

  @override
  String get security => 'الأمان';

  @override
  String get backup => 'النسخ الاحتياطي';

  @override
  String get backupText => 'العمليات متاعك مسجّلة في سيرفر كارنتي.';

  @override
  String get logout => 'اخرج من الحساب';

  @override
  String get logoutConfirm => 'تخرج من الحساب في الجهاز هذا؟';

  @override
  String get languageTitle => 'لغة التطبيقة';

  @override
  String get languageHelp => 'العربية تتكتب من اليمين لليسار.';

  @override
  String get languageSaved => 'اللغة تسجّلت.';

  @override
  String get changePassword => 'بدّل كلمة السر';

  @override
  String get currentPassword => 'كلمة السر الحالية';

  @override
  String get passwordChanged =>
      'كلمة السر تبدّلت. الأجهزة الأخرى خرجت من الحساب.';

  @override
  String get errWrongPassword => 'كلمة السر الحالية غالطة.';

  @override
  String get errForbidden => 'هذا الأمر للمولى برك.';

  @override
  String get localLock => 'قفل التطبيقة';

  @override
  String get localLockHelp => 'يطلب كود PIN كي تحل كارنتي في الجهاز هذا.';

  @override
  String get lockUnsupported =>
      'القفل المحلي موش متوفّر هنا. الجلسة متاعك محمية بالسيرفر.';

  @override
  String get choosePin => 'اختار كود PIN';

  @override
  String get confirmPin => 'أكّد كود PIN';

  @override
  String get pinRule => 'من 4 لـ 6 أرقام';

  @override
  String get pinsDiffer => 'الكودات موش كيف كيف';

  @override
  String get pinEnabled => 'القفل تفعّل.';

  @override
  String get pinDisabled => 'القفل توقّف.';

  @override
  String get biometricUnlock => 'حلّ بالبصمة ولا الوجه';

  @override
  String get biometricUnavailable => 'البصمة موش متوفّرة في الجهاز هذا.';

  @override
  String get unlockTitle => 'كارنتي مسكّرة';

  @override
  String get enterPin => 'دخّل كود PIN';

  @override
  String get unlock => 'حلّ';

  @override
  String wrongPin(int count) {
    return 'الكود غالط. باقي $count محاولات.';
  }

  @override
  String pinThrottled(int seconds) {
    return 'برشا محاولات. عاود بعد $seconds ثانية.';
  }

  @override
  String get pinWiped => 'برشا محاولات. ادخل من جديد بكلمة السر.';

  @override
  String get offlineExpired => 'لازمك اتصال: ادخل من جديد على الإنترنت.';

  @override
  String get useBiometrics => 'استعمل البصمة';

  @override
  String get unlockReason => 'حلّ كارنتي';

  @override
  String get usePassword => 'ادخل بكلمة السر';

  @override
  String get statementTitle => 'كشف الحساب';

  @override
  String statementOf(String name) {
    return 'كشف حساب $name';
  }

  @override
  String statementDate(String date) {
    return 'تعمل نهار $date';
  }

  @override
  String get seeStatement => 'شوف كشف الحساب';

  @override
  String get totalPurchases => 'مجموع الشراءات';

  @override
  String get moneyReceived => 'فلوس وصلت';

  @override
  String get correctionsTotal => 'تصليحات';

  @override
  String get balanceDue => 'الباقي للخلاص';

  @override
  String get openingBalance => 'الباقي في بداية المدة';

  @override
  String get periodAll => 'الكل';

  @override
  String get periodMonth => 'هالشهر';

  @override
  String get period30 => '30 يوم';

  @override
  String get shareWhatsApp => 'بعث على واتساب';

  @override
  String get savePdf => 'سجّل PDF';

  @override
  String get pdfSaved => 'الـ PDF تسجّل.';

  @override
  String get shareHint => 'حتى شي ما يتبعث وحدو: إنت تختار التطبيقة.';

  @override
  String get notSynced => 'موش متزامن: أرقام آخر مرّة.';

  @override
  String get statementTruncated =>
      'كان آخر 1000 عملية مكتوبين؛ المجاميع تشمل المدة الكل.';

  @override
  String get generatedBy => 'تعمل بكارنتي';

  @override
  String get receiptTitle => 'وصل';

  @override
  String get dateLabel => 'التاريخ';

  @override
  String get operation => 'العملية';

  @override
  String get balanceLabel => 'الباقي';

  @override
  String get amountsInDt =>
      'المبالغ بالدينار التونسي (DT)، 3 أرقام بعد الفاصل.';

  @override
  String get statementFile => 'kachf';

  @override
  String get receiptFile => 'wasl';

  @override
  String get syncTitle => 'المزامنة';

  @override
  String pendingOps(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عمليات يستنّاو باش يتبعثو',
      one: 'عملية وحدة تستنّى باش تتبعث',
    );
    return '$_temp0';
  }

  @override
  String rejectedOps(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عمليات رفضهم السيرفر',
      one: 'عملية وحدة رفضها السيرفر',
    );
    return '$_temp0';
  }

  @override
  String get syncNow => 'زامن توا';

  @override
  String get allSynced => 'كل شي محيّن.';

  @override
  String get pendingTag => 'باش يتسجّل';

  @override
  String get rejectedTag => 'لازم تثبّت';

  @override
  String get savedOnDevice => 'تسجّل في الجهاز. يتبعث وحدو كي ترجع الإنترنت.';

  @override
  String confirmedBalance(String amount) {
    return 'الباقي المؤكّد: $amount DT';
  }

  @override
  String get removeRejected => 'نحّي';

  @override
  String get rejectedHelp =>
      'العملية المرفوضة ما تتحسبش في الباقي. نحّيها وعاودها كان لازم.';

  @override
  String get webOnlineOnly => 'في الويب، كارنتي تخدم كان بالإنترنت.';

  @override
  String get offlineReadOnly => 'بلا إنترنت، الإعداد هذا للقراية برك.';

  @override
  String get recreateOp => 'عاودها';

  @override
  String get logoutBlockedTitle => 'مازال ما تسجّلش';

  @override
  String get logoutBlockedText =>
      'فما عمليات في الجهاز هذا مازالت ما وصلتش للسيرفر. خلّيك متّصل حتى يولّي كل شي محيّن.';

  @override
  String get stayConnected => 'نبقى متّصل';

  @override
  String get logoutNeedsNetwork => 'لازمك إنترنت باش تخرج.';

  @override
  String get logoutOfflineLocked => 'بلا إنترنت: كارنتي تسكّرت عوض ما تخرج.';
}
