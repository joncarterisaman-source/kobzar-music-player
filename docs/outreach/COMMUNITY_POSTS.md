# Чернетки дописів для спільнот — «Кобзар»

> **Перед публікацією на будь-якому майданчику:**
> 1. Додайте файл **`LICENSE`** у корінь репозиторію (особливо обов’язково для `r/opensource`, AlternativeTo та Awesome-lists).
> 2. Синхронізуйте `README.md` і `USER_GUIDE_UK.md` (посилання на `1.2.0` замість `1.0.0`, фактичні BPM/розміри мелодій).
> 3. Додайте реальні скриншоти (і за можливості коротке аудіо/відео-демо `15–30 с` зі звуком) — без них дописи про музичний плеєр читають гірше.
> 4. Завжди перевіряйте актуальні правила самопросування конкретного каналу / сабреддіту й **не публікуйте** однакові тексти масово («кроспост-спам»).

---

## Українською мовою

### 1. DOU.ua (рубрика «Пет-проєкти» / форум)

**Варіант заголовка:**
> Написав на Flutter офлайн-first музичний плеєр «Кобзар» із pure-Dart DSP-синтезатором (Linux, Android, Windows, iOS)

**Текст допису:**

Всім привіт! Хочу поділитися своїм пет-проєктом і попросити конструктивного фідбеку від розробників та користувачів.

Я зробив **«Кобзар» (`v1.2.0`)** — кросплатформний український музичний плеєр на **Flutter 3.50 / Dart**, який працює за принципом **офлайн-first**:

- **Репозиторій:** https://github.com/joncarterisaman-source/kobzar-music-player

**Що всередині (коротко про технічну частину):**
- **Власний pure-Dart поліфонічний DSP-рушій (`lib/audio/dsp_engine.dart`).** Генерує реальні стерео WAV (`44.1 kHz · 16-bit`) у фоновому `Isolate` з кешуванням. Вбудовані 6 українських мелодій (*Щедрик*, *Ой у лузі червона калина*, *Ніч яка місячна*, *Їхав козак за Дунай*, *Ти ж мене підманула*, *Розпрягайте, хлопці, коней*) + 3 тембри (*Бандура*, *Сопілка*, *Фортепіано*) із миттєвим `0.85`-секундним аудіо-прев’ю.
- **Обробка звуку й телеметрія.** 3-смуговий biquad-еквалайзер (`120 Гц`, `1 кГц`, `6 кГц`, `−12…+12 дБ`), 5 пресетів, перемикач обходу `A/B`, аналітична крива АЧХ (`20 Гц – 20 кГц`), реверберація (`0–100%`) та вимірювання `Peak dBFS`, `RMS dBFS`, крест-фактора й запасу до кліпінгу.
- **Локальні файли.** Можна відкривати власні `MP3`, `WAV`, `OGG`, `FLAC`. Написав pure-Dart екстрактор вбудованих обкладинок (`ID3v2.3/2.4 APIC` для MP3 і `METADATA_BLOCK_PICTURE` для FLAC), а якщо обкладинки немає — генерується процедурна в 4 стилях (*Вишиванка*, *Карпати*, *Степ*, *Нічна хвиля*).
- **Тексти `.lrc`.** Парсер/форматер `.lrc`, прив’язані до тактів тексти для вбудованих мелодій, підтягування sidecar `<track>.lrc`, ручний імпорт `.lrc`/`.txt` і *опціональний* пошук через відкритий API **LRCLIB** (це єдиний мережевий запит у застосунку).
- **UI і тести.** Дві теми («Карпатська ніч» і «Лляний папір»), 14+ гарячих клавіш на Desktop, живий `CustomPainter`-візуалізатор, 33 тести в `test/` (включно з адаптивністю під iPhone 11 `414×896`, Dynamic Type `1.5×` та landscape).

**Чесно про поточні обмеження:**
- **Linux** (`.deb` + `.tar.gz`), **Windows** (`.exe` через Inno Setup + `.zip`), **Android** (`.apk`) та **iOS** (`.ipa`) збираються через GitHub Actions.
- Android APK поки підписаний **debug-ключем** (для ручного встановлення, не Google Play).
- iOS-збірка — **непідписаний `.ipa`** (встановлюється через Sideloadly / AltStore / Xcode).
- У репозиторії **ще немає файлу `LICENSE`** — планую додати `[MIT / Apache-2.0 / GPL-3.0]` найближчим часом *(прибрати цей пункт, щойно додасте `LICENSE`)*.
- У розробці й тестуванні активно використовувався AI-агентний підхід (у `docs/` лежать специфікації, перевірки та рольові сценарії тестування — це не зовнішні відгуки).

