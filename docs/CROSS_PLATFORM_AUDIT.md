# Кросплатформений аудит проєкту «Кобзар» (6 платформ)

**Дата:** 2026-12-29  
**Середовище:** Flutter `3.50.0` (stable), Dart `3.14.0`, `pubspec.yaml` версія `1.2.0+3`  
**Охоплені платформи:** Linux · Windows · Android · iOS (з акцентом на iPhone 11) · macOS · Web  
**Статус змін у `lib/`:** не редагувалося (лише аудит і план правок для Кодера).

---

## Легенда пріоритетів

- **`P0` — Крит/Блокер:** падіння у runtime, непрацюючі основні функції (мережа, файловий діалог, звук), зірвана публікація релізу або відсутність ключових платформ у CI.
- **`P1` — Важливе:** серйозні дефекти UX/брендингу/DPI/фонового режиму/асоціацій файлів/сумісності кодеків.
- **`P2` — Полірування:** локалізація метаданих, узгодженість версій, LaunchScreen, шрифти, дрібні зручності.

---

## Зведена матриця готовності

| Платформа | Збірка у CI | Іконка «Кобзаря» | Аудіо (синтез + локальні) | Файли (імпорт / експорт) | LRCLIB (мережа) | Ключові блокери |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **Linux** | ✅ | ✅ (`.deb`) / ⚠️ (portable) | ⚠️ (`.m4a` залежить від GStreamer) | ✅ (`xdg-desktop-portal`) | ✅ | `P1`: мін. розмір вікна, `gstreamer1.0-plugins-bad` і `xdg-desktop-portal` у `build_deb.sh` |
| **Windows** | ✅ | ❌ (Flutter logo) | ✅ | ✅ | ✅ | `P1`: `.m4a` у `kobzar.iss`, мін. розмір вікна, DPI 125–150% перевищує екран 1080p |
| **Android** | ✅ (fat APK) | ❌ (Flutter logo) | ⚠️ (немає foreground service) | ✅ | ✅ | `P1`: фонове відтворення / `AudioContextAndroid`, іконка, `--split-per-abi` |
| **iOS (iPhone 11)** | ⚠️ (`cancelled` у CI) | ✅ (RGB PNG) | ⚠️ (`setActive(true)` на старті) | ✅ | ✅ | `P0`: CI `build-ios` + `publish-release`; `P1`: `SafeArea` смужки, `LaunchScreen` спалах |
| **macOS** | ❌ (відсутній job) | ❌ (Flutter logo) | ✅ | ❌ (**entitlements!**) | ❌ (**entitlements!**) | `P0`: немає `network.client` і `files.user-selected.read-write` в entitlements + немає CI |
| **Web** | ❌ (відсутній job) | ❌ (Flutter logo) | ❌ (`DeviceFileSource` + `dart:io`) | ❌ (`path == null` + `dart:io`) | ❌ (`HttpClient`) | `P0`: 4 файли з `dart:io`, `Platform.is*`, `DeviceFileSource`, `HttpClient` |

---

## Матриця плагінів (`pubspec.lock` / `.flutter-plugins-dependencies`)

| Пакет | Версія | Linux | Windows | Android | iOS | macOS | Web |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `audioplayers` | `6.8.1` | `audioplayers_linux` `4.3.0` | `audioplayers_windows` `4.4.1` | `audioplayers_android` `5.3.0` | `audioplayers_darwin` `6.5.0` (SPM) | `audioplayers_darwin` `6.5.0` (SPM) | `audioplayers_web` `5.3.0` |
| `file_picker` | `13.6.3` | `file_picker_linux` `2.1.0` | `windows_file_picker` `2.2.0` | `android_file_picker` `2.4.1` | `file_picker_darwin` `2.7.1` (SPM) | `file_picker_darwin` `2.7.1` (SPM) | `file_picker_web` `4.4.0` |
| `path_provider` | `2.1.7` | `path_provider_linux` `2.2.3` | `path_provider_windows` | `path_provider_android` `2.3.2` | `path_provider_foundation` `2.6.1` (pure Dart/FFI) | `path_provider_foundation` `2.6.1` (pure Dart/FFI) | ❌ **не підтримується** |
| `shared_preferences` | `2.5.6` | `shared_preferences_linux` `2.4.1` | `shared_preferences_windows` | `shared_preferences_android` `2.5.5` | `shared_preferences_foundation` `2.6.2` (SPM) | `shared_preferences_foundation` `2.6.2` (SPM) | `shared_preferences_web` `2.4.3` |
| `http` (transitive) | `1.7.0` | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |

