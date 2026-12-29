# SEO та план поширення на 4 тижні — «Кобзар»

Цей план побудовано на чесній органічній дистрибуції без накруток, спаму й інвазивної телеметрії в самому застосунку.

---

## 0. Передумови (Блокер-лист до запуску просування)

Перед тим як публікувати посилання у спільнотах чи подавати PR у каталоги, закрийте ці пункти:

- [ ] **Додати файл `LICENSE` у корінь репозиторію.** Зараз (`d46cf0b`) його немає — це блокує позначку *Open Source* на AlternativeTo, PR у Awesome-lists, F-Droid, Flathub і серйозне сприйняття на HN / Reddit.
- [ ] **Усунути дрібні розбіжності в документації:**
  - У `USER_GUIDE_UK.md` приклади команд Linux/Android ще містять `1.0.0` замість `1.2.0`.
  - У `README.md` перевірити й синхронізувати BPM / музичний розмір 6 мелодій із фактичним `lib/audio/melodies.dart` (напр., *Щедрик*: `138 BPM`, *Ніч яка місячна*: `84 BPM`, *Розпрягайте…*: `118 BPM`).
  - Додати в `README.md` короткий англомовний блок *«About (English)»* для міжнародних майданчиків (HN, `r/flutterdev`, AlternativeTo, GitHub search).
  - У `README.md` честно зазначити статус `macos/` (каркас) і `web/` (PWA-конфіг без CI-деплою).
- [ ] **Перевірити ліцензії та атрибуцію асетів** у `assets/covers/*.jpg` (і зафіксувати їх у `NOTICE` або `ASSETS_LICENSE.md`) перед поданням у F-Droid / Flathub / Free Software Directory.
- [ ] **Підготувати візуальні докази:** 2 Desktop-скриншоти (темна + світла тема), 2–3 мобільні скриншоти (iPhone 11 / Android), коротке GIF або MP4-демо зі звуком (`15–30 с`), прикріплені у `README.md` та релізі.
- [ ] **Вирішити долю локальних змін (`macos/`, `.metadata`, `pubspec.lock`):** або довести `macos/` до стабільного стану й закомітити + додати job у CI, або тримати окремою гілкою.

---

## 1. GitHub Repository SEO

### Короткий опис (GitHub → *About*, ≤ 350 символів)
> `Offline-first Ukrainian music player in Flutter with a pure-Dart polyphonic DSP synth (44.1 kHz WAV, 6 melodies, 3 timbres), 3-band biquad EQ, ID3v2/FLAC cover art & .lrc lyrics. | Офлайн-first український музичний плеєр (Linux, Windows, Android, iOS).`

### Рекомендовані `Topics` (до 20 тегів)
```text
flutter dart music-player audio-player dsp synthesizer ukrainian ukraine
offline-first equalizer biquad-filter wav lrc lyrics id3v2 flac
linux android windows ios
```
*(Порада: додайте `open-source` і `cross-platform` після появи файлу `LICENSE`.)*

### Чесні бейджі для `README.md`
Використовуйте **лише** ті бейджі, що відображають реальний стан репозиторію (без вигаданих рейтингів чи «10k downloads»):

```markdown
[![Build Kobzar](https://github.com/joncarterisaman-source/kobzar-music-player/actions/workflows/build.yml/badge.svg)](https://github.com/joncarterisaman-source/kobzar-music-player/actions/workflows/build.yml)
[![Latest Release](https://img.shields.io/github/v/release/joncarterisaman-source/kobzar-music-player)](https://github.com/joncarterisaman-source/kobzar-music-player/releases)
[![Release Downloads](https://img.shields.io/github/downloads/joncarterisaman-source/kobzar-music-player/total)](https://github.com/joncarterisaman-source/kobzar-music-player/releases)
![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter&logoColor=white)
![Platforms](https://img.shields.io/badge/platforms-Linux%20%7C%20Windows%20%7C%20Android%20%7C%20iOS-informational)
```
*(Бейдж ліцензії додайте **лише після** коміту файлу `LICENSE`:)*
```markdown
[![License](https://img.shields.io/github/license/joncarterisaman-source/kobzar-music-player)](LICENSE)
```

### Social Preview на GitHub
- Завантажте в **Settings → Social preview** зображення **`1280×640 px`** (фон `#0B0F19`, іконка `assets/icon/kobzar_icon.png`, назва «Кобзар», 1 реальний скриншот плеєра, короткий підпис `Flutter · pure-Dart DSP · Offline-first`). Саме ця картка з’являтиметься у Telegram, X, Threads, Reddit і Discord.

---

## 2. Web / Open Graph / SEO (для `web/index.html` або GitHub Pages)

У поточному `web/index.html` вже є базовий `<title>`, `<meta name="description">`, `viewport-fit=cover`, `apple-mobile-web-app-*` і `manifest.json`. Чого бракує для коректного відображення посилань у соцмережах і пошуку:

