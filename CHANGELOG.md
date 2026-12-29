# Журнал змін (Changelog)

## [1.3.0] — 2026-12-29

### Додано та покращено (кросплатформеність: Windows, Linux, Android, iPhone, iPad, macOS, Web)
- **Повна Web / PWA runtime-сумісність:** умовні імпорти (`lib/audio/platform_io.dart`, `lib/widgets/cover_file_image.dart`), заміна `dart:io` `HttpClient` на **`package:http`** (`KobzarPlayer/1.3.0`), `BytesSource(..., mimeType: 'audio/wav')` для синтезу й імпорту на Web, чистий `flutter build web --release` + **Wasm dry-run PASS**.
- **iPad як першокласна платформа:** `UIDeviceFamily = [1, 2]`, `UIRequiresFullScreen = false` (**Split View / Slide Over / Stage Manager**), поріг карток тембрів `500 px` для `507×1024`, 3 нові тести (**Portrait `768×1024`**, **Landscape `1024×768`**, **Split View `507×1024`**).
- **iPhone / iPhone 11:** темний екран запуску (`#0B0F19`) замість білого спалаху, прибрано передчасний `AVAudioSession.setActive(true)` при старті.
- **macOS:** додано нативний каркас `macos/`, sandbox entitlements (`network.client`, `files.user-selected.read-write`), український заголовок і `minSize 960×640`, відображення клавіш **`⌘`** замість `Ctrl+`.
- **Android:** додано `AudioContextAndroid` (`stayAwake: true`, `music`, `media`, `gain`) + збірка легкого **`arm64` split-per-abi APK** поруч з універсальним APK.
- **Windows:** виправлено High-DPI обмеження вікна по `MONITORINFO.rcWork` у `win32_window.cpp`, додано `.m4a` у `packaging/kobzar.iss`.
- **Linux:** `gtk_window_set_geometry_hints` (`minSize 960×640`), `gstreamer1.0-plugins-bad` і `xdg-desktop-portal` у `Recommends` `.deb`.
- **Брендові іконки всюди:** замінено дефолтні іконки Flutter на іконку «Кобзаря» на Android, Windows (`.ico`), macOS і Web.
- **Ліцензія MIT та матеріали просування:** додано `LICENSE`, прес-кіт, дописи для спільнот, SEO-план і гайд/чернетку Вікіпедії у `docs/outreach/`.
- **CI/CD (`.github/workflows/build.yml`):** переведено iOS/macOS на `macos-15`, додано `timeout-minutes`, `concurrency`, `build-macos`, `build-web`, і стійкий `publish-release` (збій одного раннера не блокує публікацію решти).

## [1.2.0] — 2026-12-23

### Додано — iPhone / iOS (оптимізовано для iPhone 11)
- Створено нативний проєкт `ios/` (`IPHONEOS_DEPLOYMENT_TARGET = 15.0`, `CFBundleDisplayName = Кобзар`, українська локалізація).
- Налаштовано фонове відтворення й роботу з увімкненим перемикачем беззвучного режиму: `UIBackgroundModes: [audio]` в `Info.plist`, `AVAudioSession.setCategory(.playback)` в `AppDelegate.swift` та `AudioContextIOS(category: AVAudioSessionCategory.playback)` у `PlayerController`.
- Додано підтримку **Файли → На моєму iPhone → Кобзар** (`UIFileSharingEnabled`, `LSSupportsOpeningDocumentsInPlace`) та українські описи дозволів (`NSPhotoLibraryUsageDescription`, `NSAppleMusicUsageDescription`).
- Згенеровано всі 15 непрозорих RGB PNG іконок у `ios/Runner/Assets.xcassets/AppIcon.appiconset/` (без alpha-каналу, згідно з вимогами Apple).
- Оновлено `web/index.html` і `web/manifest.json` (`viewport-fit=cover`, `apple-mobile-web-app-title="Кобзар"`, темний фон `#0B0F19`) для Safari PWA на iPhone 11.
- Додано автоматичну macOS-збірку **`build-ios`** у `.github/workflows/build.yml` (`flutter build ios --release --no-codesign` → `kobzar-1.2.0-ios-unsigned.ipa`) з автопублікацією у GitHub Release.
- Додано 3 адаптивні віджет-тести спеціально під **iPhone 11** (`414×896 @2x` з вирізом `48pt` і `34pt`, `Dynamic Type 1.5×`, landscape `896×414` із бічним вирізом `48pt`).

## [1.1.0] — 2026-12-22

