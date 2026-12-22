# Фінальний звіт незалежної верифікації (Final QA) — «Кобзар v1.0.0»

**Дата перевірки:** 2026-12-22  
**Роль:** Загальний верифікатор (Final QA Lead)  
**Проєкт:** `/home/antigravity/kobzar_app` (`kobzar`, `version: 1.0.0+1`)  
**Інструменти перевірки:** Flutter `3.50.0` (stable) / Dart `3.14.0`, `sha256sum`, `dpkg-deb`, `tar`, `ldd`, `file`, `unzip`, `cmp`, Android SDK `build-tools/36.0.0` (`apksigner`, `aapt2`), статичний огляд коду та документів.

---

## 1. Фінальний вердикт

> **ВЕРДИКТ: `GO WITH NOTES`**
>
> - **Блокери (`BLOCKER`):** **0**
> - **Відкриті суттєві дефекти (`MAJOR`):** **0** (усі **6/6** `MAJOR`-дефектів із `docs/CODE_VERIFICATION.md` фактично виправлені в `lib/` і `test/` **до** фінальної збірки дистрибутивів)
> - **Автотести та аналіз:** `flutter analyze` → **`No issues found!`**; `flutter test` → **`16/16 passed`**
> - **Артефакти Linux та Android:** перевірені командами, цілісність і контрольні суми `SHA-256` підтверджені (`3/3 OK`)
>
> **Причини статусу `GO WITH NOTES` (замість безумовного `GO`):**
> 1. **Android `.apk`** підписано тестовим ключем `CN=Android Debug` (придатний для ручного встановлення / sideload, але **не** для публікації в Google Play) та зібрано як універсальний пакет `50M` (без `--split-per-abi`).
> 2. **Windows `.exe` / `Kobzar-Setup-1.0.0.exe`** не скомпільовано в поточній Linux VM — підготовлено вихідні файли `windows/`, Inno Setup-скрипт `packaging/kobzar.iss` та CI `.github/workflows/build.yml` (`windows-latest`).
> 3. Залишаються неблокуючі `MINOR`-нотатки щодо коду, документації та UX (див. розділ 7).
> 4. Інтерактивне GUI/аудіо-тестування (прослуховування через ALSA/GStreamer і на реальному Android-смартфоні) у межах headless VM не виконувалося.

---

## 2. Матриця готовності платформ

| Платформа | Артефакт | Розмір | Статус | Фактична перевірка |
|---|---|---:|---|---|
| **Linux (`.deb`)** | `dist/kobzar_1.0.0_amd64.deb` | `8.1M` (`8 394 752 B`) | **ГОТОВО** | `dpkg-deb --info`, `dpkg-deb --contents` (50 записів), `sha256sum -c OK`, `postinst`/`postrm`, `.desktop`, іконки, `libasound2 \| libasound2t64` |
| **Linux (portable)** | `dist/kobzar-1.0.0-linux-x64.tar.gz` | `9.9M` | **ГОТОВО** | `tar -tzf` (35 записів під `bundle/`), `sha256sum -c OK`, 0 відсутніх `.so` у `ldd` |
| **Android (`.apk`)** | `dist/kobzar-1.0.0-android.apk` | `50M` | **ГОТОВО З ПРИМІТКОЮ** | `sha256sum -c OK`, ідентичний `build/app/outputs/flutter-apk/app-release.apk` (`cmp`), `apksigner` v2 OK (`CN=Android Debug`), 3 ABI, `classes.dex`, `AndroidManifest.xml`, 3 обкладинки |
| **Windows (x64)** | `windows/`, `packaging/kobzar.iss`, `.github/workflows/build.yml` | — | **ГОТОВО ДО ЗБІРКИ В CI / НА WINDOWS** | Перевірено `main.cpp`, `app_icon.ico` (`33K`), Inno Setup (`Ukrainian.isl`, `PrivilegesRequired=lowest`), workflow `windows-latest`; бінарник `.exe` у Linux VM не збирався |

---

## 3. Перевірка артефактів у `dist/`

### 3.1. Контрольні суми (`sha256sum -c SHA256SUMS.txt`)

```text
kobzar_1.0.0_amd64.deb: OK
kobzar-1.0.0-linux-x64.tar.gz: OK
kobzar-1.0.0-android.apk: OK
```