1. Додати **`lang="uk"`** до тегу `<html>`.
2. Додати **`<meta name="theme-color" content="#0B0F19">`** (узгоджено з `web/manifest.json`).
3. Додати **Open Graph** і **Twitter Card** метатеги (після публікації реального прев’ю `og-preview.png` розміром `1200×630 px` за публічним URL):

```html
<meta property="og:type" content="website">
<meta property="og:locale" content="uk_UA">
<meta property="og:title" content="Кобзар — Український музичний плеєр">
<meta property="og:description" content="Офлайн-first музичний плеєр на Flutter із pure-Dart DSP-синтезатором (6 українських мелодій, 3 тембри), 3-смуговим еквалайзером, .lrc-текстами та підтримкою MP3/WAV/OGG/FLAC.">
<meta property="og:url" content="https://<ваш-домен-або-github-pages>/">
<meta property="og:image" content="https://<ваш-домен-або-github-pages>/og-preview.png">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">

<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="Кобзар — Український музичний плеєр">
<meta name="twitter:description" content="Кросплатформний український плеєр із pure-Dart DSP-рушієм, еквалайзером і синхронізованими текстами.">
<meta name="twitter:image" content="https://<ваш-домен-або-github-pages>/og-preview.png">
```

4. Для майбутнього лендингу (напр., GitHub Pages із `docs/` або окремої гілки `gh-pages`) можна додати **JSON-LD** `SoftwareApplication` — **БЕЗ** вигаданого `aggregateRating` чи фальшивих `review`!

```html
<script type="application/ld+json">
{
  "@context": "https://schema.org",
  "@type": "SoftwareApplication",
  "name": "Кобзар",
  "alternateName": "Kobzar",
  "applicationCategory": "MultimediaApplication",
  "operatingSystem": "Linux, Windows, Android, iOS",
  "softwareVersion": "1.2.0",
  "inLanguage": "uk",
  "url": "https://github.com/joncarterisaman-source/kobzar-music-player",
  "codeRepository": "https://github.com/joncarterisaman-source/kobzar-music-player",
  "offers": {
    "@type": "Offer",
    "price": "0",
    "priceCurrency": "UAH"
  }
}
</script>
```
*(Поле `"license"` додайте після появи файлу `LICENSE`.)*

---

## 3. Каталоги та канали дистрибуції

| Канал / каталог | Пріоритет | Що потрібно перед поданням | Чесні нотатки |
|---|---|---|---|
| **GitHub Releases** | Високий | Уже налаштовано (`build.yml`) | Додати реальні скриншоти й посилання на `SHA256SUMS.txt` |
| **AlternativeTo** | Середній | `LICENSE`, скриншоти, чесний опис | Не вказувати Google Play / App Store, поки їх немає |
| **GitHub Awesome-lists** | Середній | `LICENSE`, англ. блок у `README.md`, звірка з `CONTRIBUTING.md` | Відкривати PR лише туди, де проєкт дійсно відповідає критеріям |
| **Flathub (Linux)** | Середній (після v1.2+) | `LICENSE`, ліцензії асетів, Flatpak-маніфест, AppStream metadata | Дуже підвищує довіру серед Linux-користувачів |
| **F-Droid (Android)** | Середній (після v1.2+) | Вільна `LICENSE`, перевірка всіх залежностей і `assets/covers/*`, відтворювана збірка, без debug-підпису | Незалежний каталог замість Google Play |
| **WinGet (Windows)** | Низький/середній | Стабільний `Kobzar-Setup-*.exe` + `SHA256` у GitHub Release | Полегшує встановлення на Windows 10/11 |
| **AUR (Arch Linux)** | Низький/середній | `LICENSE`, стабільний `tar.gz` / збірка з вихідного коду | Зручно для спільноти Arch / Manjaro |
| **Itch.io** | Опціонально | Сторінка зі скриншотами, архівами Linux/Windows | Корисно як додаткова дзеркальна вітрина |
| **Вікідані / Вікіпедія** | Довгостроково | **Незалежні авторитетні джерела** (див. `WIKIPEDIA_DRAFT_AND_POLICY_GUIDE_UK.md`) | Не поспішати до появи оглядів у незалежних медіа |

---

## 4. Покроковий план запуску (4 тижні)

### Тиждень 1 — Підготовка фундаменту та якості
- Додати файл **`LICENSE`** у корінь репозиторію + перевірити права на `assets/covers/*.jpg`.
- Актуалізувати `README.md` (додати скриншоти, бейджі, короткий англомовний опис, виправити BPM/розміри під `melodies.dart`) і `USER_GUIDE_UK.md` (`1.2.0` замість `1.0.0`).
- Налаштувати **GitHub About**, **Topics** і **Social Preview (`1280×640`)**.
- Додати шаблони GitHub Issues (Bug report / Feature request / Melodies suggestion) і короткий `CONTRIBUTING.md`.
- Записати 1 коротке аудіо/відео-демо (`15–30 с`) роботи тембрів і EQ.
- *(За можливості)* Налаштувати підпис release APK для Android і визначити статус `macos/`.