> **Примітка про `audioplayers_web 5.3.0`:** у `audioplayers_web.dart:118-127` метод `setSourceBytes(playerId, bytes, {mimeType})` формує `Uri.dataFromBytes(bytes, mimeType: mimeType ?? 'audio/mpeg')`. Тому при передачі WAV-байтів **обов'язково** вказувати `BytesSource(wavBytes, mimeType: 'audio/wav')`! Інакше браузер отримає MIME-тип `audio/mpeg` замість `audio/wav`.

---

## 1. Web та спільні `dart:io` / `Isolate` проблеми в `lib/`

### `P0` — Прямі імпорти `dart:io` (4 файли, падіння у браузері)

`flutter build web` може скомпілювати проєкт або попередити, але виклики `dart:io` у браузері кидають `UnsupportedError`.

| Файл і рядки | Проблема | Що потрібно зробити |
| :--- | :--- | :--- |
| `lib/audio/player_controller.dart:2,9` | Безумовні імпорти `dart:io` і `package:path_provider/path_provider.dart` | Винести файлові операції в умовний сервіс (`dart.library.io` vs stub для Web) |
| `lib/audio/player_controller.dart:260-290` | `_cleanupStaleTempWavs()` і `_deleteTempFileQuietly()` використовують `getTemporaryDirectory()`, `tempDir.list()`, `File` | На Web (`kIsWeb`) — no-op |
| `lib/audio/player_controller.dart:479-513` | `playTimbrePreview()` записує тимчасовий WAV через `getTemporaryDirectory()` + `File` і грає через `DeviceFileSource(candidatePath)` | На Web грати напряму з пам'яті: `BytesSource(wavBytes, mimeType: 'audio/wav')` |
| `lib/audio/player_controller.dart:744,770,774` | Локальний трек: `File(path).exists()` та `DeviceFileSource(path)` | На Web зберігати `Uint8List? audioBytes` (з `file.readAsBytes()`) і грати через `BytesSource(bytes, mimeType: ...)` |
| `lib/audio/player_controller.dart:816-858` | `_prepareAndPlayCurrent()` для вбудованої мелодії пише WAV на диск і викликає `DeviceFileSource(wavPath)` | На Web не писати файл, а передавати `BytesSource(result.wavBytes, mimeType: 'audio/wav')` |
| `lib/audio/player_controller.dart:893-894` | `importLocalFiles()` робить `final path = file.path; if (path == null || path.isEmpty) continue;` — **мовчки ігнорує всі файли на Web**, бо `file_picker_web` повертає `path == null` | На Web читати байти через `file.readAsBytes()` і передавати в `extractArtworkFromBytes(bytes)` та `BytesSource` |
| `lib/audio/player_controller.dart:986-987` | `pickCustomCoverForTrack()` покладається лише на `files.first.path` | На Web читати `bytes` і зберігати в `KobzarTrack` (напр., `customCoverBytes: Uint8List?`) |
| `lib/audio/player_controller.dart:1092-1093` | `importLyricsFile()` покладається лише на `files.first.path` | На Web читати `utf8.decode(await file.readAsBytes())` замість `readLyricsFile(path)` |
| `lib/audio/player_controller.dart:1176-1187` | Fallback у `exportCurrentTrackWav()` викликає `!Platform.isAndroid && !Platform.isIOS` (кидає `UnsupportedError` на Web!) + `getDownloadsDirectory()` / `getApplicationDocumentsDirectory()` + `File` | Замінити на `!kIsWeb && defaultTargetPlatform != TargetPlatform.android && defaultTargetPlatform != TargetPlatform.iOS`, а на Web пропускати `dart:io` fallback (`FilePicker.saveFile` уже створює Blob-завантаження) |
| `lib/audio/player_controller.dart:1251-1258` | `dispose()` викликає `File(path).existsSync()` / `deleteSync()` | Обгорнути `if (!kIsWeb)` або прибрати `dart:io` через умовний хелпер |
| `lib/audio/lyrics_service.dart:3,125,128-179,239-305` | Імпорт `dart:io`, публічний параметр `HttpClient Function()? httpClientFactory`, `File` у `loadSidecarLyrics()` і `readLyricsFile()`, `HttpClient` + `HttpHeaders` + `SocketException` + `HttpException` у `searchOnline()` | Додати `http: ^1.7.0` у `dependencies` у `pubspec.yaml` (зараз вже є як transitive!), перевести `searchOnline()` на `http.Client` (не виставляти заголовок `User-Agent` на Web — браузер блокує forbidden headers!), а `loadSidecarLyrics`/`readLyricsFile` винести в умовний імпорт (`dart.library.io` vs web-stub) |
| `lib/audio/artwork_extractor.dart:1,18-39` | Імпорт `dart:io` і `File` у `extractEmbeddedArtwork(String filePath)`. Функція `extractArtworkFromBytes(Uint8List)` (`рядок 46`) вже pure-Dart | Винести `extractEmbeddedArtwork` в умовний файл (`artwork_extractor_io.dart` / `artwork_extractor_stub.dart`), щоб основний модуль не тягнув `dart:io` |
| `lib/widgets/procedural_cover.dart:1,77-85` | Імпорт `dart:io` і `Image.file(File(customPath))` — падає на Web | Додати `customCoverBytes` (`Image.memory`) у `KobzarTrack`, а `Image.file` винести за умовним імпортом (`cover_file_image_io.dart` / `cover_file_image_stub.dart`) |