| Файл | SHA-256 | Час збірки (UTC) |
|---|---|---|
| `kobzar_1.0.0_amd64.deb` | `38164e0d609201df51066d6452f9640d75a3b179ed1f811d0d7001c2936127e9` | `2026-12-22 11:49:18` |
| `kobzar-1.0.0-android.apk` | `de324c01a5ea70bb8c6736e6efaaf4aa9ba8eb1e5e6418f86a1c71a7b26ae85b` | `2026-12-22 11:51:10` |
| `kobzar-1.0.0-linux-x64.tar.gz` | `941fbc3489f7f4e3615f45dfaabe535b2431553af3f737f30b6d6d39022f8a21` | `2026-12-22 11:51:13` |

> **Перевірка свіжості збірки (`stat`):** усі виправлені файли сирцевого коду (`lib/models/track.dart` — `11:45:26`, `lib/main.dart` — `11:45:43`, `lib/audio/dsp_engine.dart` — `11:46:03`, `lib/audio/player_controller.dart` — `11:46:37`) мають мітки часу **раніше**, ніж зібрані артефакти у `dist/` (`11:49`–`11:51`). Отже, усі 6 `MAJOR`-виправлень включено у релізні бінарники.

### 3.2. Debian-пакет `kobzar_1.0.0_amd64.deb`

- Формат: `new Debian package, version 2.0`, розмір `8 394 752` байт (`8.1M`).
- Метадані `control`: `Package: kobzar`, `Version: 1.0.0`, `Section: sound`, `Priority: optional`, `Architecture: amd64`, `Installed-Size: 24980` KiB.
- Залежності `Depends`: `libgtk-3-0`, `libgstreamer1.0-0`, `libgstreamer-plugins-base1.0-0`, `gstreamer1.0-plugins-good`, `gstreamer1.0-alsa`, `libasound2 | libasound2t64`, `libstdc++6`, `libgcc-s1`.
- Рекомендовані `Recommends`: `gstreamer1.0-plugins-ugly`, `gstreamer1.0-libav`.
- Структура пакету (50 записів):
  - `./opt/kobzar/kobzar` (`ELF 64-bit LSB pie executable, x86-64`, `23 496 B`, права `0755`)
  - `./opt/kobzar/lib/`: `libapp.so` (`6 439 896 B`, `stripped`), `libflutter_linux_gtk.so`, `libaudioplayers_linux_plugin.so`, `libdartjni.so`, `native_assets.json`
  - `./opt/kobzar/data/`: `icudtl.dat`, `flutter_assets/assets/covers/{kalyna,night,steppe}.jpg`, `assets/icon/kobzar_icon.png`, `version.json` (`{"app_name":"kobzar","version":"1.0.0","build_number":"1","package_name":"kobzar"}`)
  - `./usr/bin/kobzar`: `#!/bin/sh` → `exec /opt/kobzar/kobzar "$@"`
  - `./usr/share/applications/kobzar.desktop`: українські `Name[uk]`, `GenericName[uk]`, `Comment[uk]`, `Keywords[uk]`, `StartupWMClass=ua.kobzar.player.kobzar`, `MimeType=audio/mpeg;audio/wav;audio/ogg;audio/flac;audio/mp4;` (зауваження `MINOR-09` щодо `audio/mp4` вже закрито!)
  - `./usr/share/icons/hicolor/512x512/apps/kobzar.png` та `./usr/share/pixmaps/kobzar.png` (`4 888 B`)
- Скрипти `postinst` / `postrm`: коректно оновлюють `update-desktop-database` і `gtk-update-icon-cache` через `|| true`.
- Перевірка динамічних бібліотек (`ldd` на бандлі): **відсутніх бібліотек немає**.

### 3.3. Портативний архів `kobzar-1.0.0-linux-x64.tar.gz`

- `35` записів усередині каталогу `bundle/`: виконуваний файл `bundle/kobzar`, `bundle/lib/*.so`, `bundle/data/icudtl.dat` і всі ресурси `flutter_assets/` (обкладинки, іконка, шейдери, `version.json`).

### 3.4. Android `kobzar-1.0.0-android.apk`

