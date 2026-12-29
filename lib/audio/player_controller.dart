import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:material_ui/material_ui.dart' hide RepeatMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/track.dart';
import 'artwork_extractor.dart';
import 'dsp_engine.dart';
import 'lrc_parser.dart';
import 'lyrics_service.dart';
import 'melodies.dart';
import 'platform_io.dart';

const String _kPrefThemeDark = 'kobzar_theme_dark';
const String _kPrefTimbre = 'kobzar_timbre';
const String _kPrefLowDb = 'kobzar_eq_low';
const String _kPrefMidDb = 'kobzar_eq_mid';
const String _kPrefHighDb = 'kobzar_eq_high';
const String _kPrefReverb = 'kobzar_reverb_mix';
const String _kPrefVolume = 'kobzar_volume';
const String _kPrefFavorites = 'kobzar_favorites';
const String _kPrefVisualizerMode = 'kobzar_visualizer_mode';

/// Центральний контролер стану плеєра «Кобзар».
class PlayerController extends ChangeNotifier {
  PlayerController({
    this.enableAudioBackend = true,
    LyricsService? lyricsService,
  }) : _lyricsService = lyricsService ?? LyricsService() {
    _tracks = List<KobzarTrack>.from(kBuiltinTracks);
    if (enableAudioBackend) {
      _player = AudioPlayer();
      _previewPlayer = AudioPlayer();
      _setupPlayerListeners();
    }
  }

  final bool enableAudioBackend;
  final LyricsService _lyricsService;
  AudioPlayer? _player;
  AudioPlayer? _previewPlayer;
  SharedPreferences? _prefs;

  final List<StreamSubscription<dynamic>> _subscriptions =
      <StreamSubscription<dynamic>>[];
  final Map<String, SynthResult> _synthCache = <String, SynthResult>{};
  final math.Random _rng = math.Random();

  List<KobzarTrack> _tracks = <KobzarTrack>[];
  List<KobzarTrack> get tracks => List<KobzarTrack>.unmodifiable(_tracks);

  int _currentIndex = 0;
  int get currentIndex => _currentIndex;
  KobzarTrack get currentTrack => _tracks[_currentIndex];

  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;

  bool _isSynthesizing = false;
  bool get isSynthesizing => _isSynthesizing;

  bool _isExporting = false;
  bool get isExporting => _isExporting;

  Duration _position = Duration.zero;
  Duration get position => _position;

  Duration _duration = kBuiltinTracks.first.duration;
  Duration get duration => _duration;

  double _volume = 0.80;
  double get volume => _volume;
  double _volumeBeforeMute = 0.80;
  bool get isMuted => _volume <= 0.001;

  bool _shuffleEnabled = false;
  bool get shuffleEnabled => _shuffleEnabled;

  RepeatMode _repeatMode = RepeatMode.all;
  RepeatMode get repeatMode => _repeatMode;

  bool _isDarkTheme = true;
  bool get isDarkTheme => _isDarkTheme;
  ThemeMode get themeMode => _isDarkTheme ? ThemeMode.dark : ThemeMode.light;
  final ValueNotifier<ThemeMode> themeModeNotifier =
      ValueNotifier<ThemeMode>(ThemeMode.dark);

  TimbreType _timbre = TimbreType.bandura;
  TimbreType get timbre => _timbre;

  EqSettings _eq = const EqSettings();
  EqSettings get eq => _eq;

  VisualizerMode _visualizerMode = VisualizerMode.both;
  VisualizerMode get visualizerMode => _visualizerMode;

  final Set<String> _favorites = <String>{};
  Set<String> get favorites => Set<String>.unmodifiable(_favorites);
  bool isFavorite(String trackId) => _favorites.contains(trackId);

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  LibraryFilter _filter = LibraryFilter.all;
  LibraryFilter get filter => _filter;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String? _statusMessage;
  String? get statusMessage => _statusMessage;

  String? _lastTimbreChangeLabel;
  String? get lastTimbreChangeLabel => _lastTimbreChangeLabel;

  bool _isPreviewingTimbre = false;
  bool get isPreviewingTimbre => _isPreviewingTimbre;

  SynthResult? _currentSynth;
  SynthResult? get currentSynth => _currentSynth;

  String? _activeTempWavPath;
  String? _activePreviewWavPath;
  final Set<String> _ownedTempWavPaths = <String>{};
  int _synthGeneration = 0;
  int _previewGeneration = 0;
  Timer? _eqDebounceTimer;
  Timer? _statusClearTimer;
  Timer? _timbreBadgeTimer;
  bool _disposed = false;
  bool _initialized = false;
  bool get initialized => _initialized;

  /// Відфільтрований список треків з урахуванням пошуку та активного фільтра.
  List<KobzarTrack> get filteredTracks {
    final q = _searchQuery.trim().toLowerCase();
    return _tracks.where((track) {
      switch (_filter) {
        case LibraryFilter.all:
          break;
        case LibraryFilter.favorites:
          if (!_favorites.contains(track.id)) return false;
        case LibraryFilter.builtin:
          if (!track.isBuiltin) return false;
        case LibraryFilter.local:
          if (track.isBuiltin) return false;
      }
      if (q.isEmpty) return true;
      final inTitle = track.title.toLowerCase().contains(q);
      final inArtist = track.artist.toLowerCase().contains(q);
      final inAlbum = track.album.toLowerCase().contains(q);
      final inLyrics = track.lyrics.any((line) => line.toLowerCase().contains(q));
      return inTitle || inArtist || inAlbum || inLyrics;
    }).toList();
  }