**Про що хочеться почути думку:**
1. Як звучить синтез тембрів *Бандура / Сопілка / Фортепіано* на вашому залізі? Що найперше ріже слух?
2. Чи зручно працювати на Linux (GStreamer) та Windows?
3. Яку ліцензію ви б обрали для такого пет-проєкту (MIT vs GPL-3.0)?
4. Якщо у вас є власні ідеї щодо покращення DSP (наприклад, 10-смуговий EQ, більш реалістичний Karplus-Strong для бандури) — буду радий PR або Issue!

`[Додати 2–3 реальні скриншоти та за бажання коротке демо-відео]`

---

### 2. Telegram-канали

#### А) Короткий формат (до ~550 символів — для новинних/укройті дайджестів)

```text
«Кобзар» v1.2.0 — безкоштовний український музичний плеєр на Flutter (офлайн-first)

• Власний pure-Dart DSP-синтез (44.1 kHz · 16-bit · Stereo WAV)
• 6 вбудованих українських мелодій + 3 тембри (Бандура, Сопілка, Фортепіано)
• Відтворення власних MP3 / WAV / OGG / FLAC + експорт у .WAV
• 3-смуговий biquad EQ із кривою АЧХ, реверберація, синхронізовані .lrc тексти
• Збірки у GitHub Actions: Linux (.deb), Android (debug APK), Windows (.exe/.zip), iPhone (unsigned .ipa)

Код і релізи: https://github.com/joncarterisaman-source/kobzar-music-player
Будемо вдячні за баг-репорти та фідбек у GitHub Issues.
```

#### Б) Середній формат (для авторських IT- або Linux/Flutter-каналів)

```text
Зібрав і оновив до v1.2.0 пет-проєкт «Кобзар» — український музичний плеєр на Flutter із власним pure-Dart DSP-синтезатором.

Чому робив і що цікавого всередині:
1. Офлайн-first: 6 українських мелодій (від «Щедрика» до «Ніч яка місячна») рендеряться прямо на пристрої у 44.1 kHz / 16-bit Stereo WAV у фоновому Isolate — можна перемкнути тембр між бандурою, сопілкою та фортепіано й експортувати .WAV.
2. Локальна бібліотека: MP3, WAV, OGG, FLAC. Додав pure-Dart парсер обкладинок ID3v2 APIC / FLAC PICTURE, а якщо їх немає — генеруються процедурні обкладинки у 4 стилях (Вишиванка, Карпати, Степ, Нічна хвиля).
3. Звук і тексти: 3-смуговий biquad EQ (із A/B обходом, аналітичною АЧХ та телеметрією dBFS), реверберація, .lrc-тексти (включно з опціональним пошуком через LRCLIB).
4. Платформи: Linux (.deb / tar.gz), Windows (Inno Setup / zip), Android (поки debug APK для ручного встановлення), iOS 15+ (непідписаний .ipa під Sideloadly / AltStore).

Репозиторій і інструкції (USER_GUIDE_UK.md):
https://github.com/joncarterisaman-source/kobzar-music-player

Якщо спробуєте — напишіть, що варто поправити у звуці або інтерфейсі.
```

---

### 3. Reddit

#### А) `r/ukraine_dev` (українською, технічний фокус)

**Заголовок:** `Кобзар v1.2.0 — офлайн-first музичний плеєр на Flutter із pure-Dart DSP-синтезатором (прошу фідбеку)`