- Повна побайтова відповідність із `build/app/outputs/flutter-apk/app-release.apk` (`cmp` без різниць).
- Загалом `380` файлів (`52 009 225` байт розпаковано).
- Наявність ключових файлів (`unzip -l`):
  - `AndroidManifest.xml` (`7 960 B`)
  - `classes.dex` (`931 216 B`)
  - `lib/arm64-v8a/libapp.so` (`5 637 080 B`) + `libflutter.so` (`11 346 352 B`)
  - `lib/armeabi-v7a/libapp.so` (`6 210 120 B`) + `libflutter.so` (`8 458 404 B`)
  - `lib/x86_64/libapp.so` (`5 833 688 B`) + `libflutter.so` (`12 467 088 B`)
  - `assets/flutter_assets/assets/covers/`: **3 файли** (`kalyna.jpg`, `night.jpg`, `steppe.jpg`)
  - `assets/flutter_assets/assets/icon/kobzar_icon.png` (`4 888 B`)
- Перевірка `aapt2 dump badging` / `permissions`:
  - `package='ua.kobzar.player.kobzar'`, `versionCode='1'`, `versionName='1.0.0'`
  - `minSdkVersion='24'`, `targetSdkVersion='36'`, `compileSdkVersion='36'`
  - `application-label:'Кобзар'`
  - Права (мінімальні): `READ_MEDIA_AUDIO`, `READ_EXTERNAL_STORAGE` (`maxSdkVersion='32'`), `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`. Немає `INTERNET` чи `MANAGE_EXTERNAL_STORAGE`.