  /// Індекс активного рядка тексту пісні (синхронізовано з позицією відтворення).
  ///
  /// Якщо трек має [KobzarTrack.syncedLyrics], повертає індекс у списку `syncedLyrics`;
  /// інакше обчислює пропорційний індекс у звичайному `lyrics`.
  int get activeLyricIndex {
    final track = currentTrack;
    final posMs = _position.inMilliseconds;

    if (track.hasSyncedLyrics) {
      final synced = track.syncedLyrics;
      var active = 0;
      for (var i = 0; i < synced.length; i++) {
        if (synced[i].timestamp.inMilliseconds <= posMs + 120) {
          active = i;
        } else {
          break;
        }
      }
      return active;
    }

    final lines = track.lyrics;
    if (lines.isEmpty || _duration.inMilliseconds <= 0) {
      return -1;
    }
    final nonEmptyIndices = <int>[];
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].trim().isNotEmpty) {
        nonEmptyIndices.add(i);
      }
    }
    if (nonEmptyIndices.isEmpty) return -1;
    final progress = (posMs / _duration.inMilliseconds).clamp(0.0, 0.9999);
    final pos = (progress * nonEmptyIndices.length).floor();
    return nonEmptyIndices[pos.clamp(0, nonEmptyIndices.length - 1)];
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      _prefs = await SharedPreferences.getInstance();
      _isDarkTheme = _prefs?.getBool(_kPrefThemeDark) ?? true;
      themeModeNotifier.value = themeMode;
      _timbre = TimbreType.fromId(_prefs?.getString(_kPrefTimbre));
      _visualizerMode =
          VisualizerMode.fromId(_prefs?.getString(_kPrefVisualizerMode));
      _volume = (_prefs?.getDouble(_kPrefVolume) ?? 0.80).clamp(0.0, 1.0);
      if (_volume > 0.05) _volumeBeforeMute = _volume;

      final low = _prefs?.getDouble(_kPrefLowDb) ?? 0.0;
      final mid = _prefs?.getDouble(_kPrefMidDb) ?? 0.0;
      final high = _prefs?.getDouble(_kPrefHighDb) ?? 0.0;
      final reverb = _prefs?.getDouble(_kPrefReverb) ?? 0.25;
      _eq = const EqSettings().copyWith(
        lowDb: low,
        midDb: mid,
        highDb: high,
        reverbMix: reverb,
      );

      final favList = _prefs?.getStringList(_kPrefFavorites) ?? const <String>[];
      _favorites
        ..clear()
        ..addAll(favList);
    } catch (_) {
      // Якщо сховище налаштувань недоступне, працюємо зі значеннями за замовчуванням.
    }

    if (enableAudioBackend && !kIsWeb) {
      unawaited(_cleanupStaleTempWavs());
    }

    if (enableAudioBackend && _player != null) {
      try {
        await AudioPlayer.global.setAudioContext(
          AudioContext(
            android: const AudioContextAndroid(
              stayAwake: true,
              contentType: AndroidContentType.music,
              usageType: AndroidUsageType.media,
              audioFocus: AndroidAudioFocus.gain,
            ),
            iOS: AudioContextIOS(
              category: AVAudioSessionCategory.playback,
              options: const <AVAudioSessionOptions>{},
            ),
          ),
        );
      } catch (_) {
        // На платформах, які не підтримують AudioContext (напр. Web/Linux/Windows), ігноруємо.
      }
      try {
        await _player!.setVolume(_volume);
        await _player!.setReleaseMode(ReleaseMode.stop);
      } catch (e) {
        if (!_disposed) {
          _setError('Не вдалося ініціалізувати аудіорушій: $e');
        }
      }
    }
    _safeNotify();
  }

  bool get _isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  String _audioMimeTypeForExtension(String? ext) {
    return switch ((ext ?? '').toLowerCase()) {
      'mp3' => 'audio/mpeg',
      'wav' => 'audio/wav',
      'ogg' => 'audio/ogg',
      'flac' => 'audio/flac',
      'm4a' || 'mp4' => 'audio/mp4',
      _ => 'audio/mpeg',
    };
  }

  String _audioMimeTypeForTrack(KobzarTrack track) {
    final name = track.filePath ?? track.formatLabel.split(' ').first;
    final dot = name.lastIndexOf('.');
    final ext = dot >= 0 ? name.substring(dot + 1) : name;
    return _audioMimeTypeForExtension(ext);
  }

  Future<void> _cleanupStaleTempWavs() async {
    if (kIsWeb) return;
    await cleanupStaleTempWavs(excludePath: _activeTempWavPath);
  }

  Future<void> _deleteTempFileQuietly(String? path) async {
    if (path == null || path.isEmpty) return;
    _ownedTempWavPaths.remove(path);
    if (kIsWeb) return;
    await deleteTempFileQuietly(path);
  }

  void _setupPlayerListeners() {
    final player = _player;
    if (player == null) return;

    _subscriptions.add(
      player.onPlayerStateChanged.listen(
        (state) {
          final playing = state == PlayerState.playing;
          if (_isPlaying != playing) {
            _isPlaying = playing;
            _safeNotify();
          }
        },
        onError: (Object error) {
          _setError('Помилка відтворення: $error');
        },
      ),
    );

    _subscriptions.add(
      player.onPositionChanged.listen((pos) {
        _position = pos;
        _safeNotify();
      }),
    );

    _subscriptions.add(
      player.onDurationChanged.listen((dur) {
        if (dur > Duration.zero) {
          _duration = dur;
          _safeNotify();
        }
      }),
    );

    _subscriptions.add(
      player.onPlayerComplete.listen((_) {
        _handleTrackCompleted();
      }),
    );
  }

  Future<void> _handleTrackCompleted() async {
    if (_repeatMode == RepeatMode.one) {
      await seek(Duration.zero);
      await _resumeBackend();
      return;
    }
    if (_tracks.isEmpty) return;
    if (_currentIndex == _tracks.length - 1 &&
        _repeatMode == RepeatMode.off &&
        !_shuffleEnabled) {
      _isPlaying = false;
      _position = Duration.zero;
      _safeNotify();
      return;
    }
    await nextTrack(autoPlay: true);
  }

  void toggleTheme() {
    _isDarkTheme = !_isDarkTheme;
    themeModeNotifier.value = themeMode;
    _prefs?.setBool(_kPrefThemeDark, _isDarkTheme);
    _safeNotify();
  }

  void setVisualizerMode(VisualizerMode mode) {
    if (_visualizerMode == mode) return;
    _visualizerMode = mode;
    _prefs?.setString(_kPrefVisualizerMode, mode.id);
    _safeNotify();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _safeNotify();
  }

  void setFilter(LibraryFilter filter) {
    if (_filter == filter) return;
    _filter = filter;
    _safeNotify();
  }

  void resetFilters() {
    _searchQuery = '';
    _filter = LibraryFilter.all;
    _safeNotify();
  }

  void toggleFavorite(String trackId) {
    if (_favorites.contains(trackId)) {
      _favorites.remove(trackId);
    } else {
      _favorites.add(trackId);
    }
    _prefs?.setStringList(_kPrefFavorites, _favorites.toList());
    _safeNotify();
  }

  void toggleShuffle() {
    _shuffleEnabled = !_shuffleEnabled;
    _safeNotify();
  }

  void cycleRepeatMode() {
    _repeatMode = _repeatMode.next();
    _safeNotify();
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _safeNotify();
  }

  void clearStatus() {
    if (_statusMessage == null) return;
    _statusMessage = null;
    _safeNotify();
  }

  Future<void> setVolume(double value) async {
    final next = value.clamp(0.0, 1.0);
    _volume = next;
    if (next > 0.02) {
      _volumeBeforeMute = next;
    }
    _prefs?.setDouble(_kPrefVolume, next);
    if (enableAudioBackend && _player != null) {
      try {
        await _player!.setVolume(next);
      } catch (_) {}
    }
    _safeNotify();
  }

  Future<void> toggleMute() async {
    if (isMuted) {
      await setVolume(_volumeBeforeMute > 0.05 ? _volumeBeforeMute : 0.75);
    } else {
      _volumeBeforeMute = _volume;
      await setVolume(0.0);
    }
  }

  void setTimbre(TimbreType timbre) {
    if (_timbre == timbre) return;
    final previous = _timbre;
    _timbre = timbre;
    _lastTimbreChangeLabel = '${previous.label} → ${timbre.label}';
    _timbreBadgeTimer?.cancel();
    _timbreBadgeTimer = Timer(const Duration(seconds: 8), () {
      _lastTimbreChangeLabel = null;
      _safeNotify();
    });
    _prefs?.setString(_kPrefTimbre, timbre.id);
    _safeNotify();

    if (!_isPlaying && enableAudioBackend) {
      unawaited(playTimbrePreview(timbre));
    }
    if (currentTrack.isBuiltin) {
      _scheduleResynth(immediate: true);
    }
  }

  /// Миттєве аудіо-прев'ю короткого арпеджіо-акорду вибраного тембру.
  Future<void> playTimbrePreview(TimbreType timbre) async {
    final gen = ++_previewGeneration;
    bool isStale() => _disposed || gen != _previewGeneration;
    _isPreviewingTimbre = true;
    _safeNotify();

    String? previewPath;
    try {
      final Uint8List wavBytes;
      if (kIsWeb) {
        await Future<void>.delayed(Duration.zero);
        wavBytes = renderTimbrePreviewWav(timbre);
      } else {
        wavBytes = await Isolate.run(() => renderTimbrePreviewWav(timbre));
      }
      if (isStale()) return;

      if (!enableAudioBackend || _previewPlayer == null) {
        _isPreviewingTimbre = false;
        _safeNotify();
        return;
      }

      if (kIsWeb) {
        await _previewPlayer!.stop();
        if (isStale()) return;
        await _previewPlayer!.setVolume(_volume.clamp(0.15, 1.0));
        if (isStale()) return;
        await _previewPlayer!.play(
          BytesSource(wavBytes, mimeType: 'audio/wav'),
        );
        return;
      }

      final candidatePath = await writeTempWavFile(
        'kobzar_preview_${timbre.id}_$gen.wav',
        wavBytes,
      );
      if (candidatePath == null) return;
      if (isStale()) {
        unawaited(_deleteTempFileQuietly(candidatePath));
        return;
      }
      previewPath = candidatePath;
      _ownedTempWavPaths.add(candidatePath);

      final prevPath = _activePreviewWavPath;
      await _previewPlayer!.stop();
      if (isStale()) {
        unawaited(_deleteTempFileQuietly(candidatePath));
        return;
      }

      _activePreviewWavPath = candidatePath;
      if (prevPath != null && prevPath != candidatePath) {
        unawaited(_deleteTempFileQuietly(prevPath));
      }

      await _previewPlayer!.setVolume(_volume.clamp(0.15, 1.0));
      if (isStale()) {
        if (_activePreviewWavPath == candidatePath) {
          _activePreviewWavPath = null;
        }
        unawaited(_deleteTempFileQuietly(candidatePath));
        return;
      }

      await _previewPlayer!.play(DeviceFileSource(candidatePath));
    } catch (_) {
      if (previewPath != null && previewPath != _activePreviewWavPath) {
        unawaited(_deleteTempFileQuietly(previewPath));
      }
      // Прев'ю не повинно ламати основне відтворення.
    } finally {
      if (!isStale()) {
        _isPreviewingTimbre = false;
        _safeNotify();
      }
    }
  }

  void updateEq({
    double? lowDb,
    double? midDb,
    double? highDb,
    double? reverbMix,
    String? presetId,
    bool? bypassEq,
  }) {
    _eq = _eq.copyWith(
      lowDb: lowDb,
      midDb: midDb,
      highDb: highDb,
      reverbMix: reverbMix,
      presetId: presetId,
      bypassEq: bypassEq,
    );
    _saveEqPrefs();
    _safeNotify();
    if (currentTrack.isBuiltin) {
      _scheduleResynth(immediate: bypassEq != null);
    }
  }

  /// Перемикач **«Обхід EQ (A/B)»** без втрати положення повзунків.
  void toggleEqBypass() {
    updateEq(bypassEq: !_eq.bypassEq);
  }

  void applyEqPreset(EqPreset preset) {
    _eq = _eq.applyPreset(preset);
    _saveEqPrefs();
    _safeNotify();
    if (currentTrack.isBuiltin) {
      _scheduleResynth(immediate: true);
    }
  }

  void resetEq() {
    _eq = const EqSettings(
      lowDb: 0.0,
      midDb: 0.0,
      highDb: 0.0,
      reverbMix: 0.25,
      presetId: 'flat',
      bypassEq: false,
    );
    _saveEqPrefs();
    _safeNotify();
    if (currentTrack.isBuiltin) {
      _scheduleResynth(immediate: true);
    }
  }

  void _saveEqPrefs() {
    _prefs?.setDouble(_kPrefLowDb, _eq.lowDb);
    _prefs?.setDouble(_kPrefMidDb, _eq.midDb);
    _prefs?.setDouble(_kPrefHighDb, _eq.highDb);
    _prefs?.setDouble(_kPrefReverb, _eq.reverbMix);
  }

  void _scheduleResynth({required bool immediate}) {
    _eqDebounceTimer?.cancel();
    if (!enableAudioBackend && _currentSynth == null) {
      return;
    }
    if (immediate) {
      unawaited(_prepareAndPlayCurrent(autoPlay: _isPlaying, preservePosition: true));
      return;
    }
    // Debounce 280 мс, щоб не запускати Isolate.run на кожен піксель слайдера
    _eqDebounceTimer = Timer(const Duration(milliseconds: 280), () {
      unawaited(_prepareAndPlayCurrent(autoPlay: _isPlaying, preservePosition: true));
    });
  }

  Future<void> selectTrackById(String trackId, {bool autoPlay = true}) async {
    final idx = _tracks.indexWhere((t) => t.id == trackId);
    if (idx < 0) return;
    await selectTrack(idx, autoPlay: autoPlay);
  }

  Future<void> selectTrack(int index, {bool autoPlay = true}) async {
    if (index < 0 || index >= _tracks.length) return;
    _currentIndex = index;
    _position = Duration.zero;
    _duration = currentTrack.duration;
    _errorMessage = null;
    _safeNotify();

    await _prepareAndPlayCurrent(autoPlay: autoPlay, preservePosition: false);
  }

  Future<void> togglePlayPause() async {
    if (_tracks.isEmpty) return;
    _errorMessage = null;

    if (!enableAudioBackend) {
      _isPlaying = !_isPlaying;
      _safeNotify();
      return;
    }

    if (_isPlaying) {
      await _pauseBackend();
      return;
    }

    // Якщо звук ще не завантажено або змінився трек — готуємо джерело
    if (_player?.source == null || (currentTrack.isBuiltin && _currentSynth == null)) {
      await _prepareAndPlayCurrent(autoPlay: true, preservePosition: true);
    } else {
      await _resumeBackend();
    }
  }

  Future<void> previousTrack() async {
    if (_tracks.isEmpty) return;
    if (_position.inSeconds > 3) {
      await seek(Duration.zero);
      return;
    }
    final nextIdx = (_currentIndex - 1 + _tracks.length) % _tracks.length;
    await selectTrack(nextIdx, autoPlay: _isPlaying);
  }

  Future<void> nextTrack({bool autoPlay = true}) async {
    if (_tracks.isEmpty) return;
    int nextIdx;
    if (_shuffleEnabled && _tracks.length > 1) {
      do {
        nextIdx = _rng.nextInt(_tracks.length);
      } while (nextIdx == _currentIndex);
    } else {
      nextIdx = (_currentIndex + 1) % _tracks.length;
    }
    await selectTrack(nextIdx, autoPlay: autoPlay);
  }

  Future<void> seek(Duration position) async {
    final maxMs = _duration.inMilliseconds > 0 ? _duration.inMilliseconds : 0;
    final clamped = Duration(milliseconds: position.inMilliseconds.clamp(0, maxMs));
    _position = clamped;
    _safeNotify();

    if (enableAudioBackend && _player != null && _player!.source != null) {
      try {
        await _player!.seek(clamped);
      } catch (e) {
        _setError('Не вдалося перемотати трек: $e');
      }
    }
  }

  Future<void> seekRelative(Duration delta) async {
    await seek(_position + delta);
  }

  Future<void> _pauseBackend() async {
    try {
      await _player?.pause();
      _isPlaying = false;
      _safeNotify();
    } catch (e) {
      _setError('Не вдалося поставити на паузу: $e');
    }
  }

  Future<void> _resumeBackend() async {
    try {
      await _player?.resume();
      _isPlaying = true;
      _safeNotify();
    } catch (e) {
      _setError('Не вдалося продовжити відтворення: $e');
    }
  }

  Future<SynthResult> _getOrSynthesize(KobzarTrack track) async {
    final melodyId = track.melodyId ?? track.id;
    final req = SynthRequest(
      melodyId: melodyId,
      timbre: _timbre,
      lowDb: _eq.lowDb,
      midDb: _eq.midDb,
      highDb: _eq.highDb,
      reverbMix: _eq.reverbMix,
      bypassEq: _eq.bypassEq,
    );
    final cached = _synthCache[req.cacheKey];
    if (cached != null) {
      return cached;
    }
    final SynthResult result;
    if (kIsWeb) {
      // На Web Isolate.run працює у головному потоці JS — віддаємо кадр для відмалювання спінера.
      await Future<void>.delayed(Duration.zero);
      result = synthesizeMelody(req);
    } else {
      result = await Isolate.run(() => synthesizeMelody(req));
    }
    // Обмежуємо кеш, щоб не тримати зайву пам'ять
    if (_synthCache.length >= 12) {
      _synthCache.remove(_synthCache.keys.first);
    }
    _synthCache[req.cacheKey] = result;
    return result;
  }

  Future<void> _prepareAndPlayCurrent({
    required bool autoPlay,
    required bool preservePosition,
  }) async {
    if (_disposed || _tracks.isEmpty) return;
    final track = currentTrack;
    final gen = ++_synthGeneration;
    final savedPos = preservePosition ? _position : Duration.zero;
    bool isStale() => _disposed || gen != _synthGeneration;

    if (!track.isBuiltin) {
      _currentSynth = null;
      _isSynthesizing = false;
      _safeNotify();

      final Source source;
      final audioBytes = track.audioBytes;
      final path = track.filePath;
      if (audioBytes != null && audioBytes.isNotEmpty) {
        source = BytesSource(audioBytes, mimeType: _audioMimeTypeForTrack(track));
      } else if (!kIsWeb && path != null && await localFileExists(path)) {
        source = DeviceFileSource(path);
      } else {
        if (isStale()) return;
        _setError('Файл «${track.title}» не знайдено або його переміщено.');
        _isPlaying = false;
        _safeNotify();
        return;
      }
      if (isStale()) return;
      if (!enableAudioBackend || _player == null) {
        _isPlaying = autoPlay;
        _safeNotify();
        return;
      }
      try {
        final previousTemp = _activeTempWavPath;
        await _player!.stop();
        if (isStale()) return;
        _activeTempWavPath = null;
        if (previousTemp != null) {
          unawaited(_deleteTempFileQuietly(previousTemp));
        }

        await _player!.setVolume(_volume);
        if (isStale()) return;

        if (autoPlay) {
          await _player!.play(source);
          if (isStale()) return;
          _isPlaying = true;
        } else {
          await _player!.setSource(source);
          if (isStale()) return;
          _isPlaying = false;
        }
        _safeNotify();
      } catch (e) {
        if (isStale()) return;
        _isPlaying = false;
        _setError(
          'Не вдалося відкрити «${track.title}»: непідтримуваний формат або помилка кодека.',
        );
      }
      return;
    }

    // Вбудована мелодія: синтез у 16-bit 44.1 kHz stereo WAV
    _isSynthesizing = true;
    _safeNotify();

    String? writtenWavPath;
    try {
      final result = await _getOrSynthesize(track);
      if (isStale()) {
        return;
      }

      _currentSynth = result;
      _duration = result.duration;
      final trackIdx = _tracks.indexWhere((t) => t.id == track.id);
      if (trackIdx >= 0) {
        _tracks[trackIdx] = _tracks[trackIdx].copyWith(duration: result.duration);
      }
      _isSynthesizing = false;
      _safeNotify();

      if (!enableAudioBackend || _player == null) {
        _isPlaying = autoPlay;
        _safeNotify();
        return;
      }

      final Source source;
      if (kIsWeb) {
        source = BytesSource(result.wavBytes, mimeType: 'audio/wav');
      } else {
        // Запис тимчасового WAV-файлу забезпечує стабільне відтворення на Linux GStreamer і Android
        final wavPath = await writeTempWavFile(
          'kobzar_${track.id}_${_timbre.id}_${gen}_${DateTime.now().millisecondsSinceEpoch}.wav',
          result.wavBytes,
        );
        if (wavPath == null) {
          throw StateError('Не вдалося записати тимчасовий WAV-файл.');
        }
        writtenWavPath = wavPath;
        _ownedTempWavPaths.add(wavPath);

        if (isStale()) {
          unawaited(_deleteTempFileQuietly(wavPath));
          return;
        }
        source = DeviceFileSource(wavPath);
      }

      final previousTemp = _activeTempWavPath;
      await _player!.stop();
      if (isStale()) {
        if (writtenWavPath != null) {
          unawaited(_deleteTempFileQuietly(writtenWavPath));
        }
        return;
      }

      await _player!.setVolume(_volume);
      if (isStale()) {
        if (writtenWavPath != null) {
          unawaited(_deleteTempFileQuietly(writtenWavPath));
        }
        return;
      }

      _activeTempWavPath = writtenWavPath;
      if (previousTemp != null && previousTemp != writtenWavPath) {
        unawaited(_deleteTempFileQuietly(previousTemp));
      }

      if (autoPlay) {
        await _player!.play(
          source,
          position: preservePosition && savedPos < result.duration ? savedPos : null,
        );
        if (isStale()) return;
        _isPlaying = true;
      } else {
        await _player!.setSource(source);
        if (isStale()) return;
        if (preservePosition && savedPos < result.duration && savedPos > Duration.zero) {
          await _player!.seek(savedPos);
          if (isStale()) return;
        }
        _isPlaying = false;
      }
      _safeNotify();
    } catch (e) {
      if (writtenWavPath != null && writtenWavPath != _activeTempWavPath) {
        unawaited(_deleteTempFileQuietly(writtenWavPath));
      }
      if (isStale()) return;
      _isSynthesizing = false;
      _isPlaying = false;
      _setError('Не вдалося підготувати звук для «${track.title}»: $e');
    }
  }

  /// Імпорт локальних аудіофайлів (`MP3`, `WAV`, `OGG`, `FLAC`, `M4A`).
  Future<void> importLocalFiles() async {
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: 'Оберіть аудіофайли',
        type: FileType.custom,
        allowedExtensions: const <String>['mp3', 'wav', 'ogg', 'flac', 'm4a'],
      );
      if (files.isEmpty) {
        return;
      }

      var added = 0;
      String? lastAddedId;
      for (final file in files) {
        final rawPath = file.path;
        final hasPath = !kIsWeb && rawPath != null && rawPath.isNotEmpty;
        final ext = (file.extension ?? 'audio').toUpperCase();
        final cleanTitle = file.name.replaceFirst(RegExp(r'\.[^.]+$'), '');

        String id;
        Uint8List? audioBytes;
        Uint8List? embeddedArt;
        String? storedPath;
        String description;

        if (hasPath) {
          if (_tracks.any((t) => t.filePath == rawPath)) continue;
          storedPath = rawPath;
          id = 'local_${rawPath.hashCode}';
          // Витягуємо вбудовану обкладинку (ID3v2 APIC / FLAC PICTURE) у pure Dart.
          embeddedArt = await extractEmbeddedArtworkFromFile(rawPath);
          description = rawPath;
        } else {
          final bytes = await file.readAsBytes();
          if (bytes.isEmpty) continue;
          id = 'local_mem_${file.name.hashCode}_${bytes.length}';
          if (_tracks.any((t) => t.id == id)) continue;
          audioBytes = bytes;
          embeddedArt = extractArtworkFromBytes(bytes);
          description = file.name;
        }

        // Підтягуємо sidecar .lrc або кешований текст, якщо є.
        var lyricsLines = const <String>[];
        var syncedLines = const <LyricLine>[];
        var lyricsSource = LyricsSource.none;

        final cachedLyrics = _lyricsService.loadFromCache(_prefs, id);
        final sidecar = (cachedLyrics == null && storedPath != null)
            ? await _lyricsService.loadSidecarLyrics(storedPath)
            : null;
        final resolved = cachedLyrics ?? sidecar;
        if (resolved != null) {
          final parsed = resolved.parse();
          lyricsSource = cachedLyrics != null ? LyricsSource.cache : resolved.source;
          if (parsed.isSynced) {
            syncedLines = parsed.lines;
            lyricsLines = parsed.lines.map((l) => l.text).toList();
          } else {
            lyricsLines = parsed.lines.map((l) => l.text).toList();
          }
        }

        _tracks.add(
          KobzarTrack(
            id: id,
            title: cleanTitle,
            artist: 'Локальний файл',
            album: hasPath ? 'Імпортовано з пристрою' : 'Імпортовано у браузері',
            duration: Duration.zero,
            isBuiltin: false,
            formatLabel: '$ext · Локальний файл',
            filePath: storedPath,
            audioBytes: audioBytes,
            embeddedArtwork: embeddedArt,
            lyrics: lyricsLines,
            syncedLyrics: syncedLines,
            lyricsSource: lyricsSource,
            description: description,
          ),
        );
        added++;
        lastAddedId = id;
      }

      if (added > 0) {
        _setStatus(
          added == 1
              ? 'Додано 1 локальний файл до списку.'
              : 'Додано локальних файлів: $added.',
        );
        if (lastAddedId != null) {
          await selectTrackById(lastAddedId, autoPlay: true);
        }
      } else {
        _setStatus('Обрані файли вже є у списку.');
      }
      _safeNotify();
    } catch (e) {
      _setError('Не вдалося імпортувати файли: $e');
    }
  }

  /// Додає локальний трек програмно (зручно для модульних тестів та інтеграцій).
  void addLocalTrackForTesting(KobzarTrack track) {
    _tracks.add(track);
    _safeNotify();
  }

  // ---------------------------------------------------------------------------
  // КЕРУВАННЯ ОБКЛАДИНКАМИ
  // ---------------------------------------------------------------------------

  /// Вибрати власне зображення обкладинки для треку.
  Future<void> pickCustomCoverForTrack(String trackId) async {
    if (!_tracks.any((t) => t.id == trackId)) return;
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: 'Оберіть зображення обкладинки',
        type: FileType.custom,
        allowedExtensions: const <String>['jpg', 'jpeg', 'png', 'webp'],
      );
      if (_disposed) return;
      if (files.isEmpty) return;
      final picked = files.first;
      final path = picked.path;
      final idx = _tracks.indexWhere((t) => t.id == trackId);
      if (idx == -1) return;
      if (!kIsWeb && path != null && path.isNotEmpty) {
        _tracks[idx] = _tracks[idx].copyWith(
          clearCustomCover: true,
          customCoverPath: path,
        );
      } else {
        final bytes = await picked.readAsBytes();
        if (_disposed || bytes.isEmpty) return;
        final refreshedIdx = _tracks.indexWhere((t) => t.id == trackId);
        if (refreshedIdx == -1) return;
        _tracks[refreshedIdx] = _tracks[refreshedIdx].copyWith(
          clearCustomCover: true,
          customCoverBytes: bytes,
        );
      }
      final updatedIdx = _tracks.indexWhere((t) => t.id == trackId);
      if (updatedIdx != -1) {
        _setStatus('Обкладинку для «${_tracks[updatedIdx].title}» оновлено.');
      }
    } catch (e) {
      if (_disposed) return;
      _setError('Не вдалося вибрати обкладинку: $e');
    }
  }

  /// Перегенерувати процедурну обкладинку (цикл стилів і новий seed).
  void cycleProceduralCover(String trackId) {
    final idx = _tracks.indexWhere((t) => t.id == trackId);
    if (idx < 0) return;
    final track = _tracks[idx];
    final currentStyle = track.coverStyle ??
        CoverArtStyle.values[track.title.hashCode.abs() % CoverArtStyle.values.length];
    final nextStyle = currentStyle.next();
    _tracks[idx] = track.copyWith(
      clearCustomCover: true,
      clearEmbeddedArtwork: true,
      coverStyle: nextStyle,
      coverSeed: track.coverSeed + 1,
    );
    _setStatus('Згенеровано нову обкладинку (${nextStyle.label}).');
  }

  /// Скинути власну обкладинку до вбудованої або початкового стилю.
  Future<void> resetTrackCover(String trackId) async {
    final initialIdx = _tracks.indexWhere((t) => t.id == trackId);
    if (initialIdx < 0) return;
    final initialTrack = _tracks[initialIdx];
    final restoredEmbedded = !initialTrack.isBuiltin
        ? (initialTrack.audioBytes != null
            ? extractArtworkFromBytes(initialTrack.audioBytes!)
            : (!kIsWeb && initialTrack.filePath != null
                ? await extractEmbeddedArtworkFromFile(initialTrack.filePath!)
                : null))
        : null;
    if (_disposed) return;
    final idx = _tracks.indexWhere((t) => t.id == trackId);
    if (idx == -1) return;
    _tracks[idx] = _tracks[idx].copyWith(
      clearCustomCover: true,
      clearCoverStyle: true,
      embeddedArtwork: restoredEmbedded,
      clearEmbeddedArtwork: restoredEmbedded == null,
      coverSeed: 0,
    );
    _setStatus('Обкладинку скинуто.');
  }

  // ---------------------------------------------------------------------------
  // СИНХРОНІЗОВАНІ ТЕКСТИ (.LRC + LRCLIB)
  // ---------------------------------------------------------------------------

  /// Онлайн-пошук текстів пісні через безкоштовний відкритий LRCLIB API.
  Future<List<LrcLibSearchResult>> searchOnlineLyrics(String query) async {
    return _lyricsService.searchOnline(query);
  }

  /// Застосовує знайдений у LRCLIB текст до поточного треку та кешує його.
  Future<void> applyOnlineLyrics(LrcLibSearchResult result) async {
    if (_tracks.isEmpty) return;
    final targetTrackId = currentTrack.id;
    final raw = result.bestRawLyrics;
    if (raw == null || raw.trim().isEmpty) {
      _setError('Обраний запис не містить тексту пісні.');
      return;
    }
    final parsed = parseLrc(raw);
    final idx = _tracks.indexWhere((t) => t.id == targetTrackId);
    if (idx == -1) return;
    _tracks[idx] = _tracks[idx].copyWith(
      lyrics: parsed.lines.map((l) => l.text).toList(),
      syncedLyrics: parsed.isSynced ? parsed.lines : const <LyricLine>[],
      lyricsSource: LyricsSource.lrclib,
    );
    await _lyricsService.saveToCache(
      _prefs,
      targetTrackId,
      StoredLyrics(
        rawLrc: raw,
        source: LyricsSource.lrclib,
        isSynced: parsed.isSynced,
      ),
    );
    if (_disposed) return;
    _setStatus(
      parsed.isSynced
          ? 'Застосовано синхронізований текст з LRCLIB.'
          : 'Застосовано текст з LRCLIB.',
    );
  }

  /// Імпортує `.lrc` або `.txt` файл тексту для поточного треку та кешує його.
  Future<void> importLyricsFile() async {
    if (_tracks.isEmpty) return;
    final targetTrackId = currentTrack.id;
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: 'Оберіть файл тексту (.lrc або .txt)',
        type: FileType.custom,
        allowedExtensions: const <String>['lrc', 'txt'],
      );
      if (_disposed) return;
      if (files.isEmpty) return;
      final picked = files.first;
      final path = picked.path;
      final StoredLyrics loaded;
      if (!kIsWeb && path != null && path.isNotEmpty) {
        loaded = await _lyricsService.readLyricsFile(path);
      } else {
        final bytes = await picked.readAsBytes();
        final raw = utf8.decode(bytes, allowMalformed: true);
        loaded = _lyricsService.parseLyricsText(raw, source: LyricsSource.localLrc);
      }
      if (_disposed) return;
      final parsed = loaded.parse();
      final idx = _tracks.indexWhere((t) => t.id == targetTrackId);
      if (idx == -1) return;
      _tracks[idx] = _tracks[idx].copyWith(
        lyrics: parsed.lines.map((l) => l.text).toList(),
        syncedLyrics: parsed.isSynced ? parsed.lines : const <LyricLine>[],
        lyricsSource: LyricsSource.localLrc,
      );
      await _lyricsService.saveToCache(_prefs, targetTrackId, loaded);
      if (_disposed) return;
      _setStatus(
        parsed.isSynced
            ? 'Імпортовано синхронізований текст .LRC.'
            : 'Імпортовано звичайний текст.',
      );
    } on LyricsServiceException catch (e) {
      if (_disposed) return;
      _setError(e.message);
    } catch (e) {
      if (_disposed) return;
      _setError('Не вдалося імпортувати текст: $e');
    }
  }

  /// Видаляє локально доданий файл із плейлиста.
  void removeLocalTrack(String trackId) {
    final idx = _tracks.indexWhere((t) => t.id == trackId && !t.isBuiltin);
    if (idx < 0) return;

    final removingCurrent = idx == _currentIndex;
    _tracks.removeAt(idx);
    _favorites.remove(trackId);
    _prefs?.setStringList(_kPrefFavorites, _favorites.toList());

    if (_tracks.isEmpty) return;
    if (idx < _currentIndex) {
      _currentIndex--;
    } else if (removingCurrent) {
      _currentIndex = _currentIndex.clamp(0, _tracks.length - 1);
      _position = Duration.zero;
      _duration = currentTrack.duration;
      _isPlaying = false;
      unawaited(_prepareAndPlayCurrent(autoPlay: false, preservePosition: false));
    }
    _safeNotify();
  }

  /// Реальний експорт поточного треку у файл `.WAV` (44.1 kHz · 16-bit · Stereo).
  Future<void> exportCurrentTrackWav() async {
    final track = currentTrack;
    if (!track.isBuiltin) {
      _setError('Експорт WAV доступний для вбудованих синтезованих мелодій.');
      return;
    }
    if (_isExporting) return;

    final timbreSnapshot = _timbre;
    _isExporting = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final result = await _getOrSynthesize(track);
      final safeName = track.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final fileName = 'kobzar_${safeName}_${timbreSnapshot.id}.wav';

      Uri? savedUri;
      try {
        savedUri = await FilePicker.saveFile(
          fileName: fileName,
          bytes: result.wavBytes,
          mimeType: 'audio/wav',
          dialogTitle: 'Зберегти мелодію як WAV',
          linuxOptions: const LinuxOptions(saveExtensions: <String>['wav']),
          windowsOptions: const WindowsOptions(saveExtensions: <String>['wav']),
        );
      } catch (_) {
        // На Web FilePicker.saveFile уже ініціює завантаження Blob без dart:io fallback.
        if (kIsWeb) rethrow;
        savedUri = await saveWavFallback(
          fileName,
          result.wavBytes,
          useDownloadsDir: !_isMobilePlatform,
        );
      }

      if (savedUri == null) {
        // Користувач скасував діалог збереження
        _isExporting = false;
        _safeNotify();
        return;
      }

      final displayPath =
          savedUri.scheme == 'file' ? savedUri.toFilePath() : savedUri.toString();
      _setStatus('Збережено WAV: $displayPath');
    } catch (e) {
      _setError('Не вдалося зберегти WAV-файл: $e');
    } finally {
      _isExporting = false;
      _safeNotify();
    }
  }

  void _setError(String message) {
    _errorMessage = message;
    _safeNotify();
  }

  void _setStatus(String message) {
    _statusMessage = message;
    _statusClearTimer?.cancel();
    _statusClearTimer = Timer(const Duration(seconds: 6), () {
      _statusMessage = null;
      _safeNotify();
    });
    _safeNotify();
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _synthGeneration++;
    _previewGeneration++;
    _eqDebounceTimer?.cancel();
    _statusClearTimer?.cancel();
    _timbreBadgeTimer?.cancel();
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _player?.dispose();
    _previewPlayer?.dispose();
    themeModeNotifier.dispose();
    final pathsToClean = <String>{
      ..._ownedTempWavPaths,
      ?_activeTempWavPath,
      ?_activePreviewWavPath,
    };
    _activeTempWavPath = null;
    _activePreviewWavPath = null;
    _ownedTempWavPaths.clear();
    if (!kIsWeb) {
      deleteTempFilesSync(pathsToClean);
    }
    super.dispose();
  }
}