### `P1` — `Isolate.run` і UX на Web

- `lib/audio/player_controller.dart:3,470,719` (`Isolate.run(() => renderTimbrePreviewWav(...))` і `Isolate.run(() => synthesizeMelody(req))`) та коментар у `lib/audio/dsp_engine.dart:33`:
  - На Web `Isolate.run` не створює окремий потік, а виконується синхронно в головному потоці JS. Для довгих мелодій інтерфейс може ненадовго «підмерзнути».
  - **Правка:** для Web залишити graceful fallback (показати стан `_isSynthesizing` і зробити `await Future<void>.delayed(Duration.zero)` перед синтезом, щоб спінер встиг відмалюватися); у перспективі — Web Worker.
- `lib/audio/lyrics_service.dart:235`: перед запуском Web у прод варто перевірити CORS-заголовки `https://lrclib.net/api/search` із браузера.

### `P1` — Web-іконки та `manifest.json`

- `web/icons/Icon-192.png`, `Icon-512.png`, `Icon-maskable-192.png`, `Icon-maskable-512.png`, `web/favicon.png`: зараз це **стандартне лого Flutter** (перевірено візуально `Icon-512.png` та `Icon-maskable-512.png`). Потрібно згенерувати з `assets/icon/kobzar_icon.png`.
- `web/manifest.json:9`: `"orientation": "portrait-primary"` може обмежувати орієнтацію PWA на планшетах/десктопах — краще змінити на `"any"`.
- `web/index.html:22,34`: `viewport-fit=cover` і український `<title>` уже налаштовані коректно.

---

## 2. iOS / iPhone 11 (`ios/`) та CI `build-ios`

### `P0` — `.github/workflows/build.yml`: блокування релізу і скасування `build-ios`

- `build.yml:214-253` (`build-ios`):
  - **Немає `timeout-minutes`** (ні на `build-ios`, ні на інших jobs). На `macos-latest` довге очікування/кеш SPM або компіляція може спричинити скасування. Додати `timeout-minutes: 30` для macOS/iOS, `20` для Linux/Android/Windows, `15` для Web.
  - **Swift Package Manager vs CocoaPods:** `ios/Podfile` і `macos/Podfile` **відсутні** — усі 3 нативні Darwin-плагіни (`audioplayers_darwin`, `file_picker_darwin`, `shared_preferences_foundation`) мають `Package.swift`, а `path_provider_foundation` має `native_build: false`. Отже, `pod install` тут не потрібен (це чистий SPM у Flutter 3.50). Проте в CI варто додати `flutter config --enable-swift-package-manager` і `flutter precache --ios` + лог `xcodebuild -version` / діагностику помилок.
  - **Рекомендовано для `build-ios`:** додати прапорець `--no-codesign` (вже є на рядку `237`) та зберегти кроки пакування unsigned `.ipa` з перевіркою існування `build/ios/iphoneos/Runner.app`.
  - Додати `concurrency:` на workflow (щоб новий push не скасовував релізну збірку на тегах `refs/tags/v*`).
