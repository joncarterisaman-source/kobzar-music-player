# Звіт верифікації коду — Музичний плеєр «Кобзар»

**Об’єкт аудиту:** `/home/antigravity/kobzar_app` (`lib/`, `test/`, `android/`, `linux/`, `windows/`, `packaging/`, `pubspec.yaml`)  
**Дата:** 2026-12-22  
**Режим перевірки:** Статичний аудит усіх 9 файлів у `lib/`, обох тестів у `test/`, платформних конфігурацій та чисельна перевірка математики DSP/WCAG через Python 3 (без редагування продакшн-коду).  
**Статус `flutter analyze` / `flutter test`:** **Не запущено через паралельну release-збірку** — під час аудиту в процесі виконувався конвеєр `flutter build linux --release` → `./packaging/build_deb.sh` → `flutter build apk --release` (кроки 1–2 завершились, активний крок 3/3 `assembleRelease` із блокуванням `.dart_tool`). Щоб не спричинити конфлікт кешу й `.dart_tool`, команди `flutter analyze` та `flutter test` відкладено для окремого прогону після завершення збірки.

---

## 1. Підсумковий вердикт

> **Вердикт: GO WITH NOTES (0 `BLOCKER`, 6 `MAJOR`, 13 `MINOR`)**

Код чистий, добре структурований, без заглушок і без порушень критичних пунктів `docs/DESIGN_CRITIQUE.md` (відсутні `withOpacity`, `google_fonts`, 5-смуговий EQ, фіктивні `48 kHz / 24-bit` та мертві кнопки). Формули 3-смугового biquad EQ і заголовок `RIFF/WAVE/fmt /data` математично коректні й стабільні. Водночас виявлено **6 суттєвих дефектів рівня `MAJOR`** (зокрема витік тимчасових WAV-файлів на диску, race conditions у `PlayerController`, потенційний `UnsupportedError` у fallback-експорті на Android та надлишкові перебудови `ThemeData`/`MaterialApp` на кожен тік позиції), які варто усунути в найближчому патчі.

| Рівень | Кількість | Короткий зміст |
| --- | :---: | --- |
| **BLOCKER** | **0** | Критичних блокерів компіляції, кліпінгу скінченного сигналу або поламаного RIFF-заголовка немає |
| **MAJOR** | **6** | Витік temp WAV на диску; race conditions у `PlayerController`; `getDownloadsDirectory()` crash на Android fallback; перебудова `MaterialApp`/тем на кожен тік позиції; відсутність санітизації `NaN`/`Inf` у DSP/`EqSettings`; відсутність unit-тестів `PlayerController` і перевірки екстремумів DSP |
| **MINOR** | **13** | Неодинична АЧХ Freeverb-style `_AllpassFilter`; мутація `nonEmptySeen++` у `Builder`; гонка імені файлу при експорті WAV; висота SeekBar `40dp < 48dp` на мобільному; прогалини `Semantics`/тестів/десктопного min-size/`m4a` у `.desktop`/debug-підпис APK тощо |
| **PASS** | **12** | Усі 9 файлів `lib/`, математика RBJ biquad, стійкість comb-фільтрів, `RIFF/WAVE` заголовок, WCAG-правки, офлайн-шрифти, права Android/Linux/Windows, `build_deb.sh` |

---

## 2. Покриття перевірки (`lib/`)

