# Graph Report - karneti  (2026-12-12)

## Corpus Check
- 483 files · ~299,974 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 4908 nodes · 9205 edges · 204 communities (151 shown, 53 thin omitted)
- Extraction: 94% EXTRACTED · 6% INFERRED · 0% AMBIGUOUS · INFERRED: 517 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- Localisations (base)
- Localisations FR
- Localisations AR
- Drift Web Worker
- Base locale Drift
- JS minifié A
- Fakes de test Flutter
- Sync hors-ligne
- JS minifié B
- Écrans de crédit
- JS minifié C
- JS minifié D
- Service Auth backend
- Comptes & onboarding API
- Config auth, OTP mail, audio
- Recherche & lexique
- Providers globaux app
- JS minifié E
- Repositories local-first
- Tests unitaires Flutter
- Skill ASO : avis
- Money backend
- Lexique produits
- Skill ASO : concurrents
- Composants UI partagés
- Écrans auth
- Verrou local biométrique
- JS minifié F
- Skill BM25
- Runner iOS
- Skill ASO : A/B tests
- Contrôleurs REST
- Repository grand livre
- JS minifié G
- Tests API auth
- Skill ASO : métadonnées
- Repository relevés
- Écran accueil / dashboard
- Skill ASO : localisation
- Skill design tokens
- Community 40
- Community 41
- Community 42
- Community 43
- Community 44
- Community 45
- Community 46
- Community 47
- Community 48
- Community 49
- Community 50
- Community 51
- Community 52
- Community 53
- Community 54
- Community 55
- Community 56
- Community 57
- Community 58
- Community 59
- Community 60
- Community 61
- Community 62
- Community 63
- Community 64
- Community 65
- Community 66
- Community 67
- Community 68
- Community 69
- Community 70
- Community 71
- Community 72
- Community 73
- Community 74
- Community 75
- Community 76
- Community 77
- Community 78
- Community 79
- Community 80
- Community 81
- Community 82
- Community 83
- Community 84
- Community 85
- Community 86
- Community 87
- Community 88
- Community 89
- Community 90
- Community 91
- Community 92
- Community 93
- Community 94
- Community 95
- Community 96
- Community 97
- Community 98
- Community 99
- Community 100
- Community 101
- Community 102
- Community 103
- Community 104
- Community 105
- Community 106
- Community 107
- Community 108
- Community 109
- Community 110
- Community 111
- Community 112
- Community 113
- Community 114
- Community 115
- Community 116
- Community 117
- Community 118
- Community 119
- Community 120
- Community 121
- Community 122
- Community 123
- Community 124
- Community 125
- Community 126
- Community 127
- Community 128
- Community 129
- Community 130
- Community 131
- Community 132
- Community 133
- Community 135
- Community 136
- Community 137
- Community 138
- Community 139
- Community 140
- Community 141
- Community 142
- Community 143
- Community 144
- Community 145
- Community 146
- Community 148
- Community 149
- Community 150
- Community 155
- Community 156
- Community 157
- Community 158
- Community 159
- Community 160
- Community 161
- Community 162
- Community 163
- Community 164
- Community 165
- Community 166
- Community 167
- Community 168
- Community 169
- Community 170
- Community 171
- Community 172
- Community 173
- Community 174
- Community 175
- Community 176
- Community 177
- Community 178
- Community 179
- Community 180
- Community 181
- Community 182
- Community 183
- Community 184
- Community 185
- Community 186
- Community 187
- Community 193
- Community 194
- Community 195
- Community 196
- Community 197
- Community 198
- Community 199

## God Nodes (most connected - your core abstractions)
1. `b()` - 141 edges
2. `h()` - 98 edges
3. `k()` - 66 edges
4. `i()` - 63 edges
5. `$0()` - 61 edges
6. `ApiException` - 42 edges
7. `Money` - 40 edges
8. `ApiTestSupport` - 37 edges
9. `gm()` - 33 edges
10. `AuthService` - 31 edges

## Surprising Connections (you probably didn't know these)
- `OnCreate` --calls--> `RegisterPlugins()`  [INFERRED]
  app/windows/runner/flutter_window.h → app/windows/flutter/generated_plugin_registrant.cc
- `wWinMain()` --calls--> `CreateAndAttachConsole()`  [INFERRED]
  app/windows/runner/main.cpp → app/windows/runner/utils.cpp
- `Win32Window::Win32Window()` --calls--> `Destroy`  [INFERRED]
  app/windows/runner/win32_window.cpp → app/windows/runner/win32_window.h
- `walkFocus()` --indirect_call--> `focusStop()`  [INFERRED]
  .claude/skills/senior-frontend/scripts/check_ui.mjs → .claude/skills/senior-frontend/scripts/page-audit.mjs