- Перевірка підпису (`apksigner verify --verbose --print-certs`):
  - `Verifies` — APK Signature Scheme **v2: true** (v1/v3/v4: false)
  - Підписант: **`C=US, O=Android, CN=Android Debug`** (SHA-256: `32fd693e409c1c1b52344047d23160fbad81f69d1b9d0eb2d94ad2eff8232c28`).
  - Відповідає [android/app/build.gradle.kts](file:///home/antigravity/kobzar_app/android/app/build.gradle.kts#L32-L38) — явно задокументовано як debug-підпис для sideload.

### 3.5. Windows-артефакти та CI/CD

- [windows/runner/main.cpp](file:///home/antigravity/kobzar_app/windows/runner/main.cpp#L28-L32): вікно `1280×760` з українським заголовком `L"Кобзар — Український музичний плеєр"`.
- `windows/runner/resources/app_icon.ico`: наявний (`33K`).
- [packaging/kobzar.iss](file:///home/antigravity/kobzar_app/packaging/kobzar.iss): Inno Setup 6 (`OutputBaseFilename=Kobzar-Setup-1.0.0`), мови `Ukrainian.isl` + `Default.isl`, `PrivilegesRequired=lowest`, `MinVersion=10.0`, `ArchitecturesAllowed=x64compatible`, асоціації `.mp3`, `.wav`, `.ogg`, `.flac`.
- [.github/workflows/build.yml](file:///home/antigravity/kobzar_app/.github/workflows/build.yml): 4 jobs (`test`, `build-linux`, `build-android`, `build-windows` на `windows-latest` з опціональним Inno Setup). Версія `'1.0.0'` узгоджена з `pubspec.yaml` (`1.0.0+1`), `build_deb.sh` та `kobzar.iss`.

---

## 4. Перевірка виправлень 6 `MAJOR`-пунктів із `CODE_VERIFICATION.md`

| ID | Проблема | Статус | Фактичний доказ у коді |
|---|---|---|---|
| **MAJOR-01** | Витік тимчасових `.wav` файлів на диску | **ВИПРАВЛЕНО** | У [player_controller.dart](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L212-L240) додано `_cleanupStaleTempWavs()` і `_deleteTempFileQuietly()`, у рядках `686–736` трекаються `_ownedTempWavPaths` / `_activeTempWavPath` з видаленням старих і скасованих файлів, а в `dispose()` (`921–934`) виконується синхронне прибирання `f.deleteSync()`. |
| **MAJOR-02** | Race conditions у `PlayerController` | **ВИПРАВЛЕНО** | У [player_controller.dart](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L602-L741) введено `isStale() => _disposed || gen != _synthGeneration`, перевірки стоять після **кожного** `await` у локальній та вбудованій гілках і в `catch`; `_tracks` оновлюється за `indexWhere((t) => t.id == track.id)` (рядки `668–671`); `removeLocalTrack()` скидає `_position = Duration.zero`, `_duration = currentTrack.duration`, `_isPlaying = false` (рядки `817–820`). |
| **MAJOR-03** | Crash fallback-експорту WAV на Android (`getDownloadsDirectory()`) | **ВИПРАВЛЕНО** | У [player_controller.dart](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L855-L868) `getDownloadsDirectory()` викликається лише при `!Platform.isAndroid && !Platform.isIOS` і всередині окремого `try/catch`, після чого виконується `dir ??= await getApplicationDocumentsDirectory(); await dir.create(recursive: true);`. |
| **MAJOR-04** | Перебудова `MaterialApp` і перестворення `ThemeData` на кожен тік | **ВИПРАВЛЕНО** | У [main.dart](file:///home/antigravity/kobzar_app/lib/main.dart#L24-L62) теми закешовані (`static final _lightTheme` і `_darkTheme`), а `MaterialApp` підписано через `ValueListenableBuilder<ThemeMode>` лише на `_controller.themeModeNotifier`. |
| **MAJOR-05** | Відсутня санітизація `NaN`/`Infinity` у DSP та `EqSettings` | **ВИПРАВЛЕНО** | У [track.dart](file:///home/antigravity/kobzar_app/lib/models/track.dart#L136-L169) додано `_finiteClamp` для `EqSettings.copyWith`. У [dsp_engine.dart](file:///home/antigravity/kobzar_app/lib/audio/dsp_engine.dart#L104-L219) додано `_validateParams`, перевірки `a0.abs() < 1e-12`, `isFinite`, перевірки `left.length != right.length`, захист у `_softLimit` (`407–420`) і `encodePcm16StereoWav` (`468–469`). |
| **MAJOR-06** | Прогалини тестового покриття (`PlayerController` та екстремуми DSP) | **ВИПРАВЛЕНО** | Додано `test/player_controller_test.dart` (5 тестів) і розширено `test/dsp_engine_test.dart` (7 тестів: екстремуми `+12/+12/+12 дБ` + `reverb: 1.0`, `NaN`/`Infinity`, детермінованість, послаблення всіх смуг, реверберація Шрьодера). |

---

## 5. Результати статичного аналізу та автотестів

- **`flutter analyze`:** **`No issues found!`** (19.3 s)
- **`flutter test --reporter=compact`:** **`16/16 passed`** (`All tests passed!`, 37 s):
  - `test/dsp_engine_test.dart` (**7 тестів**): валідний PCM WAV для 6 мелодій, відмінності 3 тембрів, підсилення/послаблення всіх 3 смуг EQ, екстремуми для всіх мелодій × тембрів, захист від `NaN`/`Infinity` і некоректних аргументів, детермінованість, хвіст реверберації Шрьодера.
  - `test/player_controller_test.dart` (**5 тестів**): ініціалізація й перемикання теми; черга (`selectTrack`, `next`, `previous`, `shuffle`, `repeat`); гучність, `mute`, улюблені, пошук, фільтри; тембр, EQ, пресети, скидання, захист від `NaN`; безпечний експорт не-вбудованого треку і повторний `dispose`.
  - `test/widget_test.dart` (**4 тести**): Desktop `1280×800`, Desktop `960×680` без overflow, Mobile `360×740` @ `TextScaler 2.0×`, Landscape Mobile `740×360`.

---

## 6. Перевірка дизайну, документації та відгуків користувачів

### 6.1. Дизайн-дотримання
- Перевірка анти-патернів (`grep` по `lib/` і `pubspec.yaml`): **`withOpacity` — 0 збігів**, **`google_fonts` — 0 збігів**.
- Вбудовані ресурси: 3 обкладинки (`kalyna.jpg`, `night.jpg`, `steppe.jpg`) та іконка (`kobzar_icon.png`) присутні в обох збірках (Linux і Android).

### 6.2. Узгодженість `USER_GUIDE_UK.md` з `lib/screens/home_screen.dart`
- **Ключова розбіжність усунена:** у [USER_GUIDE_UK.md](file:///home/antigravity/kobzar_app/USER_GUIDE_UK.md#L93) тепер зазначено `Shift+←` / `Shift+→` → **«Перемотати на −15 с / +15 с»**, а хибні `↑/↓` (гучність) вилучено — це **точно відповідає** `_handleKeyEvent` ([home_screen.dart](file:///home/antigravity/kobzar_app/lib/screens/home_screen.dart#L159-L166)) та `_showShortcutsDialog` (`190–203`).
- Решта основних гарячих клавіш (`Space`, `←/→`, `M`, `S`, `R`, `L`, `Ctrl+O`, `Ctrl+F`, `Ctrl+1/2/3`, `Ctrl+Shift+T`, `?`) узгоджена з кодом.

### 6.3. Проєктні документи й відгуки 3 користувачів
- Наявні всі документи: `docs/PROJECT_PLAN.md`, `docs/DESIGN_SPEC.md`, `docs/DESIGN_CRITIQUE.md`, `docs/CODE_VERIFICATION.md`, `docs/USER_FEEDBACK.md`, `README.md`, `USER_GUIDE_UK.md`, `CHANGELOG.md`.
- Оцінки з [docs/USER_FEEDBACK.md](file:///home/antigravity/kobzar_app/docs/USER_FEEDBACK.md) — середня **7.3 / 10**:
  - **Олена** (Ubuntu 24.04 Linux): **8 / 10**
  - **Максим** (Android, `~390dp`): **7 / 10**
  - **Пані Галина** (Windows 11, викладачка музики): **7 / 10**

---

## 7. Відомі обмеження, дрібні нотатки та Backlog `v1.1`

### Дрібні нотатки (`MINOR` / документація — неблокуючі)
1. **Android:** APK підписаний debug-ключем (`CN=Android Debug`) і має розмір `50M` (3 ABI в одному файлі); для Google Play потрібні release keystore та AAB / `--split-per-abi`.
2. **Windows:** відсутній готовий `.exe` у поточній Linux VM — збирати на `windows-latest` через GitHub Actions або локально на Windows.
3. **Документація (`README.md` / `USER_GUIDE_UK.md`):**
   - У `README.md` рядок `42` посилається на `docs/USER_FEEDBACK_*.md` замість фактичного `docs/USER_FEEDBACK.md`.
   - У `README.md` рядок `26` не згадує `dist/kobzar-1.0.0-linux-x64.tar.gz`, а рядок `20` не перелічує `Shift+←/→`, `Ctrl+Shift+T`, `Esc`, `?`.
   - У `USER_GUIDE_UK.md` рядок `23` пише `kobzar-linux-x64.tar.gz` замість `kobzar-1.0.0-linux-x64.tar.gz` (всередині архіву файли розпаковуються у `bundle/kobzar`).
   - У `USER_GUIDE_UK.md` рядок `102` для `Esc` зазначено «Закрити довідку / очистити фокус», хоча у `_handleKeyEvent` (`home_screen.dart:94–101`) `Esc` очищає непорожній пошук, а діалоги закриваються стандартною поведінкою `AlertDialog`.
4. **Незначні залишкові `MINOR` із `CODE_VERIFICATION.md`:** мутація `nonEmptySeen++` у `Builder` (`home_screen.dart:1736,1772`), відсутність `minSize` у `linux/runner/my_application.cc`, відсутність окремої збірки шрифтів із кирилицею в `pubspec.yaml`, перевірки `_isEditingText` та Light-теми/Windows DPI у `widget_test.dart`, а також `m4a` у `packaging/kobzar.iss` (у `.desktop` `audio/mp4` вже є).

### Пріоритетний Backlog `v1.1`
1. **Release-дистрибуція:** налаштувати production Android keystore, `--split-per-abi`/AAB та автоматично публікувати готовий підписаний `Kobzar-Setup.exe` у GitHub Releases.
2. **Android UX:** фонове відтворення (`foregroundService`, `WAKE_LOCK`, керування на екрані блокування), автосканування папки з MP3, автоскрол активного куплету, спрощення слайдера гучності на головному екрані телефона.
3. **Linux / Desktop UX:** MPRIS/D-Bus (медіаклавіші та індикатор GNOME), SVG-іконка, FFT-аналіз локальних MP3 у візуалізаторі, `minSize` вікна.
4. **Контент і доступність:** вбудувати кириличні шрифти в `assets/`, додати 6 унікальних обкладинок і читання тегів ID3/FLAC, повніші версії мелодій (2–3 куплети), регулятор темпу, кнопку вимкнення перкусії та масштабування шрифту (`A+`/`A−`).