| Файл | Рядків | Статус | Ключові знахідки |
| --- | :---: | :---: | --- |
| `lib/main.dart` | 62 | `MAJOR` | `ListenableBuilder` обгортає весь `MaterialApp` і перестворює обидві `ThemeData` на кожен тік `_position` |
| `lib/theme/kobzar_theme.dart` | 600 | `PASS` | Уніфікований `KobzarColors`, офлайн serif/sans стеки, контраст WCAG перевірено програмно |
| `lib/models/track.dart` | 258 | `MAJOR` | `EqSettings.copyWith` використовує `.clamp(-12.0, 12.0)`, що не відсіює `NaN` |
| `lib/audio/melodies.dart` | 1129 | `PASS` (1 `MINOR`) | Усі 6 партитур валідні; є мертвий вираз `(e.$1 >= 8.0 ? 0 : 0)` у `_buildKozak` |
| `lib/audio/dsp_engine.dart` | 779 | `PASS` (1 `MAJOR`, 3 `MINOR`) | RBJ biquad і RIFF/WAVE коректні; бракує захисту від `NaN`/`Inf` у `_softLimit`/фільтрах/кодері; `_AllpassFilter` не має строго одиничної АЧХ |
| `lib/audio/player_controller.dart` | 818 | `MAJOR` | Витік temp WAV на диску; race conditions між `await`; `getDownloadsDirectory()` fallback на Android; не скидається `_position`/`_duration` при видаленні поточного локального треку |
| `lib/widgets/visualizer.dart` | 544 | `PASS` (1 `MINOR`) | `RepaintBoundary`, `WidgetsBindingObserver`, `disableAnimations`; у рядку візуалізатора лишились сирі скорочення `RMS`/`Пік` |
| `lib/widgets/track_row.dart` | 430 | `PASS` (1 `MINOR`) | Добре адаптовано до `TextScaler 2.0×`; надлишковий тернарний вираз `isActive ? colors.textPrimary : colors.textPrimary` |
| `lib/screens/home_screen.dart` | 2572 | `PASS` (4 `MINOR`) | Усі правки `DESIGN_CRITIQUE.md` враховано; знайдено мутацію `nonEmptySeen++` у `Builder`, висоту SeekBar `40dp` на мобільному, дрібні прогалини `Semantics` |

---

## 3. Детальні знахідки за пріоритетами

### `MAJOR` (рекомендовано виправити в найближчому релізі)

#### MAJOR-01: Необмежений витік тимчасових `.wav` файлів на диску
- **Файл:** [player_controller.dart](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L618-L626)
- **Доказ:** Щоразу, коли `_prepareAndPlayCurrent()` готує вбудовану мелодію (перемикання треку, зміна тембру, пересинтез EQ після debounce — навіть при потраплянні в `_synthCache`!), створюється новий файл:
  ```dart
  final wavPath =
      '${tempDir.path}/kobzar_${track.id}_${_timbre.id}_${DateTime.now().millisecondsSinceEpoch}.wav';
  await file.writeAsBytes(result.wavBytes, flush: true);
  ```
  Жоден попередній тимчасовий файл **ніколи не видаляється** (ані при зміні треку, ані при `gen != _synthGeneration` на рядку 624–626, ані в `dispose()`).
- **Ризик:** Кожен WAV має розмір `4.11–5.32 MiB`. За 20 перемикань/підлаштувань EQ на диску накопичується `~90–106 MiB` сміття; особливо критично для Android і частих сесій.
- **Рекомендація:** Зберігати `wavPath` поруч із кешем (за детермінованим ім’ям, наприклад хешем `req.cacheKey`, або очищувати старі `kobzar_*.wav` при старті/eviction/`dispose()`), а при скасованій генерації (`gen != _synthGeneration`) одразу видаляти щойно записаний файл.

#### MAJOR-02: Race conditions у життєвому циклі `PlayerController` при швидких діях
- **Файл:** [player_controller.dart](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L550-L650), [player_controller.dart](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L711-L728)
- **Докази:**
  1. У гілці вбудованого треку (рядки 628–643) перевірка `if (_disposed || gen != _synthGeneration) return;` виконується **до**, але **не між** `await _player!.stop()`, `await _player!.setVolume(_volume)`, `await _player!.play(...)` / `setSource(...)` / `seek(...)`. При швидкому перемиканні треків або виклику `dispose()` застарілий виклик здатен перезаписати `_isPlaying` або підставити старе джерело.
  2. У гілці локального файлу (рядки 575–591) перевірки `_disposed || gen != _synthGeneration` **відсутні повністю**.
  3. У блоці `catch (e)` (рядок 645) перевіряється лише `gen != _synthGeneration`, без `_disposed`.
  4. На рядку 607 (`_tracks[_currentIndex] = track.copyWith(duration: result.duration);`) індекс `_currentIndex` міг зміститися під час `await _getOrSynthesize(track)`, якщо користувач видалив попередній локальний трек (`idx < _currentIndex` у `removeLocalTrack` не інкрементує `_synthGeneration`). Тоді нова тривалість запишеться в **чужий** трек.
  5. У `removeLocalTrack()` (рядок 725) при видаленні поточного треку викликається `_prepareAndPlayCurrent(autoPlay: false, preservePosition: false)` без скидання `_position = Duration.zero` та `_duration = currentTrack.duration`, через що в UI мигтять старі таймкоди видаленого файлу.