- `checkWidth()` --indirect_call--> `auditDom()`  [INFERRED]
  .claude/skills/senior-frontend/scripts/check_ui.mjs → .claude/skills/senior-frontend/scripts/page-audit.mjs

## Import Cycles
- None detected.

## Communities (204 total, 53 thin omitted)

### Community 0 - "Localisations (base)"
Cohesion: 0.01
Nodes (325): accept, account, addCredit, addCustomer, addFirstCustomer, afterCreditReached, alertFrom90, allOperations (+317 more)

### Community 1 - "Localisations FR"
Cohesion: 0.01
Nodes (312): accept, account, addCredit, addCustomer, addFirstCustomer, afterCreditReached, alertFrom90, allOperations (+304 more)

### Community 2 - "Localisations AR"
Cohesion: 0.01
Nodes (311): accept, account, addCredit, addCustomer, addFirstCustomer, afterCreditReached, alertFrom90, allOperations (+303 more)

### Community 3 - "Drift Web Worker"
Cohesion: 0.01
Nodes (59): aA(), bR(), convertAllToFastObject(), convertToFastObject(), copyProperties(), cT(), cY(), d9() (+51 more)

### Community 4 - "Base locale Drift"
Cohesion: 0.02
Nodes (104): amount, archived, attempts, audio, balance, balanceAfter, businessId, clientVoiceId (+96 more)

### Community 5 - "JS minifié A"
Cohesion: 0.06
Nodes (86): $1(), a_(), ai(), am(), aS(), av(), aY(), bI() (+78 more)

### Community 6 - "Fakes de test Flutter"
Cohesion: 0.03
Nodes (68): accept, _add, afterRetry, ahmedStatement, audio, authenticate, available, bytes (+60 more)

### Community 7 - "Sync hors-ligne"
Cohesion: 0.03
Nodes (64): applyCustomers, _b, build, bumpAttempt, _busy, confirm, confirmCustomer, create (+56 more)

### Community 8 - "JS minifié B"
Cohesion: 0.05
Nodes (64): aP(), aR(), at(), b(), b0(), bc(), bh(), bp() (+56 more)

### Community 9 - "Écrans de crédit"
Cohesion: 0.05
Nodes (61): businessProfileProvider, entryProvider, historyProvider, LedgerResult, _amount, build, _busy, createState (+53 more)

### Community 10 - "JS minifié C"
Cohesion: 0.05
Nodes (57): $0(), aC(), ak(), aW(), aX(), b6(), by(), c2() (+49 more)

### Community 11 - "JS minifié D"
Cohesion: 0.04
Nodes (63): $2(), a1(), a4(), an(), ao(), bB(), bd(), bf() (+55 more)

### Community 12 - "Service Auth backend"
Cohesion: 0.09
Nodes (17): AuthService, Me, Tokens, UserRow, OtpSender, TokenService, ApiException, SyncLog (+9 more)

### Community 13 - "Comptes & onboarding API"
Cohesion: 0.12
Nodes (12): Account, OnboardingApiTest, Account, SettingsApiTest, CustomerApiTest, Account, DashboardApiTest, Account (+4 more)

### Community 14 - "Config auth, OTP mail, audio"
Cohesion: 0.07
Nodes (23): MailOtpSender, AudioStore, DeepgramProvider, Override, VoiceProperties, Audio, Item, Row (+15 more)

### Community 15 - "Recherche & lexique"
Cohesion: 0.09
Nodes (34): org.springframework.test.context.ActiveProfiles, KarnetiApplicationTests, LexiconApiTest, OpenApiExportTest, ReliabilityTest, ApiTestSupport, DockerAvailable, DockerMissing (+26 more)

### Community 16 - "Providers globaux app"
Cohesion: 0.06
Nodes (53): localeProvider, routerProvider, outboxSyncProvider, build, _flush, authProvider, build, build (+45 more)

### Community 17 - "JS minifié E"
Cohesion: 0.06
Nodes (53): a2(), a6(), ab(), b1(), b2(), b3(), b4(), b5() (+45 more)

### Community 18 - "Repositories local-first"
Cohesion: 0.04
Nodes (50): LocalFirstCustomersRepository, LocalFirstLedgerRepository, HttpLedgerRepository, LedgerRepository, CustomersRepository, HttpCustomersRepository, main, ahmed (+42 more)

### Community 19 - "Tests unitaires Flutter"
Cohesion: 0.06
Nodes (42): main, main, mm, main, complete, main, save, seed (+34 more)