- `build.yml:254-257` (`publish-release`):
  - Рядок `256`: `if: startsWith(github.ref, 'refs/tags/v')` при `needs: [build-linux, build-android, build-windows, build-ios]`.
  - **Критично:** якщо *хоча б один* job (як `build-ios` зі статусом `cancelled`) падає або скасовується, GitHub Actions **пропускає `publish-release`**, блокуючи публікацію всіх інших платформ!
  - **Правка:** змінити умову на:
    ```yaml
    if: always() && !cancelled() && startsWith(github.ref, 'refs/tags/v')
    ```
    та перед `sha256sum *` перевіряти, що `release-assets/` не порожній, а в тілі релізу динамічно вказувати, які артефакти зібралися (замість захардкодженого `33/33 тестів` на рядку `296`).
- `build.yml`: **відсутні jobs `build-macos` і `build-web`** (зібрано лише 4 з 6 платформ).

### `P1` — `AVAudioSession` на старті (`ios/Runner/AppDelegate.swift`)

- `ios/Runner/AppDelegate.swift:19-27`:
  - `configureAudioSession()` викликає `try session.setCategory(.playback, mode: .default, options: [])` **і** `try session.setActive(true)` (рядок `23`) просто в `didFinishLaunchingWithOptions`.
  - **Наслідок:** ще до натискання Play додаток перехоплює аудіофокус і глушить сторонній плеєр (Spotify / Apple Music / подкаст) на iPhone 11.
  - **Правка:** прибрати `setActive(true)` на старті (лишити `setCategory(.playback, mode: .default, options: [])` або покластися на `AudioContextIOS` у `lib/audio/player_controller.dart:237-244`, який активує сесію при реальному відтворенні).

### `P1` — `SafeArea` / notch / home indicator на iPhone 11 (`lib/screens/home_screen.dart`)

- `lib/screens/home_screen.dart:330`: `SafeArea(child: ...)` огортає **весь** `body`, а `Scaffold.backgroundColor` — це `colors.bgCanvas`.
- На iPhone 11 (`414×896`, верхній виріз 44pt, нижній індикатор Home 34pt, у landscape 44pt з боків) верхній бар (`_buildMobileTopBar`, `colors.bgSurface`, рядок `674`) і нижня `NavigationBar` (`colors.bgSurface`, рядок `636`) обрізаються по `SafeArea`, утворюючи контрастні смуги `bgCanvas` над верхнім баром і під навігаційною панеллю.
- **Правка:** фарбувати фон під статус-баром і під `NavigationBar` у `colors.bgSurface` (або використати `SafeArea(top: false, bottom: false)` на контейнерах із власним `padding: EdgeInsets.only(top/bottom: MediaQuery.paddingOf(context)...)` для верхньої та нижньої панелей, а `left/right` враховувати у landscape).

### `P1` — `LaunchScreen.storyboard` і стиль статус-бару

- `ios/Runner/Base.lproj/LaunchScreen.storyboard:22`: жорстко задано білий фон (`red="1" green="1" blue="1"`), що дає яскравий білий спалах при запуску темної теми `#0B0F19`. Краще узгодити з кольором теми (Named Color у `Assets.xcassets` для Light/Dark).
- `ios/Runner/Info.plist:74`: `UIStatusBarStyleLightContent`, але при перемиканні в світлу тему «Лляний папір» іконки статус-бару можуть залишатися світлими. Додати `AnnotatedRegion<SystemUiOverlayStyle>` у `lib/main.dart` / `home_screen.dart` залежно від `isDarkTheme`.

### Що вже налаштовано добре на iOS

- `ios/Runner.xcodeproj/project.pbxproj:363,490,542`: `IPHONEOS_DEPLOYMENT_TARGET = 15.0` — підходить для iPhone 11 (iOS 15–18+) і задовольняє мінімуми всіх плагінів (`13.0` / `14.0`).
- `ios/Runner/Info.plist:34-37`: `UIBackgroundModes` містить `audio`.
- `ios/Runner/Info.plist:38-45`: `UIFileSharingEnabled`, `LSSupportsOpeningDocumentsInPlace`, `NSPhotoLibraryUsageDescription`, `NSAppleMusicUsageDescription` — присутні та локалізовані українською.
- `ios/Runner/Info.plist:46-66` + `ios/Runner/SceneDelegate.swift`: коректний UIScene manifest для Flutter 3.50.
- `ios/Runner/Assets.xcassets/AppIcon.appiconset/`: власна іконка «Кобзаря», усі PNG у RGB без альфа-каналу (відповідає вимогам App Store / iOS).