- **Рекомендація:** Оновлювати `_tracks` за `track.id` (`indexWhere`), додавати перевірку `if (_disposed || gen != _synthGeneration) return;` після кожного `await` (включно з локальною гілкою і `catch`), а в `removeLocalTrack` при `removingCurrent` одразу скидати `_position` та `_duration`.

#### MAJOR-03: Fallback експорту WAV гарантовано падає на Android (`getDownloadsDirectory()`)
- **Файл:** [player_controller.dart](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L758-L765)
- **Доказ:**
  ```dart
  } catch (_) {
    // Fallback: збереження у теку Documents/Downloads
    final dir = await getDownloadsDirectory() ??
        await getApplicationDocumentsDirectory();
    final outPath = '${dir.path}/$fileName';
    await File(outPath).writeAsBytes(result.wavBytes, flush: true);
    savedUri = Uri.file(outPath);
  }
  ```
  За документацією самого пакета `path_provider-2.1.7/lib/path_provider.dart:215–217`:
  > *"Throws an [UnsupportedError] when the current platform has no concept of a downloads directory at all."*
  На Android/iOS виклик `getDownloadsDirectory()` кине `UnsupportedError`, тому оператор `?? getApplicationDocumentsDirectory()` **ніколи не виконається**. Крім того, на десктопі не перевіряється існування каталогу (`await dir.create(recursive: true)`), і блок `catch (_)` поглинає помилки прав доступу/скасування.
- **Рекомендація:** Обгорнути `getDownloadsDirectory()` у власний `try/catch` (або перевіряти `Platform.isAndroid`/`isIOS`), явно викликати `dir.create(recursive: true)` та перехоплювати лише винятки відсутності порталу/плагіна, а не будь-які системні помилки.