### Community 20 - "Skill ASO : avis"
Cohesion: 0.06
Nodes (28): analyze_reviews(), Any, Review analysis module for App Store Optimization. Analyzes user reviews for…, Extract frequently mentioned themes and topics. Args: reviews: List of review…, Analyzes user reviews for actionable insights., Identify bugs, crashes, and other issues from reviews. Args: reviews: List of…, Extract feature requests and desired improvements. Args: reviews: List of…, Track sentiment changes over time. Args: reviews_by_period: Dict of… (+20 more)

### Community 21 - "Money backend"
Cohesion: 0.09
Nodes (26): Override, Money, BusinessLimit, Command, Entry, EntryRow, Money, LedgerService (+18 more)

### Community 22 - "Lexique produits"
Cohesion: 0.09
Nodes (21): Lexicon, Product, Alias, DetectedItem, Item, Kind, CONJ, CURRENCY (+13 more)

### Community 23 - "Skill ASO : concurrents"
Cohesion: 0.07
Nodes (27): analyze_competitor_set(), CompetitorAnalyzer, Any, Competitor analysis module for App Store Optimization. Analyzes top…, Analyzes competitor apps to identify ASO opportunities., Identify gaps between your app and competitors. Args: your_app_data: Your app's…, Initialize competitor analyzer. Args: category: App category (e.g.,…, Analyze title structure and keyword usage. (+19 more)

### Community 24 - "Composants UI partagés"
Cohesion: 0.05
Nodes (47): AdaptiveShell, action, amount, autofocus, balance, build, _changed, createState (+39 more)

### Community 25 - "Écrans auth"
Cohesion: 0.06
Nodes (47): authRepositoryProvider, afterLogout, back, build, busy, children, _code, _confirm (+39 more)

### Community 26 - "Verrou local biométrique"
Cohesion: 0.04
Nodes (46): _auth, authenticate, available, _bio, biometric, copy, delete, _derive (+38 more)

### Community 27 - "JS minifié F"
Cohesion: 0.08
Nodes (47): aj(), aU(), C(), ce(), d4(), da(), eL(), fe() (+39 more)

### Community 28 - "Skill BM25"
Cohesion: 0.06
Nodes (32): BM25, detect_domain(), _load_csv(), BM25 ranking algorithm for text search, Lowercase, split, remove punctuation, filter short words, Build BM25 index from documents, Score all documents against query, Load CSV and return list of dicts (+24 more)

### Community 29 - "Runner iOS"
Cohesion: 0.05
Nodes (32): AppDelegate, Any, Bool, SceneDelegate, RunnerTests, RegisterGeneratedPlugins(), AppDelegate, Bool (+24 more)

### Community 30 - "Skill ASO : A/B tests"
Cohesion: 0.07
Nodes (25): ABTestPlanner, plan_ab_test(), Any, A/B testing module for App Store Optimization. Plans and tracks A/B tests for…, Plans and tracks A/B tests for ASO elements., Calculate statistical significance of test results. Args:…, Track ongoing test results and provide recommendations. Args: test_id: Test…, Generate final test report with insights and recommendations. Args: test_id:… (+17 more)

### Community 31 - "Contrôleurs REST"
Cohesion: 0.14
Nodes (17): CurrentUser, CreateRequest, CustomerController, CreditRequest, LedgerController, PaymentRequest, ReversalRequest, ReviewRequest (+9 more)

### Community 32 - "Repository grand livre"
Cohesion: 0.05
Nodes (40): alert, balance, build, credit, customerId, dio, EntriesPage, entry (+32 more)

### Community 33 - "JS minifié G"
Cohesion: 0.07
Nodes (41): a3(), a5(), aD(), az(), b8(), bG(), bz(), c5() (+33 more)

### Community 34 - "Tests API auth"
Cohesion: 0.11
Nodes (11): AuthApiTest.Outbox, AuthApiTest, SecurityHeadersTest, DeepgramLiveTest, Wer, WerTest, org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable, org.junit.jupiter.api.extension.ExtendWith (+3 more)

### Community 35 - "Skill ASO : métadonnées"
Cohesion: 0.08
Nodes (23): MetadataOptimizer, optimize_app_metadata(), Any, Metadata optimization module for App Store Optimization. Optimizes titles,…, Optimizes app store metadata for maximum discoverability and conversion., Optimize app description with keyword integration and conversion focus. Args:…, Optimize Apple's 100-character keyword field. Rules: - No spaces between commas…, Validate all metadata fields against platform character limits. Args: metadata:… (+15 more)

### Community 36 - "Repository relevés"
Cohesion: 0.05
Nodes (39): amount, asProvisional, balance, clearStatementCache, closingBalance, corrections, credits, customerBalance (+31 more)

### Community 37 - "Écran accueil / dashboard"
Cohesion: 0.06
Nodes (37): build, Dashboard, dashboardProvider, dashboardRepositoryProvider, debtors, dio, fromJson, HomeScreen (+29 more)

