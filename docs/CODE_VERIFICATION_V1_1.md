# Звіт верифікації коду «Кобзар» v1.1.0

**Вердикт:** **GO WITH NOTES**
**Блокери (`BLOCKER`):** 0 · **Важливі (`MAJOR`):** 3 · **Дрібні (`MINOR`):** 12
**Автоперевірки:**
- `flutter analyze` — **PASS** (`No issues found!`, 10.9 с)
- `flutter test` — **PASS** (`All tests passed!`, 30/30 тестів)
- Код у `lib/` і `test/` під час аудиту **не змінювався**.

---

## 1. Підсумок за модулями

| Область | Статус | Коротко |
|---|---|---|
| `lib/audio/artwork_extractor.dart` | **PASS** (з minor) | Межі масивів захищені, `RangeError` не виявлено, ліміт сканування 4 МБ (`kMaxArtworkScanBytes`) і ліміт картинки 3.6 MB (`kMaxExtractedArtworkBytes`) дотримані, `RandomAccessFile` закривається у `finally`. |
| `lib/audio/lrc_parser.dart` | **PASS** (з minor) | Підтримуються `[mm:ss]`, `.xx/.xxx`, multi-timestamp, `[ti:]/[ar:]/[al:]/[offset:]`, clamping `[0, 86400000]`, fallback на plain `.txt`. |
| `lib/audio/lyrics_service.dart` | **PASS** (з minor) | `Uri.https('lrclib.net', '/api/search', {'q': trimmed})` коректно кодує кирилицю та спецсимволи; `HttpClient.close(force: true)` у `finally`; таймаут 8 с на етапах; обробка офлайн/HTTP/JSON помилок українською. |
| `lib/audio/dsp_engine.dart` | **PASS** (з minor) | RBJ формули точні, `magnitudeDbAt` і `eqMagnitudeResponseDb` математично узгоджені, `bypassEq` повністю відновлює 0 дБ і в графіку, і в синтезі (через `effective*Db`), `peakDbfs`/`rmsDbfs`/`crestFactorDb`/`headroomDb` захищені від `NaN`/`Infinity`, `renderTimbrePreviewWav` формує валідний RIFF/WAVE 44.1 kHz 16-bit Stereo без кліпінгу (`peak <= 0.92`). |
| `lib/widgets/procedural_cover.dart` | **PASS** (з minor) | Детермінований FNV-подібний seed (`& 0x7FFFFFFF`), безпечний fallback-ланцюжок (`file -> asset -> memory -> procedural`) з `errorBuilder`, `RepaintBoundary` присутній, вироджені розміри `0x0` не призводять до нескінченного циклу. |
| `lib/widgets/eq_curve_painter.dart` | **PASS** (з minor) | Точна логарифмічна АЧХ з тими самими RBJ-коефіцієнтами, коректне відображення `bypassEq` (ghost-крива + 0 дБ), `Semantics`, `RepaintBoundary`, захист `plotW/plotH >= 10`. |
| `lib/audio/player_controller.dart` | **GO WITH NOTES** | `dispose()` коректно скасовує таймери/підписки, інкрементує generation tokens і видаляє тимчасові WAV. Виявлено 3 async race-condition (`MAJOR`) у preview, обкладинках і імпорті `.lrc`. |
| `android/app/src/main/AndroidManifest.xml` | **PASS** | `<uses-permission android:name="android.permission.INTERNET"/>` додано; `READ_MEDIA_AUDIO` та `READ_EXTERNAL_STORAGE (maxSdkVersion="32")` збережено; cleartext traffic не вмикався (LRCLIB іде через HTTPS). |

---

## 2. Знахідки `MAJOR` (рекомендовано виправити в найближчому патчі)