### `P2` — Дрібниці iOS

- `ios/Runner.xcodeproj/project.pbxproj:399-401,416-418,431-433`: `RunnerTests` має `MARKETING_VERSION = 1.0`, `CURRENT_PROJECT_VERSION = 1`.
- `ios/Runner/Info.plist`: за бажанням додати `CFBundleDocumentTypes` / `UTImportedTypeDeclarations` для «Відкрити в → Кобзар» із додатку «Файли».

---

## 3. macOS (`macos/`)

### `P0` — Entitlements блокують мережу та файлові діалоги

| Файл | Поточний вміст | Чого бракує | Наслідок |
| :--- | :--- | :--- | :--- |
| `macos/Runner/DebugProfile.entitlements:4-12` | `app-sandbox`, `cs.allow-jit`, `network.server` | `com.apple.security.network.client`, `com.apple.security.files.user-selected.read-write` | У sandboxed Debug не працюють LRCLIB API, імпорт аудіо/`lrc`/обкладинки та експорт WAV |
| `macos/Runner/Release.entitlements:4-8` | **лише** `app-sandbox` | `com.apple.security.network.client`, `com.apple.security.files.user-selected.read-write` | У Release повністю не працюють мережа (`lrclib.net`) і `file_picker` (відкрити/зберегти)! |

**Що додати в обидва файли entitlements:**
```xml
<key>com.apple.security.network.client</key>
<true/>
<key>com.apple.security.files.user-selected.read-write</key>
<true/>
```
*(Також у `DebugProfile.entitlements` ключ `com.apple.security.network.server` не потрібен самому плеєру — його можна лишити лише якщо він потрібен для Flutter Observatory/VM Service у Debug.)*

> **Примітка щодо sandbox + sidecar `.lrc`:** на sandboxed macOS автоматичне читання `<track>.lrc` поруч із вибраним аудіофайлом (`lyrics_service.dart:128`) буде заблоковане системою, бо `NSOpenPanel` надає доступ лише до обраного файлу (не до всієї теки). Для цього потрібен або явний імпорт `.lrc`, або security-scoped folder access.

### `P0` — Відсутня збірка macOS у CI

- У `.github/workflows/build.yml` немає job `build-macos` (`flutter build macos --release` на `macos-latest` + пакування `.zip` або `.dmg`).

### `P1` — Іконка та налаштування вікна macOS

- `macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_*.png`: зараз це **стандартне лого Flutter** (перевірено візуально `app_icon_512.png`). Потрібно згенерувати з `assets/icon/kobzar_icon.png` (з урахуванням macOS squircle-відступів).
- `macos/Runner/MainFlutterWindow.swift:4-15`:
  - Немає мінімального розміру вікна (`self.minSize = NSSize(width: 480, height: 560)` або `contentMinSize`).
  - Немає українського заголовка вікна (`self.title = "Кобзар — Український музичний плеєр"`).

### `P2` — Назва продукту, меню, підказки клавіш

- `macos/Runner/Configs/AppInfo.xcconfig:8`: `PRODUCT_NAME = kobzar` (маленька латиниця в Dock / верхньому меню). Варто змінити на `Kobzar` або налаштувати `CFBundleDisplayName = Кобзар` в `macos/Runner/Info.plist`.
- `macos/Runner/Base.lproj/MainMenu.xib`: шаблонні англійські пункти меню (`About APP_NAME`, `Preferences…`, `Quit APP_NAME`).
- `lib/screens/home_screen.dart:245-247,251,1535`: у діалозі гарячих клавіш і в полі пошуку жорстко вказано `Ctrl + O`, `Ctrl + F`, `Ctrl + 1/2/3`, `Ctrl + Shift + T` (хоча обробник на рядках `136-139` уже підтримує `metaLeft/Right`). На macOS варто показувати `⌘` через перевірку `!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS`.
- `macos/Runner.xcodeproj/project.pbxproj:474,556,606`: `MACOSX_DEPLOYMENT_TARGET = 12.0` — ок для всіх плагінів (`10.13` / `10.15`).