**Текст:**
> Привіт, спільното!
>
> Виклав у публічний доступ версію **`1.2.0`** пет-проєкту **«Кобзар»** — кросплатформного музичного плеєра на Flutter 3.50 / Dart.
>
> **Посилання:** https://github.com/joncarterisaman-source/kobzar-music-player
>
> **Основні фішки:**
> - **Pure-Dart поліфонічний DSP-рушій** у фоновому `Isolate` (`44.1 kHz · 16-bit · Stereo WAV`) — 6 українських мелодій, 3 тембри (*Бандура*, *Сопілка*, *Фортепіано*) із `0.85 с` прев’ю та експортом у `.WAV`.
> - **EQ та телеметрія:** 3-смуговий biquad (`120 Гц`, `1 кГц`, `6 кГц`), 5 пресетів, обхід `A/B`, аналітична АЧХ, реверберація (`0–100%`), `Peak / RMS dBFS`, крест-фактор.
> - **Локальні файли:** `MP3`, `WAV`, `OGG`, `FLAC` + pure-Dart парсер `ID3v2 APIC` / `FLAC METADATA_BLOCK_PICTURE` + 4 процедурні стилі обкладинок.
> - **Синхронізовані тексти:** вбудовані `.lrc`, sidecar-файли, імпорт `.lrc`/`.txt` і опціональний пошук у **LRCLIB**.
> - **CI/CD:** GitHub Actions збирає `.deb`/`.tar.gz` (Linux), `.apk` (Android, debug-підпис), `.exe`/`.zip` (Windows) та unsigned `.ipa` (iOS 15+, перевірялося тестами під iPhone 11 `414×896`).
>
> **Чесні застереження:** `LICENSE` ще потрібно додати в корінь репо; Android APK має debug-підпис, а iOS — unsigned `.ipa` (через Sideloadly / AltStore). Значна частина документації та ітерацій перевірок робилася за допомогою AI-агентного підходу.
>
> Цікавить конструктивна критика щодо коду (`lib/audio/dsp_engine.dart`), якості синтезу тембрів і досвіду запуску на вашій ОС.

#### Б) `r/Ukrainian` (культурно-мовний акцент; спершу перевірте правила сабреддіту щодо self-promotion!)

**Заголовок:** `Kobzar — an offline-first Ukrainian music player with built-in folk melodies & synced lyrics (feedback welcome)` *(або українською)*

**Текст:**
> Привіт! Хочу поділитися невеликим проєктом — **«Кобзар»**, безкоштовним музичним плеєром з українським інтерфейсом, який працює переважно офлайн.
>
> Усередині 6 відомих українських мелодій (*Щедрик*, *Ой у лузі червона калина*, *Ніч яка місячна*, *Їхав козак за Дунай*, *Ти ж мене підманула*, *Розпрягайте, хлопці, коней*), які синтезуються прямо на пристрої у трьох тембрах — **бандура, сопілка та фортепіано** — із синхронізованими текстами, щоб зручно слухати або розучувати. Також можна відкривати власні `MP3 / WAV / OGG / FLAC` файли та зберігати мелодії у `.WAV`.
>
> Програма є на GitHub (Linux `.deb`/`.tar.gz`, Windows `.exe`/`.zip`, Android `.apk` для ручного встановлення, непідписаний `.ipa` для iPhone через Sideloadly/AltStore):
> https://github.com/joncarterisaman-source/kobzar-music-player
>
> Буду радий порадам: які ще українські народні чи класичні мелодії (з тих, що перебувають у суспільному надбанні) варто додати в наступних версіях?

#### В) `r/linux` *(англійською — це англомовний сабреддіт; переконайтеся, що пост не порушує правило про self-promotion/Show-off)*

**Title:** `Kobzar v1.2.0 — an offline-first Flutter music player with a pure-Dart DSP synth and Debian package`

