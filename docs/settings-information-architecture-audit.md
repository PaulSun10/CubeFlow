# Settings information architecture audit

Snapshot: 2026-11-17, iPhone production Settings at `8484a742`, plus conditional DEBUG destinations. English labels are from the rendered source and English string tables; brackets indicate state, not literal text. This is a source audit, not physical usability validation. No Settings behavior was changed.

Review gate: confirm preference ownership and destination terminology before proposing a replacement hierarchy. Settings Search and the Interactive Appearance Editor are design options, not implemented or approved specifications.

Closeout recovered 2026-11-18: the existing hierarchy, preference inventory,
architecture assessment, search options, and editor preparation below are retained
without repeating the audit. No Settings implementation was changed. Final Timer
verification completed successfully before the interruption; see the separate
[maintenance closeout](test-infrastructure-stabilization.md#interrupted-run-recovery-closeout-2026-11-18).

## Current hierarchy

```text
Settings
├─ Competition Calculator [toolbar; sheet]
│  ├─ Attempts → five Time fields + Solved / +2 / DNF
│  └─ Results → Current AO5; BPA / WPA [four attempts]; Done / Reset
├─ WCA
│  ├─ WCA Sign-In → Sign in with WCA [signed out; system authorization]
│  ├─ Loading WCA Profile… / account status or profile [restoration/account state]
│  │  └─ WCA → profile/status, My Competitions, My Results,
│  │     Refresh WCA Profile or Sign in with WCA, Sign Out
│  ├─ My Competitions [signed in; also in WCA]
│  │  └─ Upcoming competitions, Past competitions (count), Bookmarked competitions
│  │     → competition/registration details and groups when available; Refresh / WCA links
│  └─ My Results [signed in; also in WCA]
│     └─ WCA profile → identity, Current Personal Records, Results by event,
│        competition/round/solve results, Refresh, Retry/error, public WCA links
├─ Storage & Cache
│  └─ Storage & Cache → Cached Data
│     ├─ Competitions → Competition List Cache / Competition Support Cache /
│     │  Competition Details Cache / Top Cubers Cache
│     ├─ WCA → WCA Results Cache
│     └─ Clear All Caches; each clear → Clear cache? → Clear Cache (or Clear All Caches) / Cancel;
│        completion alert → Done; pull to refresh sizes
├─ General
│  ├─ Language → System Default or supported language
│  └─ App Icon → Red, Orange, Yellow, Green, Teal, Turquoise, Cyan, Blue, Indigo,
│     Purple, Black, Dark Gray, Gray, Light Gray; system confirmation/error when applicable
├─ Appearance
│  ├─ App Numerals → numeral menu; Financial / Number Format / Decimal Style [Chinese]
│  ├─ Timer Tab → Live Preview [always above the inline editors]
│  │  ├─ Layout → Arrangement [non-Minimal: Classic / Split / Cards];
│  │  │  Component Order [Split: Statistics First / Diagram First];
│  │  │  Scramble Text Position → Back, Top ↔ Near Timer slider; Minimal Mode
│  │  ├─ Style
│  │  │  ├─ Timer Background → Back; Default (System), Color, Gradient, Picture
│  │  │  │  └─ Light Mode / Dark Mode color or Gradient Color stops / Remove Stop /
│  │  │  │     Angle; Choose / Clear Photo [Picture]
│  │  │  ├─ Timer Text Style → Back; Default (System) / Color / Gradient,
│  │  │  │  Timer Size, Font Design, Font Style, Preview; Timer Numerals (+ Chinese options)
│  │  │  ├─ Scramble Text Style → Back; Default (System) / Color / Gradient,
│  │  │  │  Scramble Size, Scramble Display, Font Design, Font Style, Preview
│  │  │  └─ Statistics [non-Minimal] → Back; Default (System) / Color / Gradient,
│  │  │     Average Size [Automatic in Cards], Font Design, Font Style, Preview;
│  │  │     Statistics Numerals (+ Chinese options)
│  │  │     [Font Design / Font Style open sheets with Reset; text modes use Light/Dark controls]
│  │  └─ Components
│  │     ├─ Statistics [non-Minimal] → Back; Mean / Best / Mo3 / Ao5 / Ao12 /
│  │     │  Ao50 / Ao100 / Solve Count; Arrangement [Cards with 2 or 3];
│  │     │  Positions [Cards with 2–4] → layout-specific slot pickers
│  │     ├─ Scramble Diagram [non-Minimal] → Back, Draw Scramble
│  │     │  [Classic; other layouts are Controlled by Arrangement], Draw Scramble Size
│  │     │  + Reset, Diagram line width, Scramble Colors
│  │     │  └─ Back, Puzzle, color preview, face color pickers, Reset Colors
│  │     └─ Show Next Scramble Button
│  └─ Competition Tab → Competition Card Style (List / Glass / Compact);
│     Competitions Background [Glass only]
│     └─ Same background style, Light/Dark color/gradient, and Picture controls as Timer
├─ Timing
│  ├─ WCA Inspection → WCA Inspection, Inspection Alert, Hide Elements When Solving
│  ├─ Timer Updating → Timer Updating, Timer Accuracy
│  ├─ Entering Times With
│  │  ├─ Manual Input → Input Interface, Time Interpretation, Fixed Format or Smart Default
│  │  ├─ Entering Times With, Show result popup
│  │  ├─ GAN Smart Timer [GAN-based method] → Start inspection from GAN, GAN result input
│  │  └─ Devices → status and Connected Devices, or compact Smart Cube / Smart Timer links
│  └─ Keep Screen Awake [NEW]
├─ Devices
│  └─ Connected Devices [BETA]
│     ├─ Smart Cube [BETA]
│     │  ├─ Scan / Stop Scanning; My Devices [only with saved cubes] → device/status;
│     │  │  Active Smart Cube [multiple compatible connections]; Connect when discoverable;
│     │  │  Other Devices → discovered device → Connect
│     │  ├─ Manage Smart Cube [connected saved cube; card]
│     │  │  ├─ Name, device switch/discovery when applicable, battery/live cube,
│     │  │  │  Reset Cube State, Disconnect, Forget Device → Forget this device? / Cancel
│     │  │  └─ Device details → Model, Original Device Name [renamed], Icon Color,
│     │  │     Use Default Icon Color [custom], Rename → Name / Cancel / Done,
│     │  │     Use Original Name [renamed], Auto-Connect, Connect / Scan / Disconnect,
│     │  │     Mark Solved [connected; requires trusted state] → confirmation
│     │  ├─ Virtual Cube → movable preview
│     │  ├─ Display → Show Virtual Cube; Timer Layout / Timer Position [when shown]
│     │  ├─ Scramble Progress → Current Move; Highlight Animation / Highlight Color /
│     │  │  Highlight Text [Highlight; custom color pickers as applicable],
│     │  │  Completed Moves, Recovery Display, Transition
│     │  ├─ Settings → Animation Speed, Virtual Cube Appearance, Internal Plastic,
│     │  │  Custom Plastic Color [Custom], Reflections, Virtual Cube View,
│     │  │  When Connected, Ready Sound
│     │  ├─ Mark Current State as Solved? [connection policy prompt] → Mark Solved / Continue
│     │  └─ DEBUG: Guidance Capture; with Debug Mode, Live State / Facelets / BLE /
│     │     Protocol Log / Log, toolbar log clear, and when connected Request Facelets /
│     │     Battery / Hardware, Protocol Debug, Coalesce Slice Moves, Verbose Packets,
│     │     Start Capture / Stop Capture / Copy Capture / Copy Guidance Diagnostics
│     └─ Smart Timer [BETA]
│        └─ GAN Smart Timer or device name, status/battery, Connect/Choose Device/Disconnect
│           → Choose GAN Timer sheet → discovered device, Refresh, Cancel
├─ Data Transfer
│  ├─ Import Data → Supported Import Formats (info popover); Files picker (JSON/text);
│  │  Merge Same-Named Sessions? → Merge / Keep Separate / Cancel; progress/status → Done
│  └─ Export Data → Export Format popover → CubeFlow / csTimer → Files exporter; errors → Done
├─ Development [DEBUG only; hidden in Marketing Preview]
│  ├─ Debug Mode
│  ├─ Guidance Capture → Record Guidance, retained count, Copy Guidance Diagnostics,
│  │  Clear Guidance Capture
│  └─ [Debug Mode on]
│     ├─ Filter Capture → Start Capture / Stop Capture, Clear Captures, Saved Captures → Share
│     ├─ Separator Capture → same controls; Saved Captures → Mark Separators → line
│     │  selection, Undo, Clear Selection, Import Original iOS Screenshot, Share, Done
│     ├─ Scroll Capture → Scroll Diagnostics → Record Scroll Owners, retained count,
│     │  Clear Captures, Share Captured Scrolls, Capture Export Failed → OK
│     └─ Marketing Preview → Timer — 3×3 Hero → full-screen preview, exit and Preview Values
└─ About
   └─ About CubeFlow → app icon, tagline, Version (Build)
      ├─ Support → Send Feedback (GitHub issue), View on GitHub, Share CubeFlow (share sheet)
      └─ Information
         ├─ Acknowledgements → SpeedCubeDB, Speedsolving.com Wiki, CubeRoot → Visit Website
         ├─ Open Source Licenses → CubeFlow, TNoodle-lib native (CubeLabsNZ / WCA),
         │  min2phaseCXX → View Source and License
         ├─ Privacy → Local Data / WCA Account / Location / Bluetooth /
         │  Network Services / Analytics and Advertising
         └─ WCA Disclaimer → Visit the WCA Website
```

The WCA section also presents notices/errors (Done); loading is not a setting or a sign-out state. The Devices footer can explain hardware requirements for the current input mode. iPad and Mac root views currently display “iPad UI coming soon” and “Mac UI coming soon,” not a separate Settings hierarchy. NEW/BETA are the only Settings placements: blue NEW for Keep Screen Awake; purple BETA at Connected Devices, Smart Cube and Smart Timer, not on individual devices.

## Preference inventory

Unless noted, persisted controls use global app-domain UserDefaults via SwiftUI `@AppStorage`; changing them updates mounted consumers or is read on the next relevant action, not after relaunch. Defaults below are code defaults for missing values, with effective overrides called out. A device state, workflow selection or destructive action is not itself a persistent setting.

| Path / control | Values and implemented default | Owner / persistence / conditions |
| --- | --- | --- |
| General → Language (menu) | **System Default** (no explicit preference), plus English, Chinese (简体中文), Traditional Chinese, Japanese, Korean, Spanish, Portuguese (Brazil), French, German, Italian, Polish, Portuguese (Portugal), Indonesian, Turkish, Vietnamese, Russian, Thai, Hindi, Arabic. The menu shows native names with localized descriptions. | `appLanguage` in the persistent domain only for explicit choice; missing uses the system-supported language registered in the defaults registration domain (`en` fallback). Launch argument override is not a saved selection. Root locale/bundle/direction update without relaunch, but a language change can replace view identity. |
| General → App Icon (menu) | 14 colors in tree; Red is primary. | `selectedAppIcon` mirrors UIKit's actual alternate icon. `setAlternateIconName` and system availability are authoritative; refreshes mirror when appearing. |
| Appearance → App Numerals; Timer Tab → Style → Timer Text Style / Statistics → Timer Numerals / Statistics Numerals (menus) | App default **Western Arabic** in Settings and Timer, scopes default **App Numerals** (inherit). Choices: System Default, Western Arabic, Eastern Arabic, Bangla, Burmese, Devanagari, Gujarati, Gurmukhi, Kannada, Khmer, Malayalam, Meitei, Odia, Ol Chiki, Telugu, Urdu, Simplified Chinese, Traditional Chinese; inheritance only for scopes. | `appNumeralSystem`, `timerNumeralSystem`, `statisticsNumeralSystem`. Not all consumers use the same missing-key fallback (e.g. Data uses System Default); no change made. Locale resolution is separate from language selection. |
| Numerals → Financial / Number Format / Decimal Style | For Chinese, Off, Digits (vs Chinese Numerals), Period (vs Chinese Decimal); inherited scopes use App's effective preference. | Prefix `app`, `timer`, `statistics` + `NumeralChineseFinancial`, `NumeralChineseNumberFormat`, `NumeralChineseDecimalStyle`. Settings renders controls only for explicitly selected Chinese systems; storing inactive values is allowed. |
| Timing → WCA Inspection | Toggle Off; Inspection Alert menu Off / Male / Female / Mixed; Hide Elements When Solving toggle On. | `wcaInspectionEnabled`, `inspectionAlertVoiceMode`, `hideElementsWhenSolving`; takes effect at the next relevant inspection/solve phase. Alert and visibility rows are not hidden when the main switch is off. |
| Timing → Timer Updating | On / Seconds / Inspection Only / Off (On). | `timerUpdatingMode`; display behavior, not measurement precision. |
| Timing → Timer Updating → Timer Accuracy | 0.01 or 0.001 seconds (0.001). | `timerAccuracy`; root environment applies formatting beyond the Timer (e.g. calculator). |
| Timing → Entering Times With | Timer, Typing, GAN Smart Timer, Smart Cube, Smart Cube + GAN Smart Timer (new session Timer). | Authoritative `Session.selectedTimingMethodRawValue` in Core Data. `enteringTimesWith` is active-session mirror/one-time legacy fallback; same method menu in Timer. GAN preparation and hardware requirements are runtime side effects; switching does not create independent global/session choices. |
| Entering Times With → Manual Input | Default Keyboard / Inline Keypad (Default Keyboard); Fixed / Smart (Fixed); Fixed Format X, X.XX, X.XXX, X:XX, X:XX.XX, X:XX.XXX, X:XX:XX, X:XX:XX.XX, X:XX:XX.XXX (last); Smart Default Hundredths / Milliseconds (Hundredths). | `manualInputInterface`, `manualTimeInterpretation`, `manualTimeFormat`, `manualSmartDefault`. Last two are conditional alternatives. Explicit punctuation takes precedence; consumed by Timer and Battle manual input. |
| Entering Times With → Show result popup | Toggle On. | `ganShowResultPopup` is a historical key; copy describes all methods. Does not apply to modes whose result is handled by another flow. |
| Entering Times With → GAN Smart Timer | Start inspection from GAN Off; GAN result input Manual / Cycle (Manual). | `ganInspectionStartsOnPress`, `ganResultInputMode`; rows visible for GAN-based methods. Inspection has to be enabled for the inspection trigger to matter; applied on next qualifying hardware action. |
| Timing → Keep Screen Awake | Toggle On for both new and existing installs without a value. | `ScreenAwakePreference.key` (`keepScreenAwake`); coordinator updates UIKit while active Timer/Battle claims exist and clears it otherwise. See [lifecycle](keep-screen-awake.md). |
| Competition Tab → Competition Card Style | List / Glass / Compact (List). | `competitionCardStyle`. Appearance editor only for Glass; stored background remains when switching to List. |
| Competition Tab → Competitions Background | Default (System) / Color / Gradient / Picture; colors and gradients per light/dark, one photo. | `competitionsBackgroundAppearanceData`, `competitionsBackgroundImageData`; same editor as Timer Background, different payload. Picture picker iOS 16+, not a global theme switch. |
| WCA | Action, not toggle; no session until signed in. | Broker session in versioned Keychain; separate session-bound cached profile, no UI mode selector. Browser consent, refresh/recovery and sign-out can require network. My Competitions and My Results are account destinations, not preferences. |
| Storage & Cache / Data Transfer / About / Competition Calculator | Commands, data or informational pages; calculator five blank entries initially, Reset clears them. | Cache manager owns disposable files/memory; importer/exporter use Core Data and explicit file handoff; calculator is local screen state, no solve is saved. |
| Development | Debug Mode typically defaults off; legacy flags may initialize it once. Capture switches start stopped, not an app-wide always-on setting. | `cubeFlowDebugMode` (DEBUG), `competitionScrollOwnerDiagnostics` (reset at initialization); guidance/scroll retain in memory, filter/separator store bounded local captures. Release exposes none of this section. |

### Timer appearance and editor inputs

These are global even when the preview borrows the selected session's statistics/streak. Timer preferences are not editable solve fields and do not require a restart.

| Controls under Appearance → Timer Tab | Values, keys, scope and visibility |
| --- | --- |
| Arrangement / Component Order / Minimal Mode | `timerArrangement`: Classic / Split / Cards (Cards); `timerSplitOrder`: Statistics First / Diagram First (Statistics First; Split only); `timerMinimalMode`: Off. Minimal hides arrangement, most components and statistics style, retains text/background and next-scramble controls. `timerMinimalArrangementMigrationCompleted` is migration bookkeeping, not a visible setting. |
| Scramble Text Position | `timerScrambleVerticalPosition`: 0–1 (0.25); percentage Top to Near Timer, subject to runtime content bounds. |
| Timer Background | `timerBackgroundAppearanceData` and `timerBackgroundImageData`; Default (System), Color, Gradient, Picture. Color/Gradient have separate light/dark values via ColorPicker or GradientPicker (stops and angle); a picture is not per-appearance. Use Choose / Clear Photo; iOS 15 shows fallback instead of a photo picker. |
| Timer Text Style / Timer Size | `timerTextAppearanceData` default system; color and gradient but no Picture. `timerTextFontSize` 12–96 (64), integer steps and Reset. `timerTextFontDesign` Default; `timerTextFontWeight` Semibold for default design. Preview and Timer Numerals on the same inline page. |
| Scramble Text Style / Scramble Size / Scramble Display | `scrambleTextAppearanceData` default system; same text styles. `scrambleTextFontSize` 12–45 (20); `scrambleTextFontDesign` Default; `scrambleTextFontWeight` Medium. `scrambleDisplayMode` Shrink Font / Scroll (Shrink Font); preview. Smart Cube guidance can use a distinct live move presentation. |
| Style → Statistics / Average Size | `averageTextAppearanceData` default system; `averageTextFontDesign` Default, `averageTextFontWeight` Medium, `averageTextFontSize` 12–56 (20; slider replaced with Automatic in Cards). Preview and Statistics Numerals; hidden in Minimal. |
| Font Design / Font Style sheets | Default/Rounded/Expanded/Condensed/Compressed/Serif/Monospaced plus supported named/custom downloadable families; the available list depends on local/system font availability. Styles are design-specific, not a universal weight slider (system weights UltraLight through Black; named designs use available styles). `TimerFontDownloadManager` download/retry and font normalization; Reset per design/style. |
| Components → Statistics | Eight metrics in tree. `timerStatisticsSelection` shared Split plus Classic fallback; `timerClassicStatisticsSelection` override max 2; `timerCardsStatisticsSelection` max 4. Empty Cards key resolves to Mean/Ao5/Ao12/Ao100; shared empty falls back to `averageDisplayOption` (Ao5 + Ao12); explicit empty selection is distinguishable in the model. |
| Statistics → Arrangement / Positions | `timerCardsTwoStatisticsArrangement` Vertical / Horizontal (Vertical); `timerCardsThreeStatisticsArrangement` Top Emphasis / Bottom Emphasis (Top Emphasis); four is grid. `timerCardsStatisticsPositions` defaults to derived order; slot menus place selected metrics without duplication. Stored only for Cards, shape changes normalize slot assignments. |
| Scramble Diagram → Draw Scramble / Draw Scramble Size | `drawScramblePlacement` Bottom Left / Bottom Center / Bottom Right / Off in Classic; stored default `inline` resolves to Off in that menu. Split/Cards derive placement. `drawScrambleFloatingSize` 96–500 (275), step 1 + Reset; actual layout clamps the output size. |
| Diagram line width / Scramble Colors | `scrambleDiagramStrokeStyle` Thin / Medium / Thick (Thin); stored legacy `thick` now denotes Medium, Thick uses `heavy`. `scrambleDiagramColorSchemeData` defaults to built-in palette; Puzzle selection is local UI state (Cube, Pyraminx, Skewb, Square-1, Megaminx, Clock, FTO), color picker per face/part and Reset Colors per puzzle. Palette also reaches supported Algs diagrams, not only Timer. |
| Show Next Scramble Button | `showNextScrambleButton` On, including a row in Minimal; conditions such as solve/inspection may suppress the live control. |

Named Font Design choices are Academy Engraved LET, Georgia, Futura, Skia, Menlo, Courier New, American Typewriter, Copperplate, Herculanum, Chakra Petch, Impact, DB LCD Temp Black, Chalkboard SE, Chalkduster, Noteworthy, Snell Roundhand, Comic Sans MS and Papyrus, subject to `TimerFontDesignOption` availability. Width variants require iOS 16+. Font Style is resolved per design: the system family offers UltraLight, Thin, Light, Regular, Medium, Semibold, Bold, Heavy and Black; a named family offers only its supported styles.

### Smart Cube display, guidance, and device ownership

| Path under Connected Devices → Smart Cube | Control / values / default / storage |
| --- | --- |
| Display → Show Virtual Cube | Toggle On, `smartCubeShowVirtualCube`; gates the two following controls and live Timer cube. Lab preview has its own visibility. |
| Display → Timer Layout / Timer Position | Centered / Split (Centered), `smartCubeTimerLayout`; Left / Right (Right), `smartCubeTimerPosition`. Presentation constraints depend on the active Timer layout; these are not the main Arrangement picker. |
| Scramble Progress → Current Move / Highlight Animation | None / Highlight (Highlight), `smartCubeCurrentMovePresentation`; Instant / Animated (Instant), `smartCubeHighlightAnimation`; latter conditional on Highlight. |
| Scramble Progress → Highlight Color / Highlight Text | Automatic / Custom (Automatic for both); `smartCubeHighlightColorMode`, `smartCubeHighlightTextMode`; custom picker binds `smartCubeHighlightColorData`, `smartCubeHighlightTextColorData` (falls back to semantic defaults until a value is selected). |
| Scramble Progress → Completed Moves / Recovery Display / Transition | Collapse / Trail (Collapse), `smartCubeCompletedMovesBehavior`; Inline / Separate (Inline), `smartCubeRecoveryDisplay`; Instant default, other values Blur / Fade / Slide / Bounce all five with Collapse, only Blur / Instant with Trail; `smartCubeScrambleTransition`. Existing raw legacy values are normalized at read. |
| Settings → Animation Speed / Virtual Cube Appearance | 1–20 TPS / Unlimited (10), `smartCubeAnimationTPS`; Classic / Stickerless / Minimal (Classic), `smartCubeAppearance`. Same renderer preferences reused in other virtual-cube hosts. |
| Settings → Internal Plastic / Reflections | Black / White / Natural / Clear / Custom (Black), `smartCubeInternalPlastic`; `smartCubePlasticColorData` optional (purple fallback) under Custom; Reflections Off, `smartCubeReflections`. |
| Settings → Virtual Cube View / When Connected / Ready Sound | UF / URF (URF), `smartCubeFixedView`; Always Mark Solved / Ask Before Marking Solved / Keep Cube State (Ask), `smartCubeResetPolicy` applies on connection attempt; Ready Sound On, `smartCubeReadySound` applies to readiness. |
| Device details → Name / Icon Color / Auto-Connect | Device-scoped `SavedSmartCubeDevices` encoded records by UUID in `savedSmartCubeDevices.v1`; names and icon color absent initially (advertised name/accent fallback); auto-connect Off for new records. A change can affect the current connection policy, saved-row display, or future discovery. Active Smart Cube is runtime compatible-device selection, not a per-solve setting. Forget does not remove historical solves. |
| Smart Timer → Choose GAN Timer | Runtime discovery/connection; status/actions vary with power, connection and timing state. Remembers `ganSmartTimerPeripheralIdentifier`; no per-timer style or name editor in this page. |
| Smart Cube DEBUG switches | `SmartCubeBluetoothManager` protocol debug, coalescing and capture/logging runtime state; separate from the saved display controls and from root Guidance Capture. No debug route is required to reset or manage a production device. |

## Other entry points and ownership

| Surface | What the user can configure or change |
| --- | --- |
| Timer header / Timer controls | Entering Times With and puzzle/event for the active session; session switch; manual input; local Battle; scramble refresh, multi-blind cube count and details, active hardware device/management, streak and result controls. Event and method are Core Data per session; result penalties and scramble/replay changes are solve or current-attempt actions. Shared manual options and device/rendering preferences are not new copies. |
| Data → Sessions | Pick active session (global `selectedSessionID`); create/rename/selection/edit/delete or move solves; session event and method restore in Timer. Search/query, selection and sheet expansion are contextual. Solves/averages sort Newest/Oldest/Fastest/Slowest (Newest); solve result All/Solved/+2/DNF (All); record scope All/Current/Best (All). Those four persist as `dataSolveSortOption`, `dataAverageSortOption`, `dataSolveResultFilter`, `dataRecordFilterOption`. Chart metric/range, event display and sharing are contextual presentation, not equivalent to Timer Statistics selection. |
| Algs → browse, case and Trainer | List/gallery browser preference (`algBrowseViewModeStore`), browse organization (`algBrowseOrganizationStore`), case order (`algCaseSort`), learned progress (`algLearnedCasesStore`, canonical case IDs), practice options, session/attempt history (`algTrainerAttemptStore`), search/filter/grouping, and recent-record dismissal (`algDismissedRecentPracticeRecordID`). Separate taxonomy from Settings; shared scramble palette reaches diagrams where supported. |
| Explore → Competitions | Browse/search and map; Filter status, region, events and year, show Top Cubers, and presentation/list settings. Uses persisted competition filter preferences (`competition_filter_*`, `competition_show_top_cubers`) plus contextual state. List/Glass and Glass background remain in Settings. Explore rankings/records event/category/region and search query are context filters, not auth settings. |
| Competition detail/results/WCA | Refresh, Info/Events/Schedule, Results/Champions/Podiums/By Competitor, event/round/group, live provider, search, map directions, export/share and external sources. These are navigation, in-view selections or actions, not user-profile preferences. WCA Account and identity are shared across Settings/Explore, not separate logins; provider links are not equivalent to app authentication. |
| Battle | Timer launches Head-to-Head or Side-by-Side; per-player input, event, Handicap, device choice/status, manual Fixed Format, attempts/result controls and local round state stay with Battle. Timer owns the battle mode (Solo initially), per-player events (3×3 initially), and round state; `LocalBattleDevices` owns input and device configuration. Global manual and inspection settings are policies/fallbacks where used, not replacements for per-player choices. Keep Screen Awake is shared app policy, not a Battle preference. |
| Smart Cube / Smart Timer | Timer, Battle and Entering Times With expose status, discovery or device management where relevant; use the same saved/device owners or a player-specific association, not duplicate Bluetooth connections. Device reset/zero/Mark Solved are contextual and must not become universal search toggles. |
| Appearance adjacencies | Smart Cube virtual cube and guidance appearance are outside Timer Tab; competition report/highlight/style and share-sheet controls belong to the current export, not the global Timer editor. |

## Architecture and maintenance notes

- `IPhoneContentView` owns tabs, mounts Settings via `SettingsTabView(isActive:)`, and handles requested tabs. Settings returns a clear view while inactive. `CompatibleNavigationContainer` wraps NavigationStack on iOS 16+ and NavigationView on iOS 15; root links push and `compatibleNavigationDestination` handles WCA destinations. `TimerCustomizationPage` state swaps inline list sections within one push; it clears upon disappearance and when Minimal makes a destination invalid. A search result cannot currently deep-link to an arbitrary inline row.
- Main sources: [SettingsTabView.swift](../CubeFlow/Views/iPhone/SettingsTabView.swift) (root, cache, calculator, settings helpers), [TimerCustomization.swift](../CubeFlow/Views/iPhone/TimerCustomization.swift) (layout, preview, stats), [TimerOptions.swift](../CubeFlow/Views/iPhone/TimerOptions.swift) (font models and input options), [AppearanceConfiguration.swift](../CubeFlow/Views/Shared/AppearanceConfiguration.swift) (light/dark Codable style), [ConnectedDevicesView.swift](../CubeFlow/Views/iPhone/ConnectedDevicesView.swift), [SmartCubeLabView.swift](../CubeFlow/Views/iPhone/SmartCubeLabView.swift), [WCAMyResultsView.swift](../CubeFlow/Views/iPhone/WCAMyResultsView.swift), [AboutCubeFlowView.swift](../CubeFlow/Views/iPhone/AboutCubeFlowView.swift).
- `settingsNavigationLabel`, `listSettingsMenuRow`, `appearanceEditorCard`, native menus/sheets, `KeepScreenAwakeSettingsToggle`, FeatureBadgeTitle and connected-device status rows are reuse points. There is no Settings schema/registry. Some layout/style logic is shared with the actual Timer, but the Settings preview is not a mounted Timer; changing Settings writes live because bindings already own persisted values.
- Defaults are spread across `@AppStorage`, registration, decoding fallback, and migration, rather than a single registry. Photos/palettes and gradient/color DTOs are data, saved devices are keyed records, session event/method and solves live in Core Data, and WCA session secrets belong to Keychain. `appLanguage` and app environment localize labels and RTL; use the existing localization helpers and catalogs instead of indexing displayed English only. Native-language picker options, text, dynamic notices and DEBUG strings are different kinds of labels.
- Existing identifiers are sparse rather than a route model: `debug-mode`, `guidance-capture-navigation`, `guidance-capture-*`, `competition-scroll-*`, `separator-review-*`, `smart-cube-saved-{uuid}`, `smart-cube-discovered-{uuid}`, `smart-cube-management-*`. Inspect actual identifiers before reusing; labels/dynamic UUIDs should not be persistent destination keys.
- Relevant evidence: `ScreenAwakeTests` (default and lifecycle), `FeatureBadgeGlassTests` (production badge rows), `AppSystemLanguageTests` (selection/fallback), `SessionTimerConfigurationTests` (per-session ownership and migration), Smart Cube device/rendering, data transfer/cache, numeral/customization, and Broker restoration suites. In `CubeFlowUITests`, `SmartCubeGuidanceCaptureNavigationTests` and `CompetitionScrollRetentionAcceptanceTests` cross device/competition and Settings boundaries. No comprehensive Settings search/navigation regression exists.
- Privacy copy mentions GAN timer only and describes WCA requests as direct; implementation also supports Smart Cubes and uses a Broker for auth. Flag copy for a documentation review, not a policy change in this pass.

## Assessment and future options

**Observed IA issues:** Timer controls span Appearance → Timer Tab, Timing → subpages, Smart Cube → Display/Scramble Progress/Settings, and live Timer controls. “Statistics” appears in Style and Components with different meanings. “Timer Layout” in Smart Cube is not the same as Arrangement. Cached storage/actions are near the top before General, and the toolbar calculator is discoverable by accessibility label but not by visible text. WCA links repeat on the root and account page intentionally. Device features are available while disconnected; connection-specific controls appear dynamically. The existing editor hides settings with actual dependencies; simply flattening the layout would lose those conditions.

**Recommendations for review, not a selected redesign:** reserve names for distinctive purposes (e.g. distinguish styling from metric selection); keep fast session/input and hardware actions close to the workflow, with optional cross-links to the global setting. Test discoverability of Timer appearance, calibration/reset and result popup before reorganizing. Consider separating everyday settings from maintenance and DEBUG diagnostics without changing their storage or ownership. No replacement hierarchy selected.

**Search:** A small curated metadata index is the lowest-risk first option: stable semantic route/row IDs, localized keys/keywords/synonyms, value-free descriptions, and closures or model-derived visibility that use existing conditions. Search names, category breadcrumbs, and concepts such as auto-lock / screen awake / keep display on; tokenize with current locale and test CJK and RTL. Do not index accounts, Bluetooth addresses, captures or arbitrary device names by default. Path activation needs a Settings-owned router (push, followed by inline editor selection, then optional scroll/focus once mounted); on iOS 15 use compatible destinations and native `.searchable`, not a newer-exclusive path type. For Accessibility, announce destination, provide stable focus targets, respect Dynamic Type and Reduce Motion; use logical leading/trailing. A schema-driven settings form avoids duplicated metadata long term but risks rewriting stateful editors; introspecting SwiftUI/accessibility trees cannot represent offscreen or conditional routes reliably. Benchmark metadata filtering only if needed; the index is small and independent of network/live preferences. Decide whether hidden controls should be omitted or explain the prerequisite, and whether to index commands at all.

**Interactive editor:** reuse `TimerCustomizationPreview`, `TimerArrangementLayout`, `TimerCardsStatisticsConfiguration`, `AppearanceConfiguration`, available font/style resolution, per-scope numerals and palette previews. Give the preview safe synthetic/sample data, not a second running Timer or BLE connection. Live Timer has inspection, phase-dependent hiding, Classic/Cards/Split differences, manual input, dynamic margins and Smart Cube-specific layout; preview gaps include real touch state, scroll/inspection, current guidance and renderer behavior. Any selectable overlay region should map to actual rendered geometry and expose an equivalent accessible list action. Consider a narrowly scoped draft model if Cancel/Apply is needed: current bindings immediately persist; per-control Reset and palette reset are not a global undo/reset. Establish supported elements, whether edits commit immediately, which layout/modes are represented, how photos/downloads and transitions are handled, and whether the list is parity-complete. Do not promise arbitrary layout drag/drop, unsupported font weights or a hardware-driven live preview.