---

## 4. Android (`android/`)

### `P1` — Фонове відтворення та `AudioContextAndroid`

- `android/app/src/main/AndroidManifest.xml:1-51`:
  - Є `READ_MEDIA_AUDIO` (`рядок 2`), `READ_EXTERNAL_STORAGE` з `maxSdkVersion="32"` (`рядки 3-5`), `INTERNET` (`рядок 6`), `android:label="Кобзар"` (`рядок 8`).
  - **Відсутні** `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `POST_NOTIFICATIONS` і будь-який foreground media service / сповіщення (напр., `audio_service`). Без цього Android Doze / менеджер живлення може зупиняти відтворення у фоні чи при вимкненому екрані.
- `lib/audio/player_controller.dart:235-247`: передається лише `iOS: AudioContextIOS(...)` — **немає `android: AudioContextAndroid(...)`** (не задані `stayAwake: true`, `contentType: AndroidContentType.music`, `usageType: AndroidUsageType.media`, `audioFocus: AndroidAudioFocus.gain`).

### `P1` — Іконка лаунчера (Flutter logo!)

- `android/app/src/main/res/mipmap-mdpi/ic_launcher.png` … `mipmap-xxxhdpi/ic_launcher.png`: зараз це **стандартне лого Flutter** (перевірено візуально `mipmap-xxxhdpi/ic_launcher.png`, 1443 байтів, датоване `Dec 22 10:52`).
- Також відсутні **Adaptive Icon** (`mipmap-anydpi-v26/ic_launcher.xml`, foreground/background/monochrome) для Android 8–15.

### `P1` — Розмір APK у CI та release signing

- `.github/workflows/build.yml:127`: `flutter build apk --release` формує один великий універсальний APK замість `--split-per-abi` (що зменшує завантаження для `arm64-v8a` / `armeabi-v7a` / `x86_64` у ~2–3 рази).
- `android/app/build.gradle.kts:36`: `signingConfig = signingConfigs.getByName("debug")` (для ручного тестування ок, але для Google Play / стабільних оновлень потрібен release keystore через GitHub Secrets).

### `P2` — `targetSdk`, splash screen, статус-бар

- `android/app/build.gradle.kts:9,22-23`: `compileSdk`, `minSdk`, `targetSdk` успадковуються з `flutter.*` (для Flutter 3.50 варто явно перевіряти `targetSdk` при публікації в Play Store).
- `android/app/src/main/res/values/styles.xml` + `drawable-v21/launch_background.xml`: світлий фон спалаху при запуску в темній темі.

---

## 5. Linux (`linux/` + `packaging/build_deb.sh` + `packaging/kobzar.desktop`)

### `P1` — Мінімальний розмір вікна та іконка для portable `.tar.gz`

- `linux/runner/my_application.cc:25`: встановлено `gtk_window_set_default_size(window, 1280, 760);`, але **немає мінімального розміру** через `gtk_window_set_geometry_hints` (`GDK_HINT_MIN_SIZE`, напр. `480×560` або `640×520`). Вікно можна стиснути до нечитабельного стану.
- `linux/runner/my_application.cc`: не задано `gtk_window_set_icon_name(window, "kobzar")` / fallback на PNG з bundle для portable `tar.gz` збірки (у `.deb` іконка підхоплюється через `StartupWMClass` та `.desktop`).
- Позитивно: `my_application.cc:36` має український заголовок, `my_application.cc:124` викликає `g_set_prgname(APPLICATION_ID)` що збігається з `StartupWMClass=ua.kobzar.player.kobzar` у `packaging/kobzar.desktop:15`.

### `P1` — Залежності GStreamer (`m4a`) та `xdg-desktop-portal` у `.deb`

- `packaging/build_deb.sh:107-108`:
  - `Depends:` містить `gstreamer1.0-plugins-good`, але **не містить `xdg-desktop-portal`** (потрібний для `file_picker_linux 2.1.0`, інакше на мінімальних середовищах діалоги файлів падають) і **не містить `gstreamer1.0-plugins-bad`** (пакет Debian/Ubuntu з декодером `faad` для `.m4a`/AAC!). Варто додати `gstreamer1.0-plugins-bad` і `xdg-desktop-portal` у `Recommends:` (або `Depends:` для порталу/GTK).
  - `packaging/build_deb.sh:113`: в описі `Description:` вказано `MP3/WAV/OGG/FLAC` — відсутній `M4A`.
  - `packaging/build_deb.sh:20`: fallback-версія `VERSION="1.1.0"` (у `pubspec.yaml` уже `1.2.0`).

### `P2` — `.desktop` файл і аргументи запуску

- `packaging/kobzar.desktop:10`: `Exec=/usr/bin/kobzar` без `%U` / `%F` (для відкриття аудіофайлів через файловий менеджер; додатково потрібно обробити `List<String> args` у `lib/main.dart:7`).
- `packaging/kobzar.desktop:17`: `MimeType` має `audio/mp4;`, варто також додати `audio/x-m4a;audio/aac;`.
- `packaging/build_deb.sh:92`: встановлюється лише `512x512` іконка (для старіших тем робочого столу бажано додати `256x256` і `128x128`).

---

## 6. Windows (`windows/` + `packaging/kobzar.iss`)

### `P1` — DPI 125–150% на ноутбуках 1080p / 768p (`win32_window.cpp`)

- `windows/runner/main.cpp:29`: початковий розмір вікна `Win32Window::Size size(1280, 760)`.
- `windows/runner/win32_window.cpp:133-141`: `CreateWindow` множить ширину й висоту на `scale_factor = dpi / 96.0`:
  - На екрані **1920×1080** при **150% DPI**: вікно створюється розміром **`1920 × 1140 px`** (**на 60 px вище за весь екран!**).
  - На екрані **1366×768** при **125% DPI**: **`1600 × 950 px`** (виходить за межі екрана по обох осях!).
- **Правка:** обмежити початкові `width` / `height` робочою областю монітора (`GetMonitorInfo(monitor, &mi)` → `mi.rcWork`), залишаючи запас під рамку й панель завдань.
- *(Позитивно: `windows/runner/runner.exe.manifest:5` уже містить `PerMonitorV2`.)*

### `P1` — Відсутній мінімальний розмір вікна

- `windows/runner/win32_window.cpp:176-222`: у `MessageHandler` немає обробки `WM_GETMINMAXINFO` — користувач може стиснути вікно до довільно малого розміру. Потрібно задати `ptMinTrackSize` (із масштабуванням під поточний DPI, напр. `480×560` logical px).

### `P1` — Відсутнє `.m4a` у `packaging/kobzar.iss`

- `packaging/kobzar.iss:56,62`: текст асоціації згадує лише `(.mp3, .wav, .ogg, .flac)` — **немає `.m4a`**.
- `packaging/kobzar.iss:86-90` (`OpenWithProgids`) та `93-96` (`SupportedTypes`): **відсутні ключі реєстру для `.m4a`!**

### `P1` — Іконка Windows (Flutter logo!)

- `windows/runner/resources/app_icon.ico`: зараз це **стандартне лого Flutter** (перевірено витягнутий 256×256 PNG із `.ico`). Цей самий файл використовується як `SetupIconFile` у `packaging/kobzar.iss:34`! Потрібно перегенерувати багаторозмірний `.ico` (16/24/32/48/64/128/256) з `assets/icon/kobzar_icon.png`.

### `P2` — Локалізація метаданих, коментар версії, CLI-аргументи

- `windows/runner/Runner.rc:93,98`: `"FileDescription", "kobzar"` і `"ProductName", "kobzar"` — краще `"Кобзар"` / `"Kobzar"` (UTF-8 pragma `#pragma code_page(65001)` уже стоїть на рядку `3`).
- `packaging/kobzar.iss:5`: застарілий коментар `; Результат: dist\Kobzar-Setup-1.1.0.exe` (має бути `1.2.0`).
- `windows/runner/main.cpp:22-25` передає `command_line_arguments` у Dart, але `lib/main.dart:7` (`void main()`) не читає `List<String> args` — подвійний клік по асоційованому аудіофайлу відкриває плеєр без додавання треку.
- Позитивно: `windows/runner/main.cpp:30` вже має український заголовок `L"Кобзар — Український музичний плеєр"`.

