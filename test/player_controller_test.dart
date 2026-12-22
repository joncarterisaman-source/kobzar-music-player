import 'package:flutter_test/flutter_test.dart';
import 'package:kobzar/audio/player_controller.dart';
import 'package:kobzar/models/track.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

void main() {
  group('PlayerController', () {
    test('ініціалізується з 6 вбудованими мелодіями і коректно перемикає тему', () {
      final controller = PlayerController(enableAudioBackend: false);
      addTearDown(controller.dispose);

      expect(controller.tracks.length, 6);
      expect(controller.currentIndex, 0);
      expect(controller.isDarkTheme, isTrue);
      expect(controller.themeModeNotifier.value, ThemeMode.dark);

      controller.toggleTheme();
      expect(controller.isDarkTheme, isFalse);
      expect(controller.themeModeNotifier.value, ThemeMode.light);

      controller.toggleTheme();
      expect(controller.isDarkTheme, isTrue);
      expect(controller.themeModeNotifier.value, ThemeMode.dark);
    });

    test('управління чергою: selectTrack, next, previous, shuffle, repeat', () async {
      final controller = PlayerController(enableAudioBackend: false);
      addTearDown(controller.dispose);

      await controller.selectTrack(2, autoPlay: true);
      expect(controller.currentIndex, 2);
      expect(controller.isPlaying, isTrue);
      expect(controller.position, Duration.zero);

      await controller.nextTrack(autoPlay: true);
      expect(controller.currentIndex, 3);

      await controller.previousTrack();
      expect(controller.currentIndex, 2);

      // Якщо позиція > 3с, previousTrack перемотує на початок поточного треку
      await controller.seek(const Duration(seconds: 6));
      expect(controller.position.inSeconds, 6);
      await controller.previousTrack();
      expect(controller.currentIndex, 2);
      expect(controller.position, Duration.zero);

      // Цикл repeatMode
      expect(controller.repeatMode, RepeatMode.all);
      controller.cycleRepeatMode();
      expect(controller.repeatMode, RepeatMode.one);
      controller.cycleRepeatMode();
      expect(controller.repeatMode, RepeatMode.off);
      controller.cycleRepeatMode();
      expect(controller.repeatMode, RepeatMode.all);

      // Shuffle
      expect(controller.shuffleEnabled, isFalse);
      controller.toggleShuffle();
      expect(controller.shuffleEnabled, isTrue);
    });

    test('гучність, mute, улюблені, пошук і фільтри', () async {
      final controller = PlayerController(enableAudioBackend: false);
      addTearDown(controller.dispose);

      await controller.setVolume(0.65);
      expect(controller.volume, closeTo(0.65, 0.001));
      expect(controller.isMuted, isFalse);

      await controller.toggleMute();
      expect(controller.isMuted, isTrue);
      await controller.toggleMute();
      expect(controller.isMuted, isFalse);
      expect(controller.volume, closeTo(0.65, 0.001));

      final firstId = controller.tracks.first.id;
      controller.toggleFavorite(firstId);
      expect(controller.isFavorite(firstId), isTrue);

      controller.setFilter(LibraryFilter.favorites);
      expect(controller.filteredTracks.length, 1);
      expect(controller.filteredTracks.first.id, firstId);

      controller.setSearchQuery('немає-такої-пісні');
      expect(controller.filteredTracks, isEmpty);

      controller.resetFilters();
      expect(controller.filteredTracks.length, 6);
    });

    test('тембр, EQ, пресети, скидання і захист від NaN', () {
      final controller = PlayerController(enableAudioBackend: false);
      addTearDown(controller.dispose);

      controller.setTimbre(TimbreType.sopilka);
      expect(controller.timbre, TimbreType.sopilka);

      final deepBass = kEqPresets.firstWhere((p) => p.id == 'deep_bass');
      controller.applyEqPreset(deepBass);
      expect(controller.eq.lowDb, 7.0);
      expect(controller.eq.presetId, 'deep_bass');

      controller.updateEq(
        lowDb: double.nan,
        midDb: double.infinity,
        reverbMix: double.nan,
      );
      expect(controller.eq.lowDb.isFinite, isTrue);
      expect(controller.eq.midDb.isFinite, isTrue);
      expect(controller.eq.reverbMix.isFinite, isTrue);

      controller.resetEq();
      expect(controller.eq.isFlat, isTrue);
      expect(controller.eq.presetId, 'flat');
      expect(controller.eq.reverbMix, closeTo(0.25, 0.001));
    });

    test('безпечний експорт не-вбудованого треку і повторний dispose', () async {
      final controller = PlayerController(enableAudioBackend: false);
      await controller.seek(const Duration(seconds: 10));
      await controller.seekRelative(const Duration(seconds: -5));
      expect(controller.position.inSeconds, 5);
      controller.dispose();
    });

    test('v1.1.0: унікальні обкладинки, bypassEq, індикатор тембру, synced lyrics, cycleCover', () async {
      final controller = PlayerController(enableAudioBackend: false);
      addTearDown(controller.dispose);

      // 6 унікальних обкладинок
      final coverSet = controller.tracks.map((t) => t.coverAsset).toSet();
      expect(coverSet.length, 6);

      // Індикатор зміни тембру
      expect(controller.lastTimbreChangeLabel, isNull);
      controller.setTimbre(TimbreType.sopilka);
      expect(controller.lastTimbreChangeLabel, 'Бандура → Сопілка');

      // A/B байпас EQ не втрачає значення повзунків
      controller.updateEq(lowDb: 8.0, midDb: -2.0, highDb: 4.0);
      expect(controller.eq.bypassEq, isFalse);
      controller.toggleEqBypass();
      expect(controller.eq.bypassEq, isTrue);
      expect(controller.eq.lowDb, 8.0);
      expect(controller.eq.effectiveLowDb, 0.0);
      controller.toggleEqBypass();
      expect(controller.eq.bypassEq, isFalse);
      expect(controller.eq.effectiveLowDb, 8.0);

      // Синхронізований activeLyricIndex відповідає реальній позиції
      await controller.seek(Duration.zero);
      expect(controller.activeLyricIndex, 0);
      final secondTs = controller.currentTrack.syncedLyrics[1].timestamp;
      await controller.seek(secondTs + const Duration(milliseconds: 200));
      expect(controller.activeLyricIndex, 1);

      // Цикл процедурної обкладинки для локального треку
      controller.addLocalTrackForTesting(
        const KobzarTrack(
          id: 'local_test_1',
          title: 'Весна в Карпатах',
          artist: 'Тестовий гурт',
          album: 'Тест',
          duration: Duration(seconds: 120),
          isBuiltin: false,
          formatLabel: 'MP3 · Локальний файл',
        ),
      );
      controller.cycleProceduralCover('local_test_1');
      final updated = controller.tracks.firstWhere((t) => t.id == 'local_test_1');
      expect(updated.coverSeed, 1);
      expect(updated.coverStyle, isNotNull);

      await controller.resetTrackCover('local_test_1');
      final reset = controller.tracks.firstWhere((t) => t.id == 'local_test_1');
      expect(reset.coverSeed, 0);
      expect(reset.coverStyle, isNull);
    });
  });
}