**Body:**
> I built **Kobzar** (`v1.2.0`), a cross-platform Ukrainian music player written in Flutter with a custom pure-Dart polyphonic DSP engine that runs on Linux (GTK 3 + GStreamer), Windows, Android, and iOS.
>
> **Repo:** https://github.com/joncarterisaman-source/kobzar-music-player
>
> **What it does on Linux:**
> - Ships as a `.deb` package (pulls in GTK 3 / GStreamer dependencies) and a portable `.tar.gz` built in GitHub Actions.
> - Plays local `MP3`, `WAV`, `OGG`, and `FLAC` files, extracts embedded `ID3v2 APIC` / `FLAC METADATA_BLOCK_PICTURE` artwork, and generates deterministic procedural covers when none are embedded.
> - Includes a pure-Dart DSP engine running in a background `Isolate` (`44.1 kHz / 16-bit / Stereo WAV`) that synthesizes 6 traditional Ukrainian melodies across 3 timbres (Bandura, Sopilka, Piano) and lets you export `.WAV` files.
> - 3-band biquad EQ (`120 Hz`, `1 kHz`, `6 kHz`) with A/B bypass, analytical magnitude response curve, reverb (`0–100%`), Peak/RMS/crest-factor telemetry, and `.lrc` synced lyrics (local/sidecar + optional LRCLIB lookup).
> - Keyboard shortcuts (`Space`, arrows, `Ctrl+O`, `Ctrl+F`, `Ctrl+1/2/3`, `?`) and dark/light themes.
>
> **Caveats:** No `LICENSE` file yet in the root repo (I'm deciding between MIT and GPL-3.0 before packaging further — suggestions welcome!). Also note there's no Flatpak/AppImage yet, and audio playback relies on `audioplayers` / GStreamer (`gstreamer1.0-plugins-good`, `gstreamer1.0-alsa`).
>
> If anyone tests the `.deb` or `.tar.gz` on Debian/Ubuntu/Mint, I'd really appreciate feedback on audio latency, GStreamer quirks, and DSP sound quality.

---

## Англійською мовою (міжнародні майданчики)

### 4. Hacker News (`Show HN`)

> **Порада:** На HN важливо не мати маркетингової лексики. Перед постом **обов’язково** додайте `LICENSE` (інакше це буде найперше зауваження в коментарях), синхронізуйте `README.md` і за можливості зробіть живу веб-демку або коротке відео зі звуком (щоб не треба було завантажувати бінарник).

**Title (≤ 80 символів):**
`Show HN: Kobzar – Offline-first Flutter music player with a pure-Dart DSP synth` *(79 символів)*

**URL:**
`https://github.com/joncarterisaman-source/kobzar-music-player`

**First comment (author's note):**
```text
Hi HN, I'm sharing Kobzar (v1.2.0), a cross-platform Ukrainian music player built with Flutter and a custom pure-Dart polyphonic DSP engine.

I wanted an offline-first player that both handles local audio files (MP3/WAV/OGG/FLAC) and includes a small built-in synthesizer for 6 public-domain/traditional Ukrainian melodies (Shchedryk, Nich Yaka Misiachna, Oi u Luzi Chervona Kalyna, etc.) rendered in 44.1 kHz / 16-bit stereo PCM inside a background Isolate.

A few technical details that might be interesting:
- Pure-Dart synthesis + 3-band biquad EQ (120 Hz, 1 kHz, 6 kHz), reverb, analytical magnitude response curve (20 Hz–20 kHz), A/B EQ bypass, and basic signal telemetry (Peak/RMS dBFS, crest factor, clipping headroom).
- 3 synthesized timbres (Bandura, Sopilka, Piano) with 0.85s audio preview and .WAV export.
- Pure-Dart artwork extraction for MP3 ID3v2.3/2.4 APIC and FLAC METADATA_BLOCK_PICTURE, falling back to 4 deterministic CustomPainter cover styles.
- .lrc synced lyrics parser/formatter with sidecar lookup and an optional LRCLIB online search (the only network call in the app).
- 33 unit and widget tests (DSP, LRC/artwork parsing, controller state, responsive layout checks).

Current limitations (being upfront):
- Builds are automated via GitHub Actions for Linux (.deb/.tar.gz), Windows (Inno Setup/.zip), Android (debug-signed APK for sideloading only), and iOS (unsigned .ipa for Sideloadly/AltStore).
- UI is currently Ukrainian-only; English localization isn't implemented yet.
- [UPDATE BEFORE POSTING: Add a LICENSE file before submitting, or mention explicitly why it's missing.]
- AI coding/review agents were used heavily during planning, docs, and verification (transparently documented in docs/).

Feedback I'd love: DSP synthesis critique (especially making the plucked bandura timbre more convincing without pulling in native C++ libs), Linux/Windows audio backend quirks, and thoughts on adding English UI + Flatpak/F-Droid packaging.
```

---

### 5. Reddit `r/flutterdev` та `r/opensource`

#### А) `r/flutterdev`

**Title:** `I built a pure-Dart polyphonic DSP engine, ID3v2/FLAC artwork extractor, and .lrc lyrics player in Flutter (Kobzar v1.2.0)`

**Body:**
> Hey `r/flutterdev`, I wanted to share the architecture of **Kobzar** (`v1.2.0`), an offline-first Ukrainian music player built on Flutter 3.50 / Dart `^3.14.0`:
> https://github.com/joncarterisaman-source/kobzar-music-player
>
> **Things I avoided pulling extra native packages for (pure Dart):**
> - **DSP synthesizer & EQ (`lib/audio/dsp_engine.dart`):** Renders 44.1 kHz / 16-bit stereo WAV in a background `Isolate` with caching, 3-band biquad EQ + reverb, analytical `magnitudeDbAt` frequency response plotting (`CustomPainter` in `eq_curve_painter.dart`), and peak/RMS/crest telemetry.
> - **Embedded artwork extractor (`lib/audio/artwork_extractor.dart`):** Parses `ID3v2.3 / ID3v2.4 APIC` frames in MP3s and `METADATA_BLOCK_PICTURE` (type 6) in FLACs.
> - **LRC lyrics (`lib/audio/lrc_parser.dart`, `lib/audio/lyrics_service.dart`):** Parses/formats `.lrc`, supports sidecar files, local `shared_preferences` caching, and optional `dart:io HttpClient` lookup against LRCLIB.
> - **Procedural covers (`lib/widgets/procedural_cover.dart`):** 4 deterministic `CustomPainter` cover styles when no artwork is embedded.
>
> **Testing & CI:**
> - 33 tests across `test/` including DSP tests, LRC/artwork parsing tests, and responsive widget tests covering iPhone 11 (`414×896`, Dynamic Type `1.5×`, landscape `896×414`).
> - GitHub Actions builds Linux (`.deb`/`.tar.gz`), Windows (Inno Setup + `.zip`), Android (debug-signed APK), and iOS (unsigned `.ipa`).
>
> Happy to answer questions about doing audio synthesis / binary tag parsing in pure Dart, and I'd welcome code review on `lib/audio/dsp_engine.dart` or `lib/screens/home_screen.dart`.

#### Б) `r/opensource` *(публікувати **ТІЛЬКИ ПІСЛЯ** додавання файлу `LICENSE`!)*

**Title:** `Kobzar v1.2.0 — an offline-first, cross-platform Ukrainian music player with a pure-Dart DSP synth [LICENSE: replace with MIT/GPL-3.0]`

**Body:**
> Hi all — sharing **Kobzar** (`v1.2.0`), an open-source (`[MIT / Apache-2.0 / GPL-3.0 — specify after adding LICENSE]`) Flutter music player focused on offline listening, local file playback (`MP3`/`WAV`/`OGG`/`FLAC`), and built-in synthesis of 6 traditional Ukrainian melodies.
>
> **Source & releases:** https://github.com/joncarterisaman-source/kobzar-music-player
>
> **Highlights:**
> - Pure-Dart DSP engine (`44.1 kHz / 16-bit Stereo WAV`, 3 timbres, `.WAV` export).
> - 3-band biquad EQ with A/B bypass, magnitude response curve, reverb, and signal telemetry.
> - `.lrc` synced lyrics (bundled + local/sidecar + optional LRCLIB search — the only network request).
> - Pure-Dart ID3v2 / FLAC artwork extractor + procedural fallback covers.
> - GitHub Actions builds for Linux (`.deb`/`.tar.gz`), Windows (`.exe`/`.zip`), Android (debug-signed APK), and iOS (unsigned `.ipa`).
>
> **Status:** Early release, Ukrainian UI only for now. Looking for feedback, packaging advice (Flatpak / F-Droid), and contributors interested in DSP or localization.

---

### 6. Картка проєкту для AlternativeTo

> *(Перед поданням додайте `LICENSE`, щоб чесно вказати тип ліцензії `Open Source`! Поки файлу немає, AlternativeTo може відхилити позначку Open Source.)*

- **Name:** Kobzar
- **Official website / Repository:** `https://github.com/joncarterisaman-source/kobzar-music-player`
- **Short tagline (≤ 120 chars):** `Offline-first Ukrainian music player with a pure-Dart DSP synth, biquad EQ, LRC lyrics, and local audio support.`
- **Full description:**
  > Kobzar is a cross-platform, offline-first music player built with Flutter and a custom pure-Dart polyphonic DSP engine. It plays local audio files (MP3, WAV, OGG, FLAC) with embedded artwork extraction (ID3v2 APIC and FLAC METADATA_BLOCK_PICTURE), deterministic procedural fallback covers, a 3-band biquad equalizer with analytical frequency response curve and A/B bypass, reverb, live waveform/spectrum visualizer, and synchronized `.lrc` lyrics (with optional LRCLIB online search). It also includes 6 built-in traditional Ukrainian melodies synthesized on-device at 44.1 kHz / 16-bit stereo WAV across 3 selectable timbres (Bandura, Sopilka, Piano) with `.WAV` export.
- **License:** `[Free / Open Source — specify MIT / Apache-2.0 / GPL-3.0 after adding LICENSE file]`
- **Platforms:** Linux (`.deb` / `.tar.gz`), Windows (installer / portable `.zip`), Android (debug-signed APK), iPhone / iPad (unsigned `.ipa` for sideloading) *(do not list macOS or Web as released until CI/deployment is live)*
- **Categories / Tags:** `Music Player`, `Audio Player`, `Equalizer`, `Lyrics`, `Offline`, `DSP`, `Synthesizer`, `Ukrainian`, `Flutter`, `Open Source`
- **Similar alternatives to suggest (realistic category matches):** Audacious, Strawberry Music Player, VLC Media Player, DeaDBeeF, Auxio / Music Player GO (Android).
- **Important note:** Do not mark "Available on Google Play / App Store / F-Droid" until actually published there.

---

### 7. GitHub Awesome-lists (підготовка Pull Request)

> **Важливо:** більшість Awesome-lists вимагають (1) наявності файлу **`LICENSE`**, (2) англомовного або двомовного опису в `README.md`, (3) реальної цінності/зрілості проєкту (деякі списки мають поріг зірок або віку репозиторію). **Обов’язково прочитайте `CONTRIBUTING.md` кожного списку** перед відкриттям PR.

**Доречні типи списків для перевірки:**
- Списки українського open-source та ПЗ (напр., `awesome-ukraine` / каталоги українських IT-проєктів — перевіряйте правила кожного репозиторію).
- Списки Flutter / Dart-додатків (`awesome-flutter` тощо — особливо якщо є розділ *Open-source Apps* або *Audio/DSP*).
- Списки Linux / open-source музичних плеєрів або DSP-інструментів (зазвичай після додавання `LICENSE`, Flatpak/AppImage або стабільних релізів та англомовного README).

**Шаблон одного рядка для списку:**
```markdown
- [Kobzar](https://github.com/joncarterisaman-source/kobzar-music-player) - Offline-first cross-platform music player in Flutter featuring a pure-Dart polyphonic DSP synth (44.1 kHz WAV, 6 Ukrainian melodies, 3 timbres), 3-band biquad EQ with magnitude response curve, ID3v2/FLAC cover extraction, and `.lrc` synced lyrics. (Linux, Windows, Android, iOS)
```

**Шаблон опису Pull Request:**
```markdown
### Summary
Adds **Kobzar** (`v1.2.0`), a cross-platform offline-first music player built with Flutter and a custom pure-Dart DSP engine.

### Why it fits this list
- Pure-Dart polyphonic synthesis (`44.1 kHz · 16-bit · Stereo WAV` in background `Isolate`) + 3-band biquad EQ with analytical response curve & A/B bypass.
- Local audio playback (`MP3`, `WAV`, `OGG`, `FLAC`) with pure-Dart `ID3v2 APIC` / `FLAC METADATA_BLOCK_PICTURE` artwork extraction and `.lrc` synced lyrics (plus optional LRCLIB lookup).
- Automated GitHub Actions builds for Linux (`.deb`/`.tar.gz`), Windows (`.exe`/`.zip`), Android (`.apk`), and iOS (unsigned `.ipa`).
- License: `[MIT / Apache-2.0 / GPL-3.0 — MUST add LICENSE file before opening PR]`.

### Checklist
- [ ] Verified repository has a valid `LICENSE` file.
- [ ] Followed this list's formatting and alphabetical ordering rules.
- [ ] Checked `CONTRIBUTING.md` requirements (stars, screenshots, English README).
- [ ] Confirmed no duplicate entry exists.
```