### [MAJOR-1] Неповні guard-перевірки в `playTimbrePreview()` після `await`
- **Файл:** [player_controller.dart](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L469-L479)
- **Доказ:** Перевірки `if (_disposed || gen != _previewGeneration) return;` стоять після `Isolate.run` (рядок 457) та `getTemporaryDirectory()` (рядок 466), але **відсутні** після `await File(previewPath).writeAsBytes(...)` (469), `await _previewPlayer!.stop()` (474) і `await _previewPlayer!.setVolume(...)` (478).
- **Ризик:** При швидкому перемиканні тембрів або `dispose()` під час запису файлу старий виклик додає `previewPath` у `_ownedTempWavPaths` вже після очищення в `dispose()` (витік тимчасового WAV) і звертається до застарілого/disposed `_previewPlayer`.
- **Рекомендація:** Повторити перевірку `if (_disposed || gen != _previewGeneration)` після `writeAsBytes` (з видаленням щойно створеного файлу), а також після `stop()` і `setVolume()`.

### [MAJOR-2] Застарілий індекс `idx` після `await` у `pickCustomCoverForTrack()` і `resetTrackCover()`
- **Файл:** [player_controller.dart](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L939-L991)
- **Доказ:**
  - У `pickCustomCoverForTrack` (рядок 940) `idx` обчислюється до `await FilePicker.pickFiles(...)` (рядок 943), після чого без повторного пошуку за `trackId` і без `if (_disposed) return;` виконується `_tracks[idx] = ...` (рядок 951).
  - Аналогічно у `resetTrackCover` (рядок 977) `idx` використовується після `await extractEmbeddedArtwork(...)` (рядок 981).
- **Ризик:** Якщо список треків змінився під час діалогу вибору файлу чи читання обкладинки (наприклад, видалено попередній локальний трек), оновиться **інший** трек або виникне `RangeError`.
- **Рекомендація:** Після `await` перевіряти `if (_disposed) return;` та повторно знаходити `final currentIdx = _tracks.indexWhere((t) => t.id == trackId); if (currentIdx < 0) return;`.