### Додано
- **6 унікальних відібраних обкладинок** (`shchedryk.jpg`, `kalyna.jpg`, `nich.jpg`, `kozak.jpg`, `pidmanula.jpg`, `rozpriahaite.jpg`) із тонким `0.8–0.9dp` контуром для обох тем.
- **Pure-Dart екстрактор вбудованих обкладинок** (`lib/audio/artwork_extractor.dart`): підтримка **ID3v2.3 / ID3v2.4 `APIC`** (MP3) та **FLAC `METADATA_BLOCK_PICTURE`** (тип 6).
- **Процедурний генератор обкладинок** (`lib/widgets/procedural_cover.dart`): 4 українські стилі (*Вишиванка*, *Карпати*, *Степ*, *Нічна хвиля*) з Serif-монограмою та меню **«Змінити обкладинку»** (*Вибрати зображення…*, *Згенерувати іншу*, *Скинути*).
- **Синхронізовані тексти пісень** (`lib/audio/lrc_parser.dart`, `lib/audio/lyrics_service.dart`): парсер/форматер `.lrc`, точні прив’язані до тактів `LyricLine` для всіх 6 вбудованих мелодій, підтягування sidecar `<track>.lrc`, імпорт `.lrc`/`.txt`, кеш у `shared_preferences`, онлайн-пошук **LRCLIB** (`dart:io` `HttpClient`) та плавний автоскрол із кліком для перемотування.
- **Калібрування EQ та телеметрія** (`lib/widgets/eq_curve_painter.dart`, `lib/audio/dsp_engine.dart`): точна аналітична АЧХ (`magnitudeDbAt`, `eqMagnitudeResponseDb`, `20 Гц – 20 кГц`, `−15…+15 дБ`), перемикач **«Обхід EQ (A/B)»**, картка телеметрії (`Пік dBFS`, `RMS dBFS`, `Крест-фактор`, `Запас до кліпінгу`, статус *«Чистий сигнал»* / *«М’яке обмеження»*).
- **Картки тембрів (`Бандура`, `Сопілка`, `Фортепіано`)** із `CustomPainter`-хвилею, шкалами *Атака / Яскравість / Сустейн*, індикатором **«Тембр змінено: X → Y»** та миттєвим **0.85 с аудіо-прев’ю** (`renderTimbrePreviewWav`).
- Дозвіл `android.permission.INTERNET` в `AndroidManifest.xml` для онлайн-пошуку текстів через LRCLIB.

## [1.0.0] — 2026-12-22

### Додано
- Повноцінний кросплатформний Flutter-додаток **«Кобзар»** для **Linux**, **Android** і **Windows** (+ підтримка Web).
- Власний pure-Dart поліфонічний **DSP-рушій** (`44.1 kHz · 16-bit · Stereo WAV`) із рендером у фоновому `Isolate` та кешуванням.
- **6 українських мелодій** із повними текстами, акордовим супроводом, басом і обкладинками:
  *Щедрик*, *Ой у лузі червона калина*, *Ніч яка місячна*, *Їхав козак за Дунай*, *Ти ж мене підманула*, *Розпрягайте, хлопці, коней*.
- **3 тембри інструментів:** *Бандура*, *Сопілка*, *Фортепіано*.
- **3-смуговий biquad еквалайзер** (`120 Гц`, `1 кГц`, `6 кГц`, `-12…+12 дБ`), 5 пресетів і **реверберація** (`0–100%`).
- **Імпорт власних аудіофайлів** (`MP3`, `WAV`, `OGG`, `FLAC`) через `file_picker`.
- **Експорт `.WAV`** поточної синтезованої композиції з активним тембром, EQ і реверберацією.
- Адаптивний дизайн за стандартом **WCAG AA**: теми **«Карпатська ніч»** (темна) і **«Лляний папір»** (світла), двоколонковий режим Desktop та нижня навігація з міні-плеєром для Android.
- Живий візуалізатор **`CustomPainter`** (`Спектр` / `Хвиля` / `Обидва`) із відображенням `RMS` і піку.
- Пакування й реліз: `packaging/kobzar.desktop`, `packaging/build_deb.sh`, `packaging/kobzar.iss` (Inno Setup для Windows), `.github/workflows/build.yml` (CI для Linux, Android і Windows).
- Документація українською мовою: `README.md`, `USER_GUIDE_UK.md`, `docs/PROJECT_PLAN.md`, `docs/DESIGN_SPEC.md`, `docs/DESIGN_CRITIQUE.md`.
- Модульні тести DSP та адаптивні віджет-тести (`test/`).