#### MAJOR-04: Перебудова всього `MaterialApp` і перестворення двох `ThemeData` на кожен тік позиції
- **Файли:** [main.dart](file:///home/antigravity/kobzar_app/lib/main.dart#L47-L59), [player_controller.dart](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L220-L225)
- **Доказ:** `ListenableBuilder(listenable: _controller, ...)` у `main.dart` обгортає `MaterialApp` і щоразу викликає `kobzarLightTheme()` та `kobzarDarkTheme()` заново. Під час відтворення `player.onPositionChanged` викликає `_safeNotify()` багато разів на секунду (типово 5–20 Гц). Це призводить до зайвих алокацій `ThemeData`, `TextTheme`, `InputDecorationTheme`, `ButtonStyle` та перебудови всього дерева віджетів включно зі вкладками списку й EQ.
- **Рекомендація:** Кешувати екземпляри `ThemeData` (`static final _darkTheme = kobzarDarkTheme();`, `_lightTheme = kobzarLightTheme();`) та підписати `MaterialApp` лише на зміну `themeMode` (наприклад через `ValueNotifier<ThemeMode>` / `ValueListenableBuilder`).

#### MAJOR-05: Відсутня санітизація `NaN` / `Infinity` на межах DSP і `EqSettings`
- **Файли:** [dsp_engine.dart](file:///home/antigravity/kobzar_app/lib/audio/dsp_engine.dart#L349-L359), [dsp_engine.dart](file:///home/antigravity/kobzar_app/lib/audio/dsp_engine.dart#L401-L407), [dsp_engine.dart](file:///home/antigravity/kobzar_app/lib/audio/dsp_engine.dart#L96-L162), [track.dart](file:///home/antigravity/kobzar_app/lib/models/track.dart#L143-L147)
- **Докази:**
  1. У Dart вираз `double.nan.clamp(-12.0, 12.0)` повертає **`NaN`**, а не `-12.0` чи `0.0`. Якщо у `SharedPreferences` потрапить зіпсоване `NaN`/`Infinity`, воно пройде через `EqSettings.copyWith` у `BiquadFilter` та `Slider`.
  2. `_softLimit(double sample)` при `sample = double.infinity` обчислює `excess / (excess + headroom) = Inf / Inf = NaN`, а при `NaN` повертає `NaN`.
  3. `encodePcm16StereoWav()` на рядках 402–403 виконує `(left[i].clamp(-0.999, 0.999) * 32767.0).round()` — для `NaN` це кидає `UnsupportedError: Infinity or NaN toInt`.
  4. `BiquadFilter.lowShelf/peaking/highShelf` не перевіряють `sampleRate > 0`, `freqHz > 0 && freqHz < sampleRate * 0.5`, `q > 0`, `a0 != 0` та `.isFinite` для `gainDb`.
  5. `left.length != right.length` не перевіряється в `applyThreeBandEq`, `applyStereoReverb` і `encodePcm16StereoWav`.
  - *Примітка:* Для нормальних скінченних значень із UI захист від кліпінгу (`_softLimit` → `0.96` + нормалізація піка `> 0.94 → 0.92`) працює надійно.
- **Рекомендація:** Додати перевірку `x.isFinite ? x.clamp(...) : 0.0` у `EqSettings.copyWith`, `_softLimit`, `encodePcm16StereoWav` та `ArgumentError`/guard у конструкторах `BiquadFilter`.

#### MAJOR-06: Прогалини тестового покриття (`PlayerController` і крайні режими DSP)
- **Файли:** [dsp_engine_test.dart](file:///home/antigravity/kobzar_app/test/dsp_engine_test.dart), [widget_test.dart](file:///home/antigravity/kobzar_app/test/widget_test.dart)
- **Докази:**
  - Повністю відсутні unit-тести для `PlayerController` (`dispose()`, `selectTrack`, `nextTrack`, `previousTrack`, `shuffle`, `repeat`, `toggleFavorite`, `removeLocalTrack`, `seek`, `resetEq`, debounce `280ms`, швидке перемикання треків, обробка помилок).
  - У `dsp_engine_test.dart` не перевіряється:
    - поле `RIFF` chunk size на зміщенні `4` (`view.getUint32(4, Endian.little) == bytes.length - 8`);
    - послаблення (`-12 dB`) для `Mid (1 кГц)` і `High (6 кГц)` (перевірено лише підсилення);
    - явна відсутність `NaN`/`Inf` і `peak <= 0.94` для **усіх 6 мелодій × 3 тембрів** при екстремальних налаштуваннях (`+12/+12/+12 dB`, `reverbMix: 1.0`);
    - стійкість реверберації на довгому хвості тиші;
    - детермінованість результату для однакових `SynthRequest`.
  - У `widget_test.dart` не перевіряється:
    - Light-тема на `960×680` і `360×740 @ TextScaler 2.0×`;
    - Windows DPI-масштабування (`960×680` при `TextScaler 1.25×` / `1.5×`);
    - клавіатурний guard `_isEditingText` (щоб введення `s`, `r`, `l`, `m`, `Space` у полі пошуку не перемикало плеєр);
    - приховування міні-плеєра при відкритій клавіатурі (`viewInsets.bottom > 0`).

---

### `MINOR` (неблокуючі дефекти, точність математики, UX та пакування)

1. **MINOR-01 — Неодинична АЧХ `_AllpassFilter` (Freeverb-апроксимація замість строгого Schroeder allpass):**  
   [dsp_engine.dart:210-212](file:///home/antigravity/kobzar_app/lib/audio/dsp_engine.dart#L210-L212) реалізує `output = -input + buffered; _buffer[_idx] = input + buffered * feedback;`. Передавальна функція має вигляд $H(z) = \frac{-1 + (1+g)z^{-N}}{1 - g z^{-N}}$. Чисельна перевірка при `g = 0.5`: `|H| = 1.0000` при $z^{-N}=+1$, **`|H| = 1.6667` (+4.44 дБ)** при $z^{-N}=-1$, **`|H| = 1.6125`** при $z^{-N}=\pm j$. На двох послідовних фільтрах це дає до **`2.78×` (+8.87 дБ)** тембрального забарвлення (фільтр усе одно BIBO-стійкий, бо $|z| = 0.5^{1/N} < 1$). Для істинного одиничного Schroeder allpass потрібна формула `v = input + g * buffered; output = buffered - g * v; _buffer[_idx] = v;`.
2. **MINOR-02 — Мутація змінної `nonEmptySeen++` усередині `Builder`:**  
   [home_screen.dart:1736,1765-1783](file:///home/antigravity/kobzar_app/lib/screens/home_screen.dart#L1736-L1783) інкрементує зовнішню змінну `nonEmptySeen` усередині замикання `Builder.builder`. Якщо Flutter перебудує окремий `Builder` поза послідовністю всього циклу (наприклад під час часткового оновлення/hot reload), `lineOrdinal` спотвориться і тап по рядку тексту перемотає у неправильну позицію. Слід обчислювати `lineOrdinal` прямо у `for`-циклі без `Builder`.
3. **MINOR-03 — Гонка імені файлу в `exportCurrentTrackWav()`:**  
   [player_controller.dart:744-746](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L744-L746) після `await _getOrSynthesize(track)` формує `fileName` із поточного поля `_timbre.id`, а не захопленої до `await` копії тембру. Якщо змінити тембр під час рендеру, файл отримає нову назву зі старим звуком.
4. **MINOR-04 — Висота слайдера перемотування `40dp < 48dp` на Android:**  
   [home_screen.dart:1033](file:///home/antigravity/kobzar_app/lib/screens/home_screen.dart#L1033) задає `height: isMobile ? kMinTouchTargetMobile - 8 : 30` (`40dp`), а [home_screen.dart:1067-1085](file:///home/antigravity/kobzar_app/lib/screens/home_screen.dart#L1067-L1085) (`InkWell` перемикання залишку часу) має лише `padding: vertical 2` без `minHeight: 48` на мобільному.
5. **MINOR-05 — Неповна `Semantics` розмітка на горизонтальних слайдерах EQ і реверберації:**  
   `_VerticalEqBand` ([home_screen.dart:2441](file:///home/antigravity/kobzar_app/lib/screens/home_screen.dart#L2441)) має явний `Semantics(label: ..., value: ...)`, тоді як `_HorizontalEqSlider` ([home_screen.dart:2525](file:///home/antigravity/kobzar_app/lib/screens/home_screen.dart#L2525)) і слайдер реверберації ([home_screen.dart:2030](file:///home/antigravity/kobzar_app/lib/screens/home_screen.dart#L2030)) — ні.
6. **MINOR-06 — Поведінка «Зберегти як WAV» із меню неактивного треку:**  
   [home_screen.dart:1597-1606](file:///home/antigravity/kobzar_app/lib/screens/home_screen.dart#L1597-L1606) при експорті неактивного треку викликає `selectTrackById(track.id, autoPlay: false)`, що зупиняє поточне відтворення й перемикає плеєр, замість експортувати вказаний `trackId` у фоні.
7. **MINOR-07 — FIFO замість LRU в `_synthCache` і розмір кешу в RAM:**  
   [player_controller.dart:543-546](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L543-L546) видаляє `_synthCache.keys.first` без переміщення часто використовуваних записів у кінець. Максимальний розмір 12 треків × найдовший (`nich`, `31.60 с`, `5.32 MiB`) = **`~63.8 MiB` WAV + `~1.6 MiB` кадрів візуалізатора** (`~65.4 MiB` у RAM); для бюджетних Android-пристроїв варто розглянути `6–8` записів або LRU.
8. **MINOR-08 — Дрібні дефекти якості коду:**  
   - [melodies.dart:825](file:///home/antigravity/kobzar_app/lib/audio/melodies.dart#L825): мертвий вираз `e.$3 + (e.$1 >= 8.0 ? 0 : 0)`.
   - [track_row.dart:104-106](file:///home/antigravity/kobzar_app/lib/widgets/track_row.dart#L104-L106): надлишковий тернарний вираз `isActive ? colors.textPrimary : colors.textPrimary`.
   - [player_controller.dart:334](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L334): порожній `catch (_) {}` у `setVolume()`.
   - [player_controller.dart:564](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L564): синхронний `File(path).existsSync()` в UI-потоці (краще `await File(path).exists()`).
   - [player_controller.dart:653](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L653): `importLocalFiles()` не має прапорця захисту від подвійного кліку (на відміну від `_isExporting`).
   - [dsp_engine.dart:414](file:///home/antigravity/kobzar_app/lib/audio/dsp_engine.dart#L414): тихий fallback невідомого `melodyId` на `kMelodyScores.values.first`.
9. **MINOR-09 — `m4a` підтримується в коді, але відсутній у `MimeType` `.desktop`:**  
   [player_controller.dart:658](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L658) дозволяє `['mp3', 'wav', 'ogg', 'flac', 'm4a']`, тоді як [kobzar.desktop:17](file:///home/antigravity/kobzar_app/packaging/kobzar.desktop#L17) перелічує лише `audio/mpeg;audio/wav;audio/ogg;audio/flac;`.
10. **MINOR-10 — Нативні десктопні раннери без `minSize` та з темним фоном старту:**  
    [my_application.cc:25,46](file:///home/antigravity/kobzar_app/linux/runner/my_application.cc#L25-L46) та [main.cpp:29](file:///home/antigravity/kobzar_app/windows/runner/main.cpp#L29) задають стартовий розмір `1280×760`, але не обмежують мінімальний розмір вікна `960×680`; на Linux стартовий фон `#000000` може давати короткий темний спалах при світлій темі. Також `G_APPLICATION_NON_UNIQUE` дозволяє запуск кількох копій плеєра одночасно.
11. **MINOR-11 — `packaging/build_deb.sh` не перевіряє `flutter_assets`/`lib/` всередині bundle:**  
    [build_deb.sh:36-45,79-81](file:///home/antigravity/kobzar_app/packaging/build_deb.sh#L36-L81) перевіряє лише наявність каталогу й бінарника `kobzar` і безумовно ставить `0644` на всі інші файли (для `.so` на Linux це працює, але явна перевірка `data/flutter_assets` і `lib/` підсилить надійність скрипта).
12. **MINOR-12 — Підпис Android Release APK і `READ_MEDIA_AUDIO` для Google Play:**  
    [build.gradle.kts:36](file:///home/antigravity/kobzar_app/android/app/build.gradle.kts#L36) використовує `debug` ключ для `release` (очікувано й чесно для локальної VM-збірки, але перед публічною роздачею потрібен власний keystore). В [AndroidManifest.xml:2](file:///home/antigravity/kobzar_app/android/app/src/main/AndroidManifest.xml#L2) дозвіл `READ_MEDIA_AUDIO` коректний, проте при використанні лише системного `file_picker` (SAF) Google Play іноді вимагає окремого обґрунтування цього дозволу.
13. **MINOR-13 — Скорочення `RMS`/`Пік` у візуалізаторі:**  
    [visualizer.dart:243-253](file:///home/antigravity/kobzar_app/lib/widgets/visualizer.dart#L243-L253) показує сирі позначки `RMS` і `Пік` поруч із перемикачем режимів (у вкладці «Звук і EQ» підписи вже людяніші: `Гучність (RMS)` / `Пік сигналу`, відповідно до `DESIGN_CRITIQUE.md`).

---

## 4. Чисельна верифікація DSP та пам’яті

### 4.1. Biquad-фільтри (RBJ Audio EQ Cookbook, $F_s = 44\,100$ Гц)

Усі 3 фабрики (`lowShelf`, `peaking`, `highShelf`) у [dsp_engine.dart:84-171](file:///home/antigravity/kobzar_app/lib/audio/dsp_engine.dart#L84-L171) точно відповідають формулам Robert Bristow-Johnson (Direct Form II Transposed, коректний знак зворотного зв’язку `-a1 * y`, `-a2 * y`).

| Фільтр | Макс. радіус полюса | АЧХ на контрольних частотах | Стабільність |
| --- | :---: | --- | :---: |
| `LowShelf 120 Гц, +12 дБ` (`Q = 0.7071`) | `0.99148` | `20 Гц: +11.99`, `60 Гц: +11.10`, `120 Гц: +6.00`, `1 кГц: +0.00`, `10 кГц: +0.00 дБ` | ✅ `< 1.0` |
| `LowShelf 120 Гц, -12 дБ` (`Q = 0.7071`) | `0.98307` | `20 Гц: -11.99`, `60 Гц: -11.10`, `120 Гц: -6.00`, `1 кГц: 0.00`, `10 кГц: 0.00 дБ` | ✅ `< 1.0` |
| `Peaking 1 кГц, +12 дБ` (`Q = 1.0`) | `0.96503` | `100 Гц: +0.16`, `500 Гц: +3.95`, `1 кГц: +12.00`, `2 кГц: +3.92`, `10 кГц: +0.11 дБ` | ✅ `< 1.0` |
| `Peaking 1 кГц, -12 дБ` (`Q = 1.0`) | `0.86709` | `100 Гц: -0.16`, `500 Гц: -3.95`, `1 кГц: -12.00`, `2 кГц: -3.92`, `10 кГц: -0.11 дБ` | ✅ `< 1.0` |
| `HighShelf 6 кГц, +12 дБ` (`Q = 0.7071`) | `0.46572` | `100 Гц: 0.00`, `1 кГц: +0.01`, `6 кГц: +6.00`, `12 кГц: +11.62`, `18 кГц: +11.99 дБ` | ✅ `< 1.0` |
| `HighShelf 6 кГц, -12 дБ` (`Q = 0.7071`) | `0.64446` | `100 Гц: 0.00`, `1 кГц: -0.01`, `6 кГц: -6.00`, `12 кГц: -11.62`, `18 кГц: -11.99 дБ` | ✅ `< 1.0` |

### 4.2. Реверберація Шрьодера
- Паралельні comb-фільтри (4 шт. на канал, stereo `spread = 23` семпли): коефіцієнти зворотного зв’язку **`0.80, 0.78, 0.81, 0.79`** — усі строго `< 1.0` (пікове підсилення $1/(1-g) \le 5.26\times$, скомпенсовано множником `mono * 0.26`).
- Коефіцієнти демпфування: **`0.22, 0.24, 0.21, 0.23`** — строго в `(0, 1)`, ФНЧ першого порядку пасивний і стійкий.
- Послідовні allpass-фільтри (2 шт. на канал): `feedback = 0.5 < 1.0` (стійкі; щодо не-одиничної АЧХ див. `MINOR-01`).

### 4.3. Заголовок `RIFF/WAVE/fmt /data` (`encodePcm16StereoWav`)
- Байти `0..3`: `RIFF`; `4..7`: `36 + dataSize` (LE `uint32`); `8..11`: `WAVE`.
- Байти `12..15`: `fmt `; `16..19`: `16`; `20..21`: `1` (PCM); `22..23`: `2` (stereo); `24..27`: `44100`; `28..31`: `176400`; `32..33`: `4`; `34..35`: `16`.
- Байти `36..39`: `data`; `40..43`: `sampleCount * 4` (LE `uint32`).
- Квантування: `clamp(-0.999, 0.999) * 32767.0` → діапазон `[-32734, +32734]`, безпечно всередині `Int16`.

### 4.4. Оцінка споживання пам’яті
| Мелодія | Тривалість (+1.6 с хвіст) | Розмір WAV | Кадри візуалізатора (50 мс) |
| --- | :---: | :---: | :---: |
| `shchedryk` | `27.69 с` | `4.66 MiB` | `554` (`121.2 KiB`) |
| `kalyna` | `28.27 с` | `4.76 MiB` | `566` (`123.8 KiB`) |
| `nich` | `31.60 с` | `5.32 MiB` | `632` (`138.2 KiB`) |
| `kozak` | `29.29 с` | `4.93 MiB` | `586` (`128.2 KiB`) |
| `pidmanula` | `24.46 с` | `4.11 MiB` | `490` (`107.2 KiB`) |
| `rozpryahaite` | `26.01 с` | `4.38 MiB` | `521` (`114.0 KiB`) |

- Робочий буфер `Isolate.run` (`Float64List` L+R для `nich`): **`~21.26 MiB`** (звільняється після повернення з ізоляту).
- Верхня межа кешу `_synthCache` (12 треків): **`~63.79 MiB` WAV + `~1.6 MiB` візуалізатор**.

---

## 5. Перевірка відповідності `docs/DESIGN_CRITIQUE.md` та WCAG 2.1

| Критерій | Результат | Доказ |
| --- | :---: | --- |
| Відсутність `withOpacity` | `PASS` | `grep` по `lib/` і `test/` — **0 збігів** (використано `withValues(alpha: ...)`) |
| Відсутність `google_fonts` / CDN-запитів | `PASS` | `grep` по `lib/`, `test/`, `pubspec.yaml` — **0 збігів**; окремі офлайн serif/sans стеки у `kobzar_theme.dart` |
| Рівно 3-смуговий EQ (`120 Гц / 1 кГц / 6 кГц`) | `PASS` | Немає згадок про `60/230/910/3.6k/14k Hz`; є 3 тембри, реверберація `0–100%`, 5 пресетів і кнопка `Скинути` |
| Чесний формат WAV (`44.1 kHz · 16-bit`) | `PASS` | `grep` на `48 kHz` / `24-bit` — **0 збігів**; усюди виводиться `44.1 kHz · 16-bit · Stereo WAV` |
| Відсутність мертвих кнопок / заглушок | `PASS` | Усі кнопки підключено до реальних дій (`importLocalFiles`, `exportCurrentTrackWav`, тема, довідка, EQ, реверберація, фільтри) |
| Шрифти `>= 12px` | `PASS` | `grep` по `lib/` — жодного `fontSize`/`size < 12` для тексту |
| Підключення асетів у `pubspec.yaml` | `PASS` | Оголошено `assets/covers/` (`kalyna.jpg`, `night.jpg`, `steppe.jpg`) та `assets/icon/kobzar_icon.png` |
| Dark `trackRail / bgElevated` (`>= 3.0:1`) | `PASS` | `#6B7E9D / #1A2234` = **`3.85:1`** (було `2.73:1`) |
| Dark `borderStrong / bgActiveRow` (`>= 3.0:1`) | `PASS` | `#7389AC / #26334D` = **`3.55:1`** (було `2.62:1`) |
| Light `accentSecondaryText` на теплих поверхнях | `PASS` | `#92400E` на `accentSecondarySoft` = **`6.30:1`**, на `bgHover` = **`5.69:1`**, на `bgActiveRow` = **`5.23:1`** |
| Light `trackRail / bgElevated` і `bgSurface` | `PASS` | `#8F8779`: **`3.55:1`** (`bgElevated`) і **`3.38:1`** (`bgSurface`) |
| Dark `textMuted / bgActiveRow` (`>= 4.5:1`) | `PASS` | `#9AA8BC / #26334D` = **`5.23:1`** |
| Жест «Назад» на Android / клавіатура | `PASS` | Свайп міні-плеєра ігнорує `24dp` з країв; міні-плеєр ховається при `viewInsets.bottom > 0`; є `Landscape` режим (`height < 500 && width > height`) |

---

## 6. Безпека та права платформ (`PASS` із дрібними нотатками)

- **Android ([AndroidManifest.xml](file:///home/antigravity/kobzar_app/android/app/src/main/AndroidManifest.xml)):** Мінімальні права — `READ_MEDIA_AUDIO` (API 33+) і `READ_EXTERNAL_STORAGE` із `android:maxSdkVersion="32"`. Немає `INTERNET`, `WRITE_EXTERNAL_STORAGE` чи `MANAGE_EXTERNAL_STORAGE`. (Нотатки: див. `MINOR-12`.)
- **Linux ([my_application.cc](file:///home/antigravity/kobzar_app/linux/runner/my_application.cc)):** Коректне звільнення `dart_entrypoint_arguments` (`g_clear_pointer(..., g_strfreev)`), узгоджений `APPLICATION_ID` = `ua.kobzar.player.kobzar` із `StartupWMClass` у `kobzar.desktop`, український заголовок вікна.
- **Windows ([main.cpp](file:///home/antigravity/kobzar_app/windows/runner/main.cpp)):** Коректна пара `CoInitializeEx(COINIT_APARTMENTTHREADED)` / `CoUninitialize()`, `SetQuitOnClose(true)`, UTF-16 український заголовок.
- **Linux `.deb` ([build_deb.sh](file:///home/antigravity/kobzar_app/packaging/build_deb.sh)):** `set -euo pipefail`, безпечний `mktemp -d` + `trap cleanup EXIT`, лапки на всіх змінних, `--root-owner-group`, коректні права `0755`/`0644`, адекватні залежності `libgtk-3-0`, `gstreamer1.0-*`, `libasound2 | libasound2t64` (сумісно з Ubuntu 24.04).

---

## 7. Наступні обов’язкові кроки після завершення поточної збірки

1. Виконати `/opt/flutter/bin/flutter analyze` (ціль — 0 errors / 0 warnings / 0 infos) та `/opt/flutter/bin/flutter test` і доповнити фактичним виводом журнал релізу.
2. У першочерговому порядку виправити **`MAJOR-01`** (витік temp WAV), **`MAJOR-02`** (race conditions у `PlayerController`), **`MAJOR-03`** (`getDownloadsDirectory()` fallback на Android) і **`MAJOR-04`** (кешування `ThemeData` у `main.dart`).
3. Додати перевірки `isFinite` у `dsp_engine.dart` / `EqSettings` (`MAJOR-05`) і розширити тести (`MAJOR-06`).