### Community 38 - "Skill ASO : localisation"
Cohesion: 0.08
Nodes (22): LocalizationHelper, plan_localization_strategy(), Any, Localization helper module for App Store Optimization. Manages multi-language…, Helps manage multi-language ASO optimization., Generate localized metadata with character limit considerations. Args:…, Adapt keywords for target market (not just direct translation). Args:…, Validate translated metadata for character limits and quality. Args:… (+14 more)

### Community 39 - "Skill design tokens"
Cohesion: 0.08
Nodes (35): _adjust_hue(), DesignTokenGenerator, _export_as_css(), export_tokens(), generate_animation_tokens(), generate_border_tokens(), generate_breakpoints(), _generate_color_scale() (+27 more)

### Community 40 - "Community 40"
Cohesion: 0.07
Nodes (33): $4(), aF(), aG(), bo(), bS(), bV(), cC(), cV() (+25 more)

### Community 41 - "Community 41"
Cohesion: 0.06
Nodes (34): MoneyInput, _MoneyInputState, _PasswordField, _PasswordFieldState, PinSetupScreen, _PinSetupScreenState, amount, build (+26 more)

### Community 42 - "Community 42"
Cohesion: 0.06
Nodes (34): ascii, audio, build, cancel, dio, errorCode, failed, fromJson (+26 more)

### Community 43 - "Community 43"
Cohesion: 0.12
Nodes (13): CustomerDto, CustomerService, Money, Page, Row, SearchNormalizer, Dashboard, DashboardController (+5 more)

### Community 44 - "Community 44"
Cohesion: 0.11
Nodes (20): PushRequest, PushResponse, SyncController, Change, Changes, Entry, MeterRegistry, Kind (+12 more)

### Community 45 - "Community 45"
Cohesion: 0.07
Nodes (30): afterLogout, AuthState, AuthUnknown, build, changePassword, login, logout, me (+22 more)

### Community 46 - "Community 46"
Cohesion: 0.07
Nodes (31): _archive, _busy, createState, CustomerFlow, CustomerFormScreen, _CustomerFormScreenState, CustomerList, _CustomerListState (+23 more)

### Community 47 - "Community 47"
Cohesion: 0.08
Nodes (31): PdfFonts, StatementPeriod, statementProvider, build, _busy, createState, customerId, d (+23 more)

### Community 48 - "Community 48"
Cohesion: 0.12
Nodes (27): generate_html(), main(), Generate HTML report from loop output data. If auto_refresh is True, adds a…, _call_claude(), improve_description(), main(), Path, Run `claude -p` with the prompt on stdin and return the text response. Prompt… (+19 more)

### Community 49 - "Community 49"
Cohesion: 0.07
Nodes (28): ExtractionRepository, HttpExtractionRepository, NoteReview, locale, main, setSize, textScale, wrap (+20 more)

### Community 50 - "Community 50"
Cohesion: 0.06
Nodes (30): VoiceNote, amount, _cancel, _clientVoiceId, _clock, createState, customer, dispose (+22 more)

### Community 51 - "Community 51"
Cohesion: 0.09
Nodes (31): a8(), a9(), bw(), c1(), cg(), cX(), d7(), dI() (+23 more)

### Community 52 - "Community 52"
Cohesion: 0.15
Nodes (9): SpeechToTextProvider, Transcript, Outbox, Config, FakeStt, Override, Account, VoiceApiTest (+1 more)