---

## 7. Дрейф версій по репозиторію

| Файл | Значення |
| :--- | :--- |
| `pubspec.yaml:19` | `1.2.0+3` ✅ |
| `.github/workflows/build.yml:15` | `APP_VERSION: '1.2.0'` ✅ |
| `packaging/kobzar.iss:8` | `MyAppVersion "1.2.0"` ✅ |
| `packaging/kobzar.iss:5` | коментар `1.1.0` ⚠️ |
| `packaging/build_deb.sh:20` | fallback `VERSION="1.1.0"` ⚠️ |
| `lib/audio/lyrics_service.dart:10,227` | `KobzarPlayer/1.1.0` ⚠️ |

---

## Рекомендований порядок правок для Кодера

### Хвиля 1 — `P0` (блокери релізу, macOS та Web)
1. **`.github/workflows/build.yml`**:
   - У `publish-release` змінити `if:` на `always() && !cancelled() && startsWith(github.ref, 'refs/tags/v')` + захист від порожньої `release-assets/`.
   - Додати `timeout-minutes` на всі jobs (`30` для macOS/iOS, `20` для Linux/Android/Windows, `15` для Web) і `concurrency`.
   - Діагностика `build-ios` (SPM: `flutter config --enable-swift-package-manager`, `flutter precache --ios`).
   - Додати jobs **`build-macos`** та **`build-web`**.