### [MAJOR-3] `importLyricsFile()` не фіксує цільовий `trackId` до `await`
- **Файл:** [player_controller.dart](file:///home/antigravity/kobzar_app/lib/audio/player_controller.dart#L1032-L1061)
- **Доказ:** `importLyricsFile` робить `await FilePicker.pickFiles(...)` (1034) і `await _lyricsService.readLyricsFile(path)` (1043), а потім пише текст і кеш у поточний `_tracks[_currentIndex]` (1045, 1050) без перевірки `_disposed` та без збереженого `targetTrackId`.
- **Ризик:** Якщо користувач перемкне трек під час вибору `.lrc` файлу, текст застосується й закешується для неправильного треку. (У `applyOnlineLyrics` мутація та читання ID синхронні до `await saveToCache`, тому там підміна не відбудеться, але після `saveToCache` теж варто додати `if (_disposed) return;`. Також у [home_screen.dart](file:///home/antigravity/kobzar_app/lib/screens/home_screen.dart#L3182) пошук LRCLIB не має generation counter для відсікання старіших відповідей.)
- **Рекомендація:** Фіксувати `final targetId = currentTrack.id;` перед `await`, а після `await` перевіряти `_disposed` і резолвити індекс за `targetId`.

---

## 3. Знахідки `MINOR`

1. **`artwork_extractor.dart:208-210` (ID3v2.3 `tagUnsync`):** Для ID3v2.3 з прапорцем `tagUnsync` (`flags & 0x80`) unsynchronization знімається лише з payload `APIC`, не з заголовків попередніх фреймів. Виходу за межі немає, але рідкісні старі MP3 із `0xFF 0x00` у заголовках/попередніх фреймах можуть повернути `null`.
2. **`artwork_extractor.dart:259, 347` (подвійна копія):** `Uint8List.fromList(data.sublist(cursor))` робить дві копії, причому в `_parseApicPayload` — до перевірки `kMaxExtractedArtworkBytes`. Краще перевірити довжину й сигнатуру через `Uint8List.sublistView(...)` і копіювати один раз. (Також у коментарі до `3600000` вказано `3.5 МБ`, фактично ~3.43 MiB.)
3. **`lrc_parser.dart:83` (UTF-8 BOM):** Не обрізається `\uFEFF` на початку рядка. Якщо `.lrc` збережено в Notepad з BOM, перший рядок (`[ti:...]` або `[00:01.00]...`) не розпізнається.
4. **`lrc_parser.dart:71, 171` (edge cases LRC):** Регулярний вираз пропускає секунди `>= 60` (напр. `[01:99.00]`) і не матчить 4+ дробові цифри; файл лише з порожніми таймкодами повертає `isSynced: true, lines: []` (безпечно завдяки `hasSyncedLyrics => syncedLyrics.isNotEmpty`).
5. **`lrc_parser.dart:19, 186`:** `LyricLine.fromJson` викликає `.round()` без `.isFinite`; `adjusted.sort` не гарантує збереження порядку для однакових таймкодів (після clamping до `0 ms`).
6. **`lyrics_service.dart:138, 162, 255` (ліміти/кодування/таймаут):** Відсутній ліміт розміру локального `.lrc/.txt` та тіла HTTP-відповіді LRCLIB; Windows-1251 файли відхиляються (очікується UTF-8, про що чесно сказано у винятку); три послідовні `.timeout(8s)` можуть дати сумарне очікування до ~24–32 с.
7. **`lyrics_service.dart:53`:** `LrcLibSearchResult.fromJson` викликає `rawId.toInt()` без `.isFinite` (перехоплюється `catch (_)` у `searchOnline`).
8. **`dsp_engine.dart:59-62, 268-274, 279-313, 578`:** У `BiquadFilter.process` при `!y.isFinite` не скидаються `_z1`/`_z2`; `SynthRequest.cacheKey` не включає `tailSeconds`; `eqMagnitudeResponseDb` не перевіряє `sampleRate <= 12000`; `tailSeconds` у `synthesizeMelody` не санітизується (у поточній інтеграції використовується безпечне значення за замовчуванням `1.6`).
9. **`procedural_cover.dart:31, 98, 77-140`:** `borderRadius - 0.8` без `math.max(0.0, ...)`; `Image.file`/`Image.memory` не передають `cacheWidth`/`cacheHeight` для мініатюр; `extractCoverMonogram` підтримує лише українську кирилицю та латиницю (`ё`/`ъ`/`ы`/`э` відкидаються).
10. **`eq_curve_painter.dart:294, 359`:** `labelOffsetY.clamp(plotRect.top, plotRect.bottom - 14)` може кинути `ArgumentError`, якщо `plotH < 14` (при стандартній висоті `148` запас достатній); `KobzarColors` не перевизначає `operator ==`, що може викликати зайвий repaint при зміні `ThemeData`.
11. **`player_controller.dart:863`:** `id = 'local_${path.hashCode}'` не гарантує стабільність між запусками Dart VM — кеш LRCLIB для локальних файлів може не відновлюватися після перезапуску.
12. **`player_controller.dart:478, 1155-1163`:** `_setStatus()` не перевіряє `_disposed` перед створенням `Timer(6s)`; `playTimbrePreview` використовує `_volume.clamp(0.15, 1.0)`, тому прев'ю звучить навіть у стані Mute (`_volume == 0.0`).

---

## 4. Висновок

**GO WITH NOTES:** Реліз **«Кобзар» v1.1.0** стабільний, математика DSP/EQ/WAV і парсинг обкладинок/LRC безпечні, мережевий шар коректно ізолює помилки та звільняє `HttpClient`, маніфест Android містить `INTERNET`, аналізатор і всі 30 тестів зелені. Три знайдені `MAJOR`-нюанси стосуються виключно рідкісних async race-condition у `player_controller.dart` — їх доцільно закрити у швидкому патчі (v1.1.1).
