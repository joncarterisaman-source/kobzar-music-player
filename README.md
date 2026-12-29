# Кобзар — Український музичний плеєр

**[🌐 Офіційний сайт (Завантажити)](https://joncarterisaman-source.github.io/kobzar-music-player/)** · **[▶ Слухати в браузері (Web / PWA)](https://joncarterisaman-source.github.io/kobzar-music-player/play/)** · **[📦 Релізи GitHub](https://github.com/joncarterisaman-source/kobzar-music-player/releases)**

Кросплатформний музичний плеєр на базі **Flutter** із вбудованим pure-Dart поліфонічним DSP-рушієм (`44.1 kHz · 16-bit · Stereo WAV`), живим візуалізатором, 3-смуговим еквалайзером із кривою АЧХ, реверберацією, синхронізованими текстами (`.LRC` + LRCLIB) та підтримкою власних аудіофайлів (`MP3`, `WAV`, `OGG`, `FLAC`, `M4A`).

## Можливості

- **6 вбудованих українських мелодій** (власний синтез у реальні 16-бітні стерео PCM-файли):
  1. *Щедрик* — Микола Леонтович (1916) · Колядка · 3/4 · 168 BPM
  2. *Ой у лузі червона калина* — Степан Чарнецький / Народна · 4/4 · 108 BPM
  3. *Ніч яка місячна* — Микола Лисенко / М. Старицький · Романс · 3/4 · 92 BPM
  4. *Їхав козак за Дунай* — Семен Климовський · Народна · 2/4 · 100 BPM
  5. *Ти ж мене підманула* — Українська народна пісня · 4/4 · 126 BPM
  6. *Розпрягайте, хлопці, коней* — Українська народна пісня · 4/4 · 120 BPM
- **3 тембри інструментів:** *Бандура*, *Сопілка*, *Фортепіано*.
- **3-смуговий biquad еквалайзер** (`Баси · 120 Гц`, `Середина · 1 кГц`, `Високі · 6 кГц`, діапазон `-12…+12 дБ`) + 5 пресетів (*Плоский*, *Бандура*, *Глибокий бас*, *Вокал*, *Акустика*) + **Реверберація / Луна** (`0–100%`).
- **Локальні файли:** імпорт власних `MP3`, `WAV`, `OGG`, `FLAC` через системний провідник.
- **Експорт `.WAV`:** збереження будь-якої вбудованої мелодії з обраним тембром, EQ і реверберацією у `44.1 kHz · 16-bit · Stereo WAV`.
- **Адаптивний дизайн (WCAG AA):** теми **«Карпатська ніч»** (темна) та **«Лляний папір»** (світла), окремий двоколонковий макет для Desktop (Linux/Windows) та ергономічна нижня навігація з міні-плеєром для Android.
- **Збереження стану:** улюблені треки, тема, тембр, EQ, гучність і реверберація зберігаються локально.
- **Гарячі клавіші (Desktop):** `Space` (пауза), `M` (звук), `←/→` (±5 с), `Ctrl+O` (додати файл), `Ctrl+F` (пошук), `Ctrl+1/2/3` (вкладки), `S` (перемішування), `R` (повтор), `L` (улюблене).

## Чесна матриця платформ

| Платформа | Артефакт | Статус у поточній збірці |
|---|---|---|
| **iPhone / iPad (iOS 15+, iPhone 11)** | `kobzar-1.2.0-ios-unsigned.ipa` | Збирається на `macos-latest` у GitHub Actions (непідписаний IPA → Sideloadly / AltStore / Xcode) |
| **Linux (x86_64)** | `kobzar_1.2.0_amd64.deb` + `kobzar-1.2.0-linux-x64.tar.gz` | Нативно зібрано (`GTK 3` + `GStreamer`) |
| **Android (ARM/x64)** | `kobzar-1.2.0-android.apk` | Нативно зібрано (Android SDK 35/36, OpenJDK 21, debug-підпис v2) |
| **Windows (x64)** | `Kobzar-Setup-1.2.0.exe` + `kobzar-1.2.0-windows-x64.zip` | Автоматично збирається у GitHub Actions (`windows-latest` + Inno Setup) |

Детальні покрокові інструкції встановлення для всіх 3 ОС дивіться у [USER_GUIDE_UK.md](USER_GUIDE_UK.md).

## Команда розробки (агентна команда проєкту)

| Роль | Артефакт / Внесок |
|---|---|
| Менеджер проєкту | [docs/PROJECT_PLAN.md](docs/PROJECT_PLAN.md) |
| Дизайнер UI/UX | [docs/DESIGN_SPEC.md](docs/DESIGN_SPEC.md) |
| Критик дизайну | [docs/DESIGN_CRITIQUE.md](docs/DESIGN_CRITIQUE.md) |
| Розробник (Flutter/DSP) | `lib/`, `test/`, `pubspec.yaml` |
| Верифікатор коду | [docs/CODE_VERIFICATION.md](docs/CODE_VERIFICATION.md) |
| Спеціаліст з підготовки для користувачів | `README.md`, `USER_GUIDE_UK.md`, `CHANGELOG.md`, `packaging/`, `.github/workflows/build.yml` |
| 3 користувачі-тестувальники | [docs/USER_FEEDBACK.md](docs/USER_FEEDBACK.md) (Олена / Linux, Максим / Android, Пані Галина / Windows) |
| Загальний верифікатор | [docs/FINAL_VERIFICATION.md](docs/FINAL_VERIFICATION.md) |

## Швидкий старт для розробників

```bash
flutter pub get
flutter analyze
flutter test

# Linux (потрібні libgtk-3-dev, libgstreamer1.0-dev, libgstreamer-plugins-base1.0-dev)
flutter build linux --release
./packaging/build_deb.sh

# Android (потрібні Android SDK + Java 21)
flutter build apk --release

# Windows (виконувати на Windows 10/11)
flutter build windows --release
```

## Структура проєкту

```text
kobzar_app/
├── assets/
│   ├── covers/          # Обкладинки (night.jpg, kalyna.jpg, steppe.jpg)
│   └── icon/            # Іконка додатку (kobzar_icon.png)
├── lib/
│   ├── audio/           # Мелодії, pure-Dart DSP-рушій, контролер плеєра
│   ├── models/          # Моделі треків, тембрів, EQ та налаштувань
│   ├── screens/         # Адаптивні екрани Desktop та Android
│   ├── theme/           # Теми «Карпатська ніч» і «Лляний папір»
│   ├── widgets/         # Візуалізатор, рядок треку та спільні компоненти
│   └── main.dart
├── packaging/           # kobzar.desktop, build_deb.sh, kobzar.iss (Inno Setup)
├── .github/workflows/   # CI/CD для Linux, Android і Windows
├── android/ linux/ windows/ web/
├── test/                # Модульні DSP-тести та адаптивні widget-тести
├── docs/                # План, дизайн-спека, критика, звіти QA і відгуки
├── README.md
├── USER_GUIDE_UK.md
└── CHANGELOG.md
```