2. **`macos/Runner/DebugProfile.entitlements` і `Release.entitlements`**:
   - Додати `com.apple.security.network.client` і `com.apple.security.files.user-selected.read-write`.
3. **Web-сумісність `lib/` (без `dart:io` у браузері)**:
   - Умовні імпорти для файлових операцій (`player_controller.dart`, `lyrics_service.dart`, `artwork_extractor.dart`, `procedural_cover.dart`).
   - Заміна `DeviceFileSource(tempFile.path)` на `BytesSource(wavBytes, mimeType: 'audio/wav')` на Web (і для прев'ю, і для вбудованих мелодій, і для імпортованих файлів).
   - У `importLocalFiles` / `pickCustomCoverForTrack` / `importLyricsFile` підтримати Web (`file.readAsBytes()`, коли `file.path == null`).
   - Додати `http: ^1.7.0` у `pubspec.yaml` і перевести `LyricsService.searchOnline()` на `package:http`.
   - Замінити `Platform.isAndroid / isIOS` у `player_controller.dart:1176` на `kIsWeb` guard + `defaultTargetPlatform`.

### Хвиля 2 — `P1` (якість на всіх 6 платформах)
4. **Єдина іконка «Кобзаря»** з `assets/icon/kobzar_icon.png` для **Android** (+ adaptive icon), **Windows** (`.ico`), **macOS** (`.appiconset`) і **Web** (`icons/*.png`, `favicon.png`).
5. **iOS / iPhone 11**: прибрати `setActive(true)` з `AppDelegate.swift:23`; зробити фон під notch і home indicator у кольорі `colors.bgSurface` (а не `bgCanvas`).
6. **Android**: додати `AudioContextAndroid` у `player_controller.dart:237`; спланувати foreground service + `WAKE_LOCK` / `FOREGROUND_SERVICE_MEDIA_PLAYBACK` / `POST_NOTIFICATIONS`; перевести CI на `--split-per-abi`.
7. **Windows**: обмежити стартовий розмір вікна по `rcWork` (`DPI 125–150%`); додати `WM_GETMINMAXINFO`; додати `.m4a` у `packaging/kobzar.iss`.
8. **Linux**: додати `gtk_window_set_geometry_hints` (`GDK_HINT_MIN_SIZE`) і `gtk_window_set_icon_name`; додати `gstreamer1.0-plugins-bad` і `xdg-desktop-portal` у `packaging/build_deb.sh` + `M4A` в опис.
9. **macOS**: задати `minSize` і український `title` у `MainFlutterWindow.swift`.

### Хвиля 3 — `P2` (полірування)
10. Синхронізувати версії (`1.2.0`) у `lyrics_service.dart`, `build_deb.sh`, `kobzar.iss`.
11. Темний `LaunchScreen.storyboard` / `launch_background.xml`, динамічний `SystemUiOverlayStyle`, `⌘` мітки на macOS, локалізація `Runner.rc` / `AppInfo.xcconfig` / `MainMenu.xib`, `orientation: "any"` у `web/manifest.json`, обробка CLI-аргументів у `lib/main.dart`.