### Тиждень 2 — Локальна українська спільнота
- **День 1–2:** Опублікувати допис на **DOU.ua** («Пет-проєкти») з посиланням на GitHub Releases і демо.
- **День 3–4:** Запропонувати коротку/середню чернетку у 2–3 профільні **Telegram-канали** (Flutter/Linux/українське ПЗ) — індивідуально, без масової розсилки!
- **День 5:** Опублікувати допис у **`r/ukraine_dev`** (технічний фокус) та, перевіривши правила, в **`r/Ukrainian`** (культурно-мовний фокус і питання про наступні народні мелодії).
- **День 6–7:** Оперативно відповідати на коментарі, фіксувати баги в GitHub Issues (особливо GStreamer на Linux, Windows installer, Android встановлення та якість синтезу).

### Тиждень 3 — Міжнародні технічні спільноти та каталоги
- *(Якщо є англійський розділ у `README.md`, `LICENSE` та відео/демо)*:
  - Підготувати **`r/flutterdev`** пост із розбором pure-Dart DSP, `ID3v2 APIC` / `FLAC PICTURE` і `eq_curve_painter.dart`.
  - Подати картку на **AlternativeTo**.
  - Вибрати 1–2 релевантні **GitHub Awesome-lists**, перевірити їхні правила й відкрити акуратні PR.
  - За готовності відео-демо й відповідей на перші тижневі баги — один спокійний пост **`Show HN`** або **`r/linux`** (не в один день, а з інтервалом у кілька днів).
  - Розпочати підготовку маніфесту **Flathub** або **WinGet**.

### Тиждень 4 — Обробка фідбеку, реліз та чесний підсумок
- Зібрати реальні баги/пропозиції з Issues і коментарів; відсортувати у milestone **`v1.2.1`** або **`v1.3.0`** (напр., покращення тембру бандури, англійська локалізація, production keystore, нові мелодії у суспільному надбанні).
- Випустити патч-реліз із подякою реальним контриб’юторам і тестувальникам (за їхньою згодою).
- Оновити **прес-кіт** (`PRESS_KIT_UK.md`) реальними посиланнями та реальною статистикою GitHub Releases (якщо вона вже є).
- Зберегти у папку моніторингу будь-які **незалежні** згадки/огляди (на майбутнє для `WIKIPEDIA_DRAFT_AND_POLICY_GUIDE_UK.md`).

---

## 5. Зворотний зв’язок та чесний облік метрик

Оскільки «Кобзар» позиціонується як **офлайн-first**, **НЕ додавайте** в сам застосунок приховану аналітику, трекери чи збір персональних даних. Спирайтеся лише на прозорі зовнішні метрики:

### Які метрики відстежувати (щотижня)

| Метрика | Де брати | Тиждень 1 | Тиждень 2 | Тиждень 3 | Тиждень 4 |
|---|---|---|---|---|---|
| Перегляди репозиторію / унікальні відвідувачі | GitHub → *Insights → Traffic* (14 днів) | | | | |
| Клони / джерела реферальних переходів | GitHub → *Insights → Traffic* | | | | |
| Завантаження артефактів релізу (`.deb`, `.apk`, `.exe`, `.ipa`) | GitHub Releases API / `img.shields.io` | | | | |
| Реальні GitHub Issues (баги / ідеї) | GitHub → *Issues* | | | | |
| Нові PR / контриб’ютори | GitHub → *Pull requests* | | | | |
| Зовнішні незалежні огляди / статті | Пошук / сповіщення (посилання + архів) | | | | |
| Зірки / форки (вторинний сигнал, не самоціль) | GitHub | | | | |

### Корисні шаблони GitHub Issues (рекомендується додати у `.github/ISSUE_TEMPLATE/`)
1. **Баг-репорт** — ОС та версія (`Linux` / `Android` / `Windows` / `iOS`), версія «Кобзаря», спосіб встановлення (`.deb`, `.tar.gz`, `.apk`, `.exe`, `.ipa`), кроки відтворення, поведінка аудіо (`GStreamer` / `AVAudioSession` / локальний файл).
2. **Пропозиція мелодії** — назва, автор/походження, **підтвердження статусу суспільного надбання** (без порушення авторського права!), посилання на ноти/джерело.
3. **Фідбек по звуку та DSP** — тембр, пресет EQ, тип навушників/колонок, опис артефакту (кліпінг, гучність, баланс).