### Community 53 - "Community 53"
Cohesion: 0.09
Nodes (18): analyze_keyword_set(), KeywordAnalyzer, Any, Keyword analysis module for App Store Optimization. Analyzes keyword search…, Analyzes keywords for ASO effectiveness., Generate long-tail keyword variations. Args: base_keyword: Core keyword (e.g.,…, Extract potential keywords from text (descriptions, reviews). Args: text: Text…, Calculate keyword density in text. Args: text: Text to analyze (title,… (+10 more)

### Community 54 - "Community 54"
Cohesion: 0.07
Nodes (28): build, _key, _load, LocaleNotifier, _touched, base, buildTheme, button (+20 more)

### Community 55 - "Community 55"
Cohesion: 0.07
Nodes (29): auth, authRedirect, build, buildRouter, customers, designPreview, forgot, home (+21 more)

### Community 56 - "Community 56"
Cohesion: 0.07
Nodes (29): auth, biometrics, business, container, customers, dashboard, extra, _fonts (+21 more)

### Community 57 - "Community 57"
Cohesion: 0.11
Nodes (30): aE(), ah(), al(), ba(), bj(), c0(), co(), cr() (+22 more)

### Community 58 - "Community 58"
Cohesion: 0.12
Nodes (17): ASOScorer, calculate_aso_score(), Any, ASO scoring module for App Store Optimization. Calculates comprehensive ASO…, Calculates overall ASO health score and provides recommendations., Score metadata quality (0-100). Evaluates: - Title optimization - Description…, Score ratings and reviews (0-100). Evaluates: - Average rating - Total ratings…, Score keyword ranking performance (0-100). Evaluates: - Top 10 rankings - Top… (+9 more)

### Community 59 - "Community 59"
Cohesion: 0.07
Nodes (27): amount, archived, balance, balanceAfter, confirmedBalance, Customer, customerId, deltaMillimes (+19 more)

### Community 60 - "Community 60"
Cohesion: 0.07
Nodes (27): LedgerEntry, balance, bootstrap, code, cursor, customer, customers, dio (+19 more)

### Community 61 - "Community 61"
Cohesion: 0.08
Nodes (26): build, BusinessProfile, BusinessProfileNotifier, businessRepositoryProvider, CreditCheck, dio, fallback, fromJson (+18 more)

### Community 62 - "Community 62"
Cohesion: 0.09
Nodes (22): fl_register_plugins(), main(), first_frame_cb(), my_application_activate(), my_application_class_init(), my_application_dispose(), my_application_init(), my_application_local_command_line() (+14 more)

### Community 63 - "Community 63"
Cohesion: 0.09
Nodes (27): a0(), a7(), be(), bN(), cW(), d_(), d3(), dv() (+19 more)

### Community 64 - "Community 64"
Cohesion: 0.20
Nodes (12): AuthController, ChangeRequest, ForgotRequest, LoginRequest, RefreshRequest, RegisterRequest, ResetRequest, RateLimiter (+4 more)

### Community 65 - "Community 65"
Cohesion: 0.08
Nodes (24): _Adapter, calls, close, fetch, main, pumpAndSettle, pumpApp, pumpWidget (+16 more)

### Community 66 - "Community 66"
Cohesion: 0.09
Nodes (26): cd(), e(), eQ(), f_(), f0(), f5(), fB(), fC() (+18 more)

### Community 67 - "Community 67"
Cohesion: 0.14
Nodes (15): BusinessController, Money, OnboardingRequest, SettingsPatch, BusinessService, Money, Profile, Row (+7 more)

### Community 68 - "Community 68"
Cohesion: 0.08
Nodes (24): _accept, businessId, changePassword, client, _deviceId, dio, displayName, forgot (+16 more)

### Community 69 - "Community 69"
Cohesion: 0.13
Nodes (11): Failure, PAYMENT_REQUIRED, PERMANENT, RATE_LIMITED, TRANSIENT, UNKNOWN_RESULT, SttException, DeepgramProviderTest (+3 more)

### Community 70 - "Community 70"
Cohesion: 0.15
Nodes (19): BaseHTTPRequestHandler, build_run(), embed_file(), find_runs(), _find_runs_recursive(), generate_html(), get_mime_type(), _kill_port() (+11 more)

### Community 71 - "Community 71"
Cohesion: 0.09
Nodes (22): _amount, arabic, buildReceiptPdf, buildStatementPdf, day, doc, e, latin (+14 more)

### Community 72 - "Community 72"
Cohesion: 0.09
Nodes (22): copyWith, DetectedItem, dio, extract, extractionRepositoryProvider, frac, fromJson, m (+14 more)

### Community 73 - "Community 73"
Cohesion: 0.18
Nodes (11): ExtractRequest, LexiconController, Cached, Entry, Extraction, Override, LexiconService, Snapshot (+3 more)

### Community 74 - "Community 74"
Cohesion: 0.10
Nodes (19): accessToken, apiBaseUrl, ApiClient, dio, _inFlight, refreshOnce, code, data (+11 more)

### Community 75 - "Community 75"
Cohesion: 0.11
Nodes (20): _busy, complete, createState, dio, _error, icon, label, onboardingRepositoryProvider (+12 more)

### Community 76 - "Community 76"
Cohesion: 0.34
Nodes (3): Account, SyncApiTest, tools.jackson.databind.JsonNode

### Community 77 - "Community 77"
Cohesion: 0.12
Nodes (18): connectivityProvider, _flushOnce, child, createState, dispose, every, initState, SyncBanner (+10 more)

### Community 78 - "Community 78"
Cohesion: 0.12
Nodes (17): AuthRepository, HttpAuthRepository, HttpOnboardingRepository, OnboardingRepository, _Onboarding, auth, calls, complete (+9 more)

### Community 79 - "Community 79"
Cohesion: 0.22
Nodes (11): AuthProperties, JdbcClient, SecurityConfig, javax.crypto.SecretKey, org.springframework.boot.context.properties.EnableConfigurationProperties, org.springframework.context.annotation.Bean, org.springframework.context.annotation.Configuration, org.springframework.security.config.annotation.web.builders.HttpSecurity (+3 more)

### Community 80 - "Community 80"
Cohesion: 0.12
Nodes (18): _, code, compareTo, format, fromJson, hashCode, maxMillimes, millimes (+10 more)

### Community 81 - "Community 81"
Cohesion: 0.12
Nodes (15): DartProject, HWND, LPARAM, LRESULT, UINT, WPARAM, FlutterWindow, flutter_controller_ (+7 more)

### Community 82 - "Community 82"
Cohesion: 0.18
Nodes (14): wchar_t, Scale(), Create, Destroy, SetQuitOnClose, Show, UpdateTheme, Win32Window::Win32Window() (+6 more)

### Community 83 - "Community 83"
Cohesion: 0.12
Nodes (16): _accents, _arabicUnify, _arToLatin, b, customerMatches, dq, fold, latin (+8 more)

### Community 84 - "Community 84"
Cohesion: 0.21
Nodes (10): ApiProblemHandler, HttpMessageNotReadableException, MaxUploadSizeExceededException, org.springframework.core.annotation.Order, org.springframework.http.converter.HttpMessageNotReadableException, org.springframework.http.ProblemDetail, org.springframework.web.bind.annotation.ExceptionHandler, org.springframework.web.bind.annotation.RestControllerAdvice (+2 more)

### Community 85 - "Community 85"
Cohesion: 0.16
Nodes (13): args, checkWidth(), maxTabs, outDir, report, runAxe(), url, wait (+5 more)

### Community 86 - "Community 86"
Cohesion: 0.17
Nodes (14): Launch checklist module for App Store Optimization. Generates comprehensive…, aggregate_results(), calculate_stats(), generate_benchmark(), generate_markdown(), load_run_results(), main(), Path (+6 more)

### Community 87 - "Community 87"
Cohesion: 0.17
Nodes (9): LaunchChecklistGenerator, Generates comprehensive checklists for app launches and updates., Initialize checklist generator. Args: platform: 'apple', 'google', or 'both', Recommend optimal launch timing. Args: app_category: App category…, Recommend best day of week to launch., Recommend seasonal timing considerations., Analyze competitive timing considerations., Calculate optimal launch dates. (+1 more)

### Community 89 - "Community 89"
Cohesion: 0.18
Nodes (9): generate_launch_checklist(), Any, Generate Apple App Store specific checklist., Generate Google Play Store specific checklist., Generate comprehensive pre-launch checklist. Args: app_info: App information…, Generate universal (both platforms) checklist., Generate timeline with milestones leading to launch., Calculate completion summary. (+1 more)

### Community 90 - "Community 90"
Cohesion: 0.23
Nodes (15): DataClass, Insertable, UpdateCompanion, LocalCustomer, LocalCustomersCompanion, LocalEntriesCompanion, LocalEntry, LocalSetting (+7 more)

### Community 91 - "Community 91"
Cohesion: 0.15
Nodes (14): Connectivity, offlineStoreProvider, OutboxSync, _pull, _push, SyncState, syncApiProvider, SyncScreen (+6 more)

### Community 92 - "Community 92"
Cohesion: 0.36
Nodes (3): PaymentApiTest, java.util.concurrent.Future, org.springframework.test.web.servlet.ResultActions

### Community 93 - "Community 93"
Cohesion: 0.21
Nodes (7): ArchitectureDiagramGenerator, main(), Main class for architecture diagram generator functionality, Execute the main functionality, Validate the target path exists and is accessible, Perform the main analysis or operation, Generate and display the report

### Community 94 - "Community 94"
Cohesion: 0.21
Nodes (7): DependencyAnalyzer, main(), Main class for dependency analyzer functionality, Execute the main functionality, Validate the target path exists and is accessible, Perform the main analysis or operation, Generate and display the report

### Community 95 - "Community 95"
Cohesion: 0.21
Nodes (7): main(), ProjectArchitect, Main class for project architect functionality, Execute the main functionality, Validate the target path exists and is accessible, Perform the main analysis or operation, Generate and display the report

### Community 96 - "Community 96"
Cohesion: 0.21
Nodes (7): ApiLoadTester, main(), Main class for api load tester functionality, Execute the main functionality, Validate the target path exists and is accessible, Perform the main analysis or operation, Generate and display the report

### Community 97 - "Community 97"
Cohesion: 0.21
Nodes (7): ApiScaffolder, main(), Main class for api scaffolder functionality, Execute the main functionality, Validate the target path exists and is accessible, Perform the main analysis or operation, Generate and display the report

### Community 98 - "Community 98"
Cohesion: 0.21
Nodes (7): DatabaseMigrationTool, main(), Main class for database migration tool functionality, Execute the main functionality, Validate the target path exists and is accessible, Perform the main analysis or operation, Generate and display the report

### Community 99 - "Community 99"
Cohesion: 0.21
Nodes (7): CodeQualityAnalyzer, main(), Main class for code quality analyzer functionality, Execute the main functionality, Validate the target path exists and is accessible, Perform the main analysis or operation, Generate and display the report

### Community 100 - "Community 100"
Cohesion: 0.21
Nodes (7): FullstackScaffolder, main(), Main class for fullstack scaffolder functionality, Execute the main functionality, Validate the target path exists and is accessible, Perform the main analysis or operation, Generate and display the report

### Community 101 - "Community 101"
Cohesion: 0.21
Nodes (7): main(), ProjectScaffolder, Main class for project scaffolder functionality, Execute the main functionality, Validate the target path exists and is accessible, Perform the main analysis or operation, Generate and display the report

### Community 102 - "Community 102"
Cohesion: 0.21
Nodes (7): main(), PentestAutomator, Main class for pentest automator functionality, Execute the main functionality, Validate the target path exists and is accessible, Perform the main analysis or operation, Generate and display the report

### Community 103 - "Community 103"
Cohesion: 0.21
Nodes (7): main(), Main class for security auditor functionality, Execute the main functionality, Validate the target path exists and is accessible, Perform the main analysis or operation, Generate and display the report, SecurityAuditor

### Community 104 - "Community 104"
Cohesion: 0.21
Nodes (7): main(), Main class for threat modeler functionality, Execute the main functionality, Validate the target path exists and is accessible, Perform the main analysis or operation, Generate and display the report, ThreatModeler

### Community 105 - "Community 105"
Cohesion: 0.20
Nodes (11): clear, _key, MemoryTokenStore, read, SecureTokenStore, _storage, TokenStore, value (+3 more)

### Community 106 - "Community 106"
Cohesion: 0.24
Nodes (9): wWinMain(), string, wchar_t, CreateAndAttachConsole(), GetCommandLineArguments(), Utf8FromUtf16(), _In_, _In_opt_ (+1 more)

### Community 107 - "Community 107"
Cohesion: 0.25
Nodes (10): OfflineExpired, PinWiped, Throttled, Unlocked, UnlockResult, WrongPin, main, main (+2 more)

### Community 108 - "Community 108"
Cohesion: 0.18
Nodes (10): background_color, description, display, icons, name, orientation, prefer_related_applications, short_name (+2 more)

### Community 109 - "Community 109"
Cohesion: 0.29
Nodes (10): OnCreate, HWND, Win32Window, child_content_, GetClientArea, OnCreate, quit_on_close_, SetChildContent (+2 more)

### Community 110 - "Community 110"
Cohesion: 0.36
Nodes (10): HWND, LPARAM, LRESULT, UINT, WPARAM, EnableFullDpiSupportIfAvailable(), GetHandle, GetThisFromHandle (+2 more)

### Community 111 - "Community 111"
Cohesion: 0.38
Nodes (8): mvnw script, clean(), die(), exec_maven(), hash_string(), set_java_home(), trim(), verbose()

### Community 112 - "Community 112"
Cohesion: 0.20
Nodes (5): Create update cadence and feature rollout plan. Args: current_version: Current…, Calculate next version numbers., Distribute features across versions., Generate What's New template for version., Generate recommendations for update strategy.

### Community 113 - "Community 113"
Cohesion: 0.31
Nodes (8): main(), package_skill(), Path, Check if a path should be excluded from packaging., Package a skill folder into a .skill file. Args: skill_path: Path to the skill…, should_exclude(), Basic validation of a skill, validate_skill()

### Community 114 - "Community 114"
Cohesion: 0.22
Nodes (9): biometricsProvider, build, LocalLock, LockState, lockSupportedProvider, lockVaultProvider, pinHasherProvider, setPin (+1 more)

### Community 115 - "Community 115"
Cohesion: 0.36
Nodes (3): MoneyTest, org.junit.jupiter.params.ParameterizedTest, org.junit.jupiter.params.provider.ValueSource

### Community 116 - "Community 116"
Cohesion: 0.21
Nodes (6): Point, x, y, Size, height, width

### Community 117 - "Community 117"
Cohesion: 0.25
Nodes (4): Identify seasonal opportunities for ASO campaigns. Args: app_category: App…, Identify seasonal opportunities for category., Generate campaign idea for seasonal opportunity., Create implementation timeline for campaigns.

### Community 118 - "Community 118"
Cohesion: 0.29
Nodes (7): LocalCustomers, LocalEntries, LocalSettings, Outbox, SyncMeta, VoiceQueue, Table

### Community 119 - "Community 119"
Cohesion: 0.29
Nodes (6): build, DesignPreview, components.dart, ../l10n/gen/app_localizations.dart, ../money/money.dart, ../theme/app_theme.dart

### Community 120 - "Community 120"
Cohesion: 0.29
Nodes (6): customStatement, db, main, n, _run, package:drift_flutter/drift_flutter.dart

### Community 121 - "Community 121"
Cohesion: 0.33
Nodes (3): LoginNormalizer, Override, java.util.regex.Pattern

### Community 123 - "Community 123"
Cohesion: 0.40
Nodes (6): AppLocalizations, _AppLocalizationsDelegate, AppLocalizationsAr, AppLocalizationsFr, of, LocalizationsDelegate

### Community 124 - "Community 124"
Cohesion: 0.33
Nodes (6): voiceConsentProvider, voiceRecorderProvider, _consent, initState, VoiceRecordScreen, _VoiceRecordScreenState

### Community 125 - "Community 125"
Cohesion: 0.40
Nodes (6): voicePlayerProvider, voiceRepositoryProvider, build, _retryTranscription, VoicePlayButton, _waitForTranscript

### Community 126 - "Community 126"
Cohesion: 0.33
Nodes (3): Validate Apple App Store compliance., Validate Google Play Store compliance., Validate compliance with app store guidelines. Args: app_data: App data…

### Community 127 - "Community 127"
Cohesion: 0.40
Nodes (5): MoneyFormatException, ApiError, MicrophoneDenied, RecordingUnsupported, Exception

### Community 128 - "Community 128"
Cohesion: 0.40
Nodes (5): LocalFirstBusinessRepository, BusinessRepository, HttpBusinessRepository, _OfflineBusiness, FakeBusinessRepository

### Community 129 - "Community 129"
Cohesion: 0.40
Nodes (4): SyncStatus, CONFIRMED, PENDING, REJECTED

### Community 131 - "Community 131"
Cohesion: 0.50
Nodes (4): LocalFirstDashboardRepository, DashboardRepository, HttpDashboardRepository, FakeDashboardRepository

### Community 135 - "Community 135"
Cohesion: 0.67
Nodes (3): is_server_ready(), main(), Wait for server to be ready by polling the port.

### Community 136 - "Community 136"
Cohesion: 0.67
Nodes (3): _, @DriftDatabase, LocalDb

### Community 138 - "Community 138"
Cohesion: 0.67
Nodes (3): Biometrics, DeviceBiometrics, FakeBiometrics

### Community 139 - "Community 139"
Cohesion: 0.67
Nodes (3): LockVault, MemoryLockVault, SecureLockVault

### Community 140 - "Community 140"
Cohesion: 0.67
Nodes (3): HttpVoiceRepository, VoiceRepository, FakeVoiceRepository

### Community 141 - "Community 141"
Cohesion: 0.67
Nodes (3): PluginVoicePlayer, VoicePlayer, FakePlayer

### Community 142 - "Community 142"
Cohesion: 0.67
Nodes (3): PluginVoiceRecorder, VoiceRecorder, FakeRecorder

## Knowledge Gaps
- **1965 isolated node(s):** `download_rules.sh script`, `args`, `url`, `outDir`, `widths` (+1960 more)
  These have ≤1 connection - possible missing edges or undocumented components.
- **53 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `LaunchChecklistGenerator` connect `Community 87` to `Community 112`, `Community 117`, `Community 86`, `Community 89`, `Community 126`?**
  _High betweenness centrality (0.011) - this node is a cross-community bridge._
- **Why does `_` connect `Community 80` to `Community 54`, `Community 127`?**
  _High betweenness centrality (0.007) - this node is a cross-community bridge._
- **Are the 81 inferred relationships involving `b()` (e.g. with `a_()` and `ab()`) actually correct?**
  _`b()` has 81 INFERRED edges - model-reasoned connections that need verification._
- **Are the 8 inferred relationships involving `h()` (e.g. with `ce()` and `cm()`) actually correct?**
  _`h()` has 8 INFERRED edges - model-reasoned connections that need verification._
- **Are the 12 inferred relationships involving `k()` (e.g. with `$1()` and `an()`) actually correct?**
  _`k()` has 12 INFERRED edges - model-reasoned connections that need verification._
- **Are the 16 inferred relationships involving `i()` (e.g. with `$0()` and `ai()`) actually correct?**
  _`i()` has 16 INFERRED edges - model-reasoned connections that need verification._
- **What connects `download_rules.sh script`, `args`, `url` to the rest of the system?**
  _1965 weakly-connected nodes found - possible documentation gaps or missing edges._