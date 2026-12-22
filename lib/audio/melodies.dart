import 'dart:math' as math;

import '../models/track.dart';

/// Роль голосу у поліфонічному аранжуванні.
enum VoiceRole { melody, harmony, bass, perc }

/// Одна нота або удар у партитурі мелодії.
class NoteEvent {
  const NoteEvent({
    required this.startBeat,
    required this.durationBeats,
    required this.midi,
    required this.velocity,
    required this.role,
    this.pan = 0.0,
  });

  final double startBeat;
  final double durationBeats;
  final int midi;
  final double velocity;
  final VoiceRole role;
  final double pan;

  double get frequencyHz => 440.0 * math.pow(2.0, (midi - 69) / 12.0);
}

/// Повна партитура української мелодії для синтезатора.
class MelodyScore {
  const MelodyScore({
    required this.id,
    required this.bpm,
    required this.beatsPerBar,
    required this.totalBeats,
    required this.events,
  });

  final String id;
  final double bpm;
  final int beatsPerBar;
  final double totalBeats;
  final List<NoteEvent> events;

  double get durationSeconds => totalBeats * 60.0 / bpm;

  Duration get duration =>
      Duration(milliseconds: (durationSeconds * 1000).round());
}

const String kBuiltinWavFormatLabel = '44.1 kHz · 16-bit · Stereo WAV';

/// Допоміжний конструктор синхронізованої мітки часу від долі/такту партитури.
LyricLine _beatLine(String melodyId, double beat, String text) {
  final bpm = kMelodyScores[melodyId]!.bpm;
  final ms = (beat * 60000.0 / bpm).round();
  return LyricLine(timestamp: Duration(milliseconds: ms), text: text);
}

/// Вбудовані українські мелодії з реальними партитурами та синхронізованими текстами.
final List<KobzarTrack> kBuiltinTracks = <KobzarTrack>[
  KobzarTrack(
    id: 'shchedryk',
    melodyId: 'shchedryk',
    title: 'Щедрик',
    artist: 'Микола Леонтович · Народна',
    album: 'Зимова ніч',
    duration: kMelodyScores['shchedryk']!.duration,
    isBuiltin: true,
    formatLabel: kBuiltinWavFormatLabel,
    coverAsset: 'assets/covers/shchedryk.jpg',
    bpm: 138,
    timeSignature: '3/4',
    musicalKey: 'Gm',
    lyricsSource: LyricsSource.builtin,
    description:
        'Знаменита українська щедрівка з упізнаваним чотиринотним мотивом.',
    lyrics: const <String>[
      'Щедрик, щедрик, щедрівочка,',
      'Прилетіла ластівочка,',
      'Стала собі щебетати,',
      'Господаря викликати:',
      '',
      '«Вийди, вийди, господарю,',
      'Подивися на кошару,',
      'Там овечки покотились,',
      'А ягнички народились.»',
      '',
      'Щедрик, щедрик, щедрівочка,',
      'Прилетіла ластівочка.',
    ],
    syncedLyrics: <LyricLine>[
      _beatLine('shchedryk', 0.0, 'Щедрик, щедрик, щедрівочка,'),
      _beatLine('shchedryk', 6.0, 'Прилетіла ластівочка,'),
      _beatLine('shchedryk', 12.0, 'Стала собі щебетати,'),
      _beatLine('shchedryk', 18.0, 'Господаря викликати:'),
      _beatLine('shchedryk', 24.0, '«Вийди, вийди, господарю,'),
      _beatLine('shchedryk', 30.0, 'Подивися на кошару,'),
      _beatLine('shchedryk', 36.0, 'Там овечки покотились,'),
      _beatLine('shchedryk', 42.0, 'А ягнички народились.»'),
      _beatLine('shchedryk', 48.0, 'Щедрик, щедрик, щедрівочка,'),
      _beatLine('shchedryk', 54.0, 'Прилетіла ластівочка.'),
    ],
  ),
  KobzarTrack(
    id: 'kalyna',
    melodyId: 'kalyna',
    title: 'Ой у лузі червона калина',
    artist: 'Степан Чарнецький · Народна',
    album: 'Степ і Воля',
    duration: kMelodyScores['kalyna']!.duration,
    isBuiltin: true,
    formatLabel: kBuiltinWavFormatLabel,
    coverAsset: 'assets/covers/kalyna.jpg',
    bpm: 108,
    timeSignature: '2/4',
    musicalKey: 'Em',
    lyricsSource: LyricsSource.builtin,
    description: 'Стрілецька пісня, що стала символом незламності та єдності.',
    lyrics: const <String>[
      'Ой у лузі червона калина похилилася,',
      'Чогось наша славна Україна зажурилася.',
      'А ми тую червону калину підіймемо,',
      'А ми нашу славну Україну, гей-гей, розвеселимо!',
      '',
      'А ми тую червону калину підіймемо,',
      'А ми нашу славну Україну, гей-гей, розвеселимо!',
    ],
    syncedLyrics: <LyricLine>[
      _beatLine('kalyna', 0.0, 'Ой у лузі червона калина похилилася,'),
      _beatLine('kalyna', 8.0, 'Чогось наша славна Україна зажурилася.'),
      _beatLine('kalyna', 16.0, 'А ми тую червону калину підіймемо,'),
      _beatLine('kalyna', 24.0, 'А ми нашу славну Україну, гей-гей, розвеселимо!'),
      _beatLine('kalyna', 32.0, 'А ми тую червону калину підіймемо,'),
      _beatLine('kalyna', 40.0, 'А ми нашу славну Україну, гей-гей, розвеселимо!'),
    ],
  ),
  KobzarTrack(
    id: 'nich',
    melodyId: 'nich',
    title: 'Ніч яка місячна',
    artist: 'Михайло Старицький · Микола Лисенко',
    album: 'Зимова ніч',
    duration: kMelodyScores['nich']!.duration,
    isBuiltin: true,
    formatLabel: kBuiltinWavFormatLabel,
    coverAsset: 'assets/covers/nich.jpg',
    bpm: 84,
    timeSignature: '3/4',
    musicalKey: 'Am',
    lyricsSource: LyricsSource.builtin,
    description: 'Лірична пісня-романс про тиху українську зоряну ніч.',
    lyrics: const <String>[
      'Ніч яка місячна, зоряна, ясная,',
      'Видно, хоч голки збирай.',
      'Вийди, коханая, працею зморена,',
      'Хоч на хвилиночку в гай.',
      '',
      'Сядемо вкупочці тут під калиною —',
      'І над панами я пан!',
      'Глянь, моя рибонько, — срібною хвилею',
      'Стелиться в полі туман.',
    ],
    syncedLyrics: <LyricLine>[
      _beatLine('nich', 0.0, 'Ніч яка місячна, зоряна, ясная,'),
      _beatLine('nich', 6.0, 'Видно, хоч голки збирай.'),
      _beatLine('nich', 12.0, 'Вийди, коханая, працею зморена,'),
      _beatLine('nich', 18.0, 'Хоч на хвилиночку в гай.'),
      _beatLine('nich', 21.0, 'Сядемо вкупочці тут під калиною —'),
      _beatLine('nich', 27.0, 'І над панами я пан!'),
      _beatLine('nich', 30.0, 'Глянь, моя рибонько, — срібною хвилею'),
      _beatLine('nich', 36.0, 'Стелиться в полі туман.'),
    ],
  ),
  KobzarTrack(
    id: 'kozak',
    melodyId: 'kozak',
    title: 'Їхав козак за Дунай',
    artist: 'Семен Климовський · Народна',
    album: 'Козацькі шляхи',
    duration: kMelodyScores['kozak']!.duration,
    isBuiltin: true,
    formatLabel: kBuiltinWavFormatLabel,
    coverAsset: 'assets/covers/kozak.jpg',
    bpm: 104,
    timeSignature: '2/4',
    musicalKey: 'Am',
    lyricsSource: LyricsSource.builtin,
    description: 'Класична козацька дума-романс про прощання перед далеким походом.',
    lyrics: const <String>[
      'Їхав козак за Дунай,',
      'Сказав: «Дівчино, прощай!',
      'Ти, конику вороненький,',
      'Неси та гуляй!»',
      '',
      '«Постій, постій, козаче,',
      'Твоя дівчина плаче!',
      'З ким ти мене покидаєш,',
      'Тільки подумай!»',
      '',
      '«Білих ручок не ламай,',
      'Ясних очей не стирай,',
      'Мене з війни із славою',
      'К собі ожидай!»',
    ],
    syncedLyrics: <LyricLine>[
      _beatLine('kozak', 0.0, 'Їхав козак за Дунай,'),
      _beatLine('kozak', 4.0, 'Сказав: «Дівчино, прощай!'),
      _beatLine('kozak', 8.0, 'Ти, конику вороненький,'),
      _beatLine('kozak', 12.0, 'Неси та гуляй!»'),
      _beatLine('kozak', 16.0, '«Постій, постій, козаче,'),
      _beatLine('kozak', 20.0, 'Твоя дівчина плаче!'),
      _beatLine('kozak', 24.0, 'З ким ти мене покидаєш,'),
      _beatLine('kozak', 28.0, 'Тільки подумай!»'),
      _beatLine('kozak', 32.0, '«Білих ручок не ламай,'),
      _beatLine('kozak', 36.0, 'Ясних очей не стирай,'),
      _beatLine('kozak', 40.0, 'Мене з війни із славою'),
      _beatLine('kozak', 44.0, 'К собі ожидай!»'),
    ],
  ),
  KobzarTrack(
    id: 'pidmanula',
    melodyId: 'pidmanula',
    title: 'Ти ж мене підманула',
    artist: 'Українська народна пісня',
    album: 'Веселий ярмарок',
    duration: kMelodyScores['pidmanula']!.duration,
    isBuiltin: true,
    formatLabel: kBuiltinWavFormatLabel,
    coverAsset: 'assets/covers/pidmanula.jpg',
    bpm: 126,
    timeSignature: '2/4',
    musicalKey: 'Dm',
    lyricsSource: LyricsSource.builtin,
    description: 'Жартівлива народна пісня у жвавому танцювальному темпі.',
    lyrics: const <String>[
      'Ти казала в понеділок',
      'Підем разом по барвінок.',
      'Я прийшов, тебе нема —',
      'Підманула-підвела!',
      '',
      'Ти ж мене підманула,',
      'Ти ж мене підвела,',
      'Ти ж мене, молодого,',
      'З ума-розуму звела!',
      '',
      'Ти казала у вівторок',
      'Поцілуєш разів сорок.',
      'Я прийшов, тебе нема —',
      'Підманула-підвела!',
    ],
    syncedLyrics: <LyricLine>[
      _beatLine('pidmanula', 0.0, 'Ти казала в понеділок'),
      _beatLine('pidmanula', 4.0, 'Підем разом по барвінок.'),
      _beatLine('pidmanula', 8.0, 'Я прийшов, тебе нема —'),
      _beatLine('pidmanula', 12.0, 'Підманула-підвела!'),
      _beatLine('pidmanula', 16.0, 'Ти ж мене підманула,'),
      _beatLine('pidmanula', 20.0, 'Ти ж мене підвела,'),
      _beatLine('pidmanula', 24.0, 'Ти ж мене, молодого,'),
      _beatLine('pidmanula', 28.0, 'З ума-розуму звела!'),
      _beatLine('pidmanula', 32.0, 'Ти казала у вівторок'),
      _beatLine('pidmanula', 36.0, 'Поцілуєш разів сорок.'),
      _beatLine('pidmanula', 40.0, 'Я прийшов, тебе нема —'),
      _beatLine('pidmanula', 44.0, 'Підманула-підвела!'),
    ],
  ),
  KobzarTrack(
    id: 'rozpryahaite',
    melodyId: 'rozpryahaite',
    title: 'Розпрягайте, хлопці, коней',
    artist: 'Українська народна пісня',
    album: 'Козацькі шляхи',
    duration: kMelodyScores['rozpryahaite']!.duration,
    isBuiltin: true,
    formatLabel: kBuiltinWavFormatLabel,
    coverAsset: 'assets/covers/rozpriahaite.jpg',
    bpm: 118,
    timeSignature: '4/4',
    musicalKey: 'Em',
    lyricsSource: LyricsSource.builtin,
    description: 'Широка степова пісня про козацький привал і кохання.',
    lyrics: const <String>[
      'Розпрягайте, хлопці, коней',
      'Та й лягайте спочивать,',
      'А я піду в сад зелений',
      'В сад криниченьку копать.',
      '',
      'Копав, копав криниченьку',
      'У зеленому саду.',
      'Чи не вийде дівчинонька',
      'Рано-вранці по воду?',
      '',
      'Вийшла, вийшла дівчинонька',
      'В сад зелений воду брать,',
      'А за нею козаченько',
      'Веде коня напувать.',
    ],
    syncedLyrics: <LyricLine>[
      _beatLine('rozpryahaite', 0.0, 'Розпрягайте, хлопці, коней'),
      _beatLine('rozpryahaite', 4.0, 'Та й лягайте спочивать,'),
      _beatLine('rozpryahaite', 8.0, 'А я піду в сад зелений'),
      _beatLine('rozpryahaite', 12.0, 'В сад криниченьку копать.'),
      _beatLine('rozpryahaite', 16.0, 'Копав, копав криниченьку'),
      _beatLine('rozpryahaite', 20.0, 'У зеленому саду.'),
      _beatLine('rozpryahaite', 24.0, 'Чи не вийде дівчинонька'),
      _beatLine('rozpryahaite', 28.0, 'Рано-вранці по воду?'),
      _beatLine('rozpryahaite', 32.0, 'Вийшла, вийшла дівчинонька'),
      _beatLine('rozpryahaite', 36.0, 'В сад зелений воду брать,'),
      _beatLine('rozpryahaite', 40.0, 'А за нею козаченько'),
      _beatLine('rozpryahaite', 44.0, 'Веде коня напувать.'),
    ],
  ),
];

/// Повні згенеровані партитури всіх 6 українських мелодій.
final Map<String, MelodyScore> kMelodyScores = <String, MelodyScore>{
  'shchedryk': _buildShchedryk(),
  'kalyna': _buildKalyna(),
  'nich': _buildNich(),
  'kozak': _buildKozak(),
  'pidmanula': _buildPidmanula(),
  'rozpryahaite': _buildRozpryahaite(),
};

/// Додає акордовий перебір (арпеджіо) та бас до такту.
void _addChordBar(
  List<NoteEvent> events, {
  required double startBeat,
  required int beats,
  required int bassMidi,
  required List<int> chordMidi,
  double arpVel = 0.24,
  double bassVel = 0.42,
  bool waltz = false,
  bool withPerc = true,
}) {
  events.add(
    NoteEvent(
      startBeat: startBeat,
      durationBeats: beats.toDouble() * 0.92,
      midi: bassMidi,
      velocity: bassVel,
      role: VoiceRole.bass,
      pan: -0.15,
    ),
  );

  if (waltz) {
    // 3/4 вальсовий акомпанемент
    for (var b = 1; b < beats; b++) {
      for (var i = 0; i < chordMidi.length; i++) {
        events.add(
          NoteEvent(
            startBeat: startBeat + b + i * 0.04,
            durationBeats: 0.72,
            midi: chordMidi[i],
            velocity: arpVel * (b == 1 ? 1.0 : 0.85),
            role: VoiceRole.harmony,
            pan: i.isEven ? -0.35 : 0.35,
          ),
        );
      }
    }
    if (withPerc) {
      events.add(
        NoteEvent(
          startBeat: startBeat,
          durationBeats: 0.25,
          midi: 40,
          velocity: 0.16,
          role: VoiceRole.perc,
        ),
      );
      events.add(
        NoteEvent(
          startBeat: startBeat + 1.0,
          durationBeats: 0.15,
          midi: 68,
          velocity: 0.09,
          role: VoiceRole.perc,
        ),
      );
      events.add(
        NoteEvent(
          startBeat: startBeat + 2.0,
          durationBeats: 0.15,
          midi: 68,
          velocity: 0.07,
          role: VoiceRole.perc,
        ),
      );
    }
  } else {
    final stepCount = beats * 2;
    for (var s = 0; s < stepCount; s++) {
      final note = chordMidi[s % chordMidi.length];
      events.add(
        NoteEvent(
          startBeat: startBeat + s * 0.5,
          durationBeats: 0.58,
          midi: note,
          velocity: arpVel * (s.isEven ? 1.0 : 0.78),
          role: VoiceRole.harmony,
          pan: (s.isEven ? -0.32 : 0.32),
        ),
      );
    }
    if (withPerc) {
      events.add(
        NoteEvent(
          startBeat: startBeat,
          durationBeats: 0.22,
          midi: 42,
          velocity: 0.18,
          role: VoiceRole.perc,
        ),
      );
      if (beats >= 4) {
        events.add(
          NoteEvent(
            startBeat: startBeat + 2.0,
            durationBeats: 0.18,
            midi: 48,
            velocity: 0.14,
            role: VoiceRole.perc,
          ),
        );
      } else {
        events.add(
          NoteEvent(
            startBeat: startBeat + 1.0,
            durationBeats: 0.14,
            midi: 64,
            velocity: 0.10,
            role: VoiceRole.perc,
          ),
        );
      }
    }
  }
}

void _addMelody(
  List<NoteEvent> events,
  List<(double, double, int, double)> notes, {
  double pan = 0.08,
  int transpose = 0,
}) {
  for (final n in notes) {
    events.add(
      NoteEvent(
        startBeat: n.$1,
        durationBeats: n.$2,
        midi: n.$3 + transpose,
        velocity: n.$4,
        role: VoiceRole.melody,
        pan: pan,
      ),
    );
  }
}

// 1. «Щедрик» — Gm, 3/4, 138 BPM (20 тактів = 60 долей ≈ 26.1 с)
MelodyScore _buildShchedryk() {
  final events = <NoteEvent>[];
  const bpm = 138.0;
  const bars = 20;

  // Знаменитий 4-нотний остінатний мотив: Bb4 - A4 - Bb4 - G4
  void ostinato(double barStart, {int transpose = 0, double vel = 0.62}) {
    _addMelody(events, <(double, double, int, double)>[
      (barStart + 0.0, 0.92, 70, vel),
      (barStart + 1.0, 0.45, 69, vel * 0.88),
      (barStart + 1.5, 0.45, 70, vel * 0.92),
      (barStart + 2.0, 0.92, 67, vel * 0.90),
    ], transpose: transpose);
  }

  for (var bar = 0; bar < bars; bar++) {
    final start = bar * 3.0;
    final bass = switch (bar % 4) {
      0 => 43, // G2
      1 => 41, // F2
      2 => 39, // Eb2
      _ => 38, // D2
    };
    final chord = switch (bar % 4) {
      0 => const <int>[55, 58, 62], // Gm
      1 => const <int>[53, 57, 60], // F
      2 => const <int>[55, 58, 63], // Eb
      _ => const <int>[54, 57, 62], // D
    };

    if (bar >= 2) {
      _addChordBar(
        events,
        startBeat: start,
        beats: 3,
        bassMidi: bass,
        chordMidi: chord,
        arpVel: bar >= 8 && bar < 16 ? 0.25 : 0.18,
        bassVel: bar >= 4 ? 0.36 : 0.22,
        waltz: true,
        withPerc: bar >= 4,
      );
    }

    // Основна мелодія
    if (bar < 4) {
      ostinato(start, vel: bar < 2 ? 0.56 : 0.64);
    } else if (bar < 8) {
      ostinato(start, vel: 0.60);
      // Другий голос вище на терцію/квінту
      final upper = switch (bar - 4) {
        0 => <(double, double, int, double)>[
          (start, 2.8, 74, 0.46), // D5
        ],
        1 => <(double, double, int, double)>[
          (start, 2.8, 72, 0.46), // C5
        ],
        2 => <(double, double, int, double)>[
          (start, 2.8, 70, 0.46), // Bb4
        ],
        _ => <(double, double, int, double)>[
          (start, 2.8, 69, 0.46), // A4
        ],
      };
      _addMelody(events, upper, pan: -0.22);
    } else if (bar < 12) {
      // Кульмінаційна фраза вгору
      final phrase = switch (bar - 8) {
        0 => <(double, double, int, double)>[
          (start, 0.9, 74, 0.68),
          (start + 1.0, 0.45, 72, 0.62),
          (start + 1.5, 0.45, 74, 0.64),
          (start + 2.0, 0.9, 70, 0.65),
        ],
        1 => <(double, double, int, double)>[
          (start, 0.9, 75, 0.68),
          (start + 1.0, 0.45, 74, 0.62),
          (start + 1.5, 0.45, 75, 0.64),
          (start + 2.0, 0.9, 72, 0.65),
        ],
        2 => <(double, double, int, double)>[
          (start, 0.9, 79, 0.72),
          (start + 1.0, 0.45, 77, 0.66),
          (start + 1.5, 0.45, 75, 0.64),
          (start + 2.0, 0.9, 74, 0.68),
        ],
        _ => <(double, double, int, double)>[
          (start, 0.9, 74, 0.66),
          (start + 1.0, 0.45, 72, 0.60),
          (start + 1.5, 0.45, 70, 0.58),
          (start + 2.0, 0.9, 69, 0.62),
        ],
      };
      _addMelody(events, phrase, pan: 0.14);
      ostinato(start, transpose: -12, vel: 0.36);
    } else if (bar < 16) {
      // Дзвінке повторення на октаву вище
      ostinato(start, transpose: 12, vel: 0.58);
      ostinato(start, vel: 0.46);
    } else if (bar < 19) {
      ostinato(start, vel: 0.58 - (bar - 16) * 0.08);
    } else {
      // Фінальний акорд Gm
      _addMelody(events, <(double, double, int, double)>[
        (start, 2.9, 67, 0.62),
        (start, 2.9, 70, 0.48),
        (start, 2.9, 74, 0.52),
      ]);
    }
  }

  return MelodyScore(
    id: 'shchedryk',
    bpm: bpm,
    beatsPerBar: 3,
    totalBeats: bars * 3.0,
    events: events,
  );
}

// 2. «Ой у лузі червона калина» — Em, 2/4, 108 BPM (24 такти = 48 долей ≈ 26.7 с)
MelodyScore _buildKalyna() {
  final events = <NoteEvent>[];
  const bpm = 108.0;
  const bars = 24;

  final chords = <(int, List<int>)>[
    (40, [52, 55, 59]), // Em
    (40, [52, 55, 59]),
    (43, [55, 59, 62]), // G
    (47, [54, 59, 63]), // B7
    (40, [52, 55, 59]), // Em
    (45, [52, 57, 60]), // Am
    (47, [54, 59, 63]), // B7
    (40, [52, 55, 59]), // Em
  ];

  for (var bar = 0; bar < bars; bar++) {
    final c = chords[bar % chords.length];
    _addChordBar(
      events,
      startBeat: bar * 2.0,
      beats: 2,
      bassMidi: c.$1,
      chordMidi: c.$2,
      arpVel: 0.25,
      bassVel: 0.44,
      withPerc: true,
    );
  }

  // Основна героїчна мелодія (16 тактів + повторення приспіву 8 тактів)
  final melody = <(double, double, int, double)>[
    // Фраза 1: «Ой у лузі червона калина похилилася»
    (0.0, 0.5, 59, 0.68),
    (0.5, 0.5, 64, 0.70),
    (1.0, 0.5, 67, 0.72),
    (1.5, 0.5, 67, 0.70),
    (2.0, 0.75, 66, 0.70),
    (2.75, 0.25, 64, 0.64),
    (3.0, 1.0, 64, 0.68),
    (4.0, 0.5, 67, 0.70),
    (4.5, 0.5, 69, 0.72),
    (5.0, 0.5, 71, 0.74),
    (5.5, 0.5, 71, 0.70),
    (6.0, 0.75, 69, 0.70),
    (6.75, 0.25, 67, 0.64),
    (7.0, 0.9, 66, 0.68),

    // Фраза 2: «Чогось наша славна Україна зажурилася»
    (8.0, 0.5, 64, 0.68),
    (8.5, 0.5, 67, 0.70),
    (9.0, 0.5, 71, 0.74),
    (9.5, 0.5, 71, 0.72),
    (10.0, 0.75, 69, 0.72),
    (10.75, 0.25, 67, 0.66),
    (11.0, 0.9, 69, 0.70),
    (12.0, 0.5, 66, 0.68),
    (12.5, 0.5, 69, 0.70),
    (13.0, 0.5, 67, 0.70),
    (13.5, 0.5, 66, 0.66),
    (14.0, 0.75, 64, 0.70),
    (14.75, 0.25, 62, 0.62),
    (15.0, 0.9, 64, 0.72),

    // Приспів 1: «А ми тую червону калину підіймемо»
    (16.0, 0.5, 71, 0.76),
    (16.5, 0.5, 71, 0.74),
    (17.0, 0.5, 72, 0.76),
    (17.5, 0.5, 71, 0.72),
    (18.0, 0.75, 69, 0.74),
    (18.75, 0.25, 67, 0.66),
    (19.0, 0.9, 67, 0.72),
    (20.0, 0.5, 67, 0.72),
    (20.5, 0.5, 67, 0.70),
    (21.0, 0.5, 69, 0.74),
    (21.5, 0.5, 67, 0.70),
    (22.0, 0.75, 66, 0.72),
    (22.75, 0.25, 64, 0.64),
    (23.0, 0.9, 59, 0.70),

    // Приспів 2: «А ми нашу славну Україну, гей-гей, розвеселимо!»
    (24.0, 0.5, 64, 0.72),
    (24.5, 0.5, 67, 0.74),
    (25.0, 0.5, 71, 0.76),
    (25.5, 0.5, 71, 0.74),
    (26.0, 0.75, 72, 0.76),
    (26.75, 0.25, 71, 0.68),
    (27.0, 0.9, 69, 0.72),
    (28.0, 0.5, 69, 0.72),
    (28.5, 0.5, 67, 0.70),
    (29.0, 0.5, 66, 0.70),
    (29.5, 0.5, 64, 0.68),
    (30.0, 0.75, 66, 0.72),
    (30.75, 0.25, 64, 0.66),
    (31.0, 0.9, 64, 0.74),

    // Урочистий повтор приспіву октавою вище / з підголоском
    (32.0, 0.5, 71, 0.78),
    (32.5, 0.5, 71, 0.76),
    (33.0, 0.5, 72, 0.78),
    (33.5, 0.5, 71, 0.74),
    (34.0, 0.75, 69, 0.76),
    (34.75, 0.25, 67, 0.68),
    (35.0, 0.9, 67, 0.74),
    (36.0, 0.5, 67, 0.74),
    (36.5, 0.5, 69, 0.76),
    (37.0, 0.5, 71, 0.78),
    (37.5, 0.5, 69, 0.72),
    (38.0, 0.75, 66, 0.74),
    (38.75, 0.25, 64, 0.66),
    (39.0, 0.9, 59, 0.70),
    (40.0, 0.5, 64, 0.74),
    (40.5, 0.5, 67, 0.76),
    (41.0, 0.5, 71, 0.78),
    (41.5, 0.5, 71, 0.76),
    (42.0, 0.75, 72, 0.78),
    (42.75, 0.25, 71, 0.70),
    (43.0, 0.9, 69, 0.74),
    (44.0, 0.5, 67, 0.74),
    (44.5, 0.5, 66, 0.72),
    (45.0, 0.5, 64, 0.70),
    (45.5, 0.5, 62, 0.66),
    (46.0, 1.9, 64, 0.76),
  ];

  _addMelody(events, melody);
  // Легкий підголосок на фіналі
  _addMelody(
    events,
    melody
        .where((e) => e.$1 >= 32.0)
        .map((e) => (e.$1, e.$2, e.$3 - 5, e.$4 * 0.45))
        .toList(),
    pan: -0.25,
  );

  return MelodyScore(
    id: 'kalyna',
    bpm: bpm,
    beatsPerBar: 2,
    totalBeats: bars * 2.0,
    events: events,
  );
}

// 3. «Ніч яка місячна» — Am, 3/4, 84 BPM (14 тактів = 42 долі ≈ 30.0 с)
MelodyScore _buildNich() {
  final events = <NoteEvent>[];
  const bpm = 84.0;
  const bars = 14;

  final chords = <(int, List<int>)>[
    (45, [57, 60, 64]), // Am
    (45, [57, 60, 64]),
    (50, [57, 62, 65]), // Dm
    (50, [57, 62, 65]),
    (40, [56, 59, 64]), // E7
    (40, [56, 59, 64]),
    (45, [57, 60, 64]), // Am
    (48, [55, 60, 64]), // C
    (43, [55, 59, 62]), // G
    (48, [55, 60, 64]), // C
    (50, [57, 62, 65]), // Dm
    (45, [57, 60, 64]), // Am
    (40, [56, 59, 64]), // E7
    (45, [57, 60, 64]), // Am
  ];

  for (var bar = 0; bar < bars; bar++) {
    final c = chords[bar];
    _addChordBar(
      events,
      startBeat: bar * 3.0,
      beats: 3,
      bassMidi: c.$1,
      chordMidi: c.$2,
      arpVel: 0.22,
      bassVel: 0.34,
      waltz: true,
      withPerc: false,
    );
  }

  final melody = <(double, double, int, double)>[
    // Ніч яка місячна, зоряна, ясная
    (0.0, 1.0, 69, 0.64),
    (1.0, 0.5, 68, 0.58),
    (1.5, 0.5, 69, 0.60),
    (2.0, 1.0, 72, 0.66),
    (3.0, 1.5, 71, 0.66),
    (4.5, 0.5, 69, 0.58),
    (5.0, 1.0, 64, 0.60),
    // Видно, хоч голки збирай
    (6.0, 1.0, 65, 0.62),
    (7.0, 1.0, 69, 0.66),
    (8.0, 1.0, 74, 0.70),
    (9.0, 1.5, 72, 0.66),
    (10.5, 0.5, 71, 0.60),
    (11.0, 1.0, 69, 0.62),
    // Вийди, коханая, працею зморена
    (12.0, 1.0, 71, 0.66),
    (13.0, 1.0, 68, 0.62),
    (14.0, 1.0, 64, 0.62),
    (15.0, 1.5, 68, 0.64),
    (16.5, 0.5, 71, 0.62),
    (17.0, 1.0, 74, 0.68),
    // Хоч на хвилиночку в гай
    (18.0, 2.0, 72, 0.68),
    (20.0, 1.0, 69, 0.64),
    (21.0, 1.0, 72, 0.66),
    (22.0, 1.0, 76, 0.72),
    (23.0, 1.0, 74, 0.68),
    (24.0, 1.0, 74, 0.66),
    (25.0, 1.0, 72, 0.64),
    (26.0, 1.0, 71, 0.64),
    (27.0, 2.0, 72, 0.68),
    (29.0, 1.0, 69, 0.64),
    // Заключна лірична каденція
    (30.0, 1.0, 74, 0.68),
    (31.0, 1.0, 72, 0.66),
    (32.0, 1.0, 69, 0.64),
    (33.0, 1.5, 72, 0.68),
    (34.5, 0.5, 71, 0.62),
    (35.0, 1.0, 69, 0.62),
    (36.0, 1.0, 68, 0.62),
    (37.0, 1.0, 69, 0.64),
    (38.0, 1.0, 71, 0.66),
    (39.0, 2.8, 69, 0.66),
  ];

  _addMelody(events, melody);

  return MelodyScore(
    id: 'nich',
    bpm: bpm,
    beatsPerBar: 3,
    totalBeats: bars * 3.0,
    events: events,
  );
}

// 4. «Їхав козак за Дунай» — Am, 2/4, 104 BPM (24 такти = 48 долей ≈ 27.7 с)
MelodyScore _buildKozak() {
  final events = <NoteEvent>[];
  const bpm = 104.0;
  const bars = 24;

  final chords = <(int, List<int>)>[
    (45, [57, 60, 64]), // Am
    (40, [56, 59, 64]), // E7
    (45, [57, 60, 64]), // Am
    (45, [57, 60, 64]),
    (48, [55, 60, 64]), // C
    (43, [55, 59, 62]), // G
    (48, [55, 60, 64]), // C
    (40, [56, 59, 64]), // E7
  ];

  for (var bar = 0; bar < bars; bar++) {
    final c = chords[bar % chords.length];
    _addChordBar(
      events,
      startBeat: bar * 2.0,
      beats: 2,
      bassMidi: c.$1,
      chordMidi: c.$2,
      arpVel: 0.24,
      bassVel: 0.40,
      withPerc: true,
    );
  }

  final sectionA = <(double, double, int, double)>[
    (0.0, 0.5, 69, 0.70),
    (0.5, 0.5, 69, 0.66),
    (1.0, 0.5, 69, 0.68),
    (1.5, 0.5, 69, 0.64),
    (2.0, 0.75, 68, 0.68),
    (2.75, 0.25, 64, 0.62),
    (3.0, 0.9, 68, 0.66),
    (4.0, 0.5, 69, 0.68),
    (4.5, 0.5, 69, 0.66),
    (5.0, 0.5, 72, 0.72),
    (5.5, 0.5, 71, 0.68),
    (6.0, 1.0, 69, 0.70),
    (7.0, 0.9, 64, 0.62),

    (8.0, 0.5, 72, 0.72),
    (8.5, 0.5, 72, 0.68),
    (9.0, 0.5, 72, 0.72),
    (9.5, 0.5, 72, 0.68),
    (10.0, 0.75, 71, 0.70),
    (10.75, 0.25, 67, 0.64),
    (11.0, 0.9, 71, 0.68),
    (12.0, 0.5, 72, 0.72),
    (12.5, 0.5, 71, 0.68),
    (13.0, 0.5, 69, 0.70),
    (13.5, 0.5, 68, 0.66),
    (14.0, 1.8, 69, 0.72),
  ];

  // Повтор A з розвитком у третю секцію
  final sectionB = sectionA
      .map((e) => (e.$1 + 16.0, e.$2, e.$3 + (e.$1 >= 8.0 ? 0 : 0), e.$4 * 1.03))
      .toList();

  final outro = <(double, double, int, double)>[
    (32.0, 0.5, 76, 0.74),
    (32.5, 0.5, 74, 0.70),
    (33.0, 0.5, 72, 0.72),
    (33.5, 0.5, 71, 0.68),
    (34.0, 0.75, 69, 0.70),
    (34.75, 0.25, 68, 0.66),
    (35.0, 0.9, 64, 0.66),
    (36.0, 0.5, 69, 0.72),
    (36.5, 0.5, 72, 0.74),
    (37.0, 0.5, 71, 0.70),
    (37.5, 0.5, 69, 0.68),
    (38.0, 1.0, 68, 0.70),
    (39.0, 0.9, 64, 0.64),
    (40.0, 0.5, 69, 0.72),
    (40.5, 0.5, 69, 0.68),
    (41.0, 0.5, 72, 0.74),
    (41.5, 0.5, 71, 0.70),
    (42.0, 0.75, 69, 0.72),
    (42.75, 0.25, 68, 0.66),
    (43.0, 0.9, 69, 0.70),
    (44.0, 0.5, 72, 0.70),
    (44.5, 0.5, 71, 0.68),
    (45.0, 0.5, 69, 0.68),
    (45.5, 0.5, 68, 0.66),
    (46.0, 1.9, 69, 0.74),
  ];

  _addMelody(events, sectionA);
  _addMelody(events, sectionB);
  _addMelody(events, outro);

  return MelodyScore(
    id: 'kozak',
    bpm: bpm,
    beatsPerBar: 2,
    totalBeats: bars * 2.0,
    events: events,
  );
}

// 5. «Ти ж мене підманула» — Dm, 2/4, 126 BPM (24 такти = 48 долей ≈ 22.9 с)
MelodyScore _buildPidmanula() {
  final events = <NoteEvent>[];
  const bpm = 126.0;
  const bars = 24;

  final chords = <(int, List<int>)>[
    (50, [57, 62, 65]), // Dm
    (50, [57, 62, 65]),
    (43, [55, 58, 62]), // Gm
    (45, [57, 61, 64]), // A7
    (50, [57, 62, 65]), // Dm
    (48, [55, 60, 64]), // C
    (41, [53, 57, 60]), // F
    (45, [57, 61, 64]), // A7
  ];

  for (var bar = 0; bar < bars; bar++) {
    final c = chords[bar % chords.length];
    _addChordBar(
      events,
      startBeat: bar * 2.0,
      beats: 2,
      bassMidi: c.$1,
      chordMidi: c.$2,
      arpVel: 0.25,
      bassVel: 0.42,
      withPerc: true,
    );
  }

  final verse = <(double, double, int, double)>[
    // Ти казала в понеділок підем разом по барвінок
    (0.0, 0.5, 62, 0.68),
    (0.5, 0.5, 65, 0.66),
    (1.0, 0.5, 69, 0.72),
    (1.5, 0.5, 69, 0.70),
    (2.0, 0.5, 67, 0.68),
    (2.5, 0.5, 65, 0.66),
    (3.0, 0.9, 69, 0.70),
    (4.0, 0.5, 70, 0.72),
    (4.5, 0.5, 69, 0.68),
    (5.0, 0.5, 67, 0.70),
    (5.5, 0.5, 65, 0.66),
    (6.0, 0.5, 64, 0.68),
    (6.5, 0.5, 62, 0.66),
    (7.0, 0.9, 61, 0.64),
    // Я прийшов, тебе нема — підманула, підвела
    (8.0, 0.5, 62, 0.68),
    (8.5, 0.5, 65, 0.68),
    (9.0, 0.5, 69, 0.72),
    (9.5, 0.5, 69, 0.70),
    (10.0, 0.5, 72, 0.74),
    (10.5, 0.5, 70, 0.70),
    (11.0, 0.9, 69, 0.70),
    (12.0, 0.5, 67, 0.70),
    (12.5, 0.5, 65, 0.68),
    (13.0, 0.5, 64, 0.68),
    (13.5, 0.5, 61, 0.66),
    (14.0, 1.8, 62, 0.72),
  ];

  // Приспів (жвавіше та вище)
  final chorus = <(double, double, int, double)>[
    (16.0, 0.5, 74, 0.76),
    (16.5, 0.5, 74, 0.72),
    (17.0, 0.5, 74, 0.74),
    (17.5, 0.5, 72, 0.70),
    (18.0, 0.5, 70, 0.72),
    (18.5, 0.5, 69, 0.70),
    (19.0, 0.9, 69, 0.72),
    (20.0, 0.5, 72, 0.74),
    (20.5, 0.5, 70, 0.70),
    (21.0, 0.5, 69, 0.72),
    (21.5, 0.5, 67, 0.68),
    (22.0, 0.5, 65, 0.70),
    (22.5, 0.5, 64, 0.68),
    (23.0, 0.9, 69, 0.72),

    (24.0, 0.5, 74, 0.78),
    (24.5, 0.5, 74, 0.74),
    (25.0, 0.5, 76, 0.78),
    (25.5, 0.5, 74, 0.74),
    (26.0, 0.5, 72, 0.74),
    (26.5, 0.5, 70, 0.72),
    (27.0, 0.9, 69, 0.74),
    (28.0, 0.5, 67, 0.72),
    (28.5, 0.5, 65, 0.70),
    (29.0, 0.5, 64, 0.68),
    (29.5, 0.5, 61, 0.66),
    (30.0, 1.8, 62, 0.74),

    // Енергійне завершення
    (32.0, 0.5, 69, 0.74),
    (32.5, 0.5, 70, 0.72),
    (33.0, 0.5, 72, 0.76),
    (33.5, 0.5, 74, 0.78),
    (34.0, 0.5, 72, 0.74),
    (34.5, 0.5, 70, 0.72),
    (35.0, 0.9, 69, 0.74),
    (36.0, 0.5, 65, 0.72),
    (36.5, 0.5, 67, 0.72),
    (37.0, 0.5, 69, 0.74),
    (37.5, 0.5, 70, 0.72),
    (38.0, 0.5, 69, 0.72),
    (38.5, 0.5, 67, 0.68),
    (39.0, 0.9, 65, 0.70),
    (40.0, 0.5, 64, 0.70),
    (40.5, 0.5, 65, 0.70),
    (41.0, 0.5, 67, 0.72),
    (41.5, 0.5, 69, 0.74),
    (42.0, 0.5, 67, 0.72),
    (42.5, 0.5, 65, 0.70),
    (43.0, 0.5, 64, 0.68),
    (43.5, 0.5, 61, 0.66),
    (44.0, 0.9, 62, 0.74),
    (45.0, 0.9, 65, 0.70),
    (46.0, 1.9, 62, 0.76),
  ];

  _addMelody(events, verse);
  _addMelody(events, chorus);

  return MelodyScore(
    id: 'pidmanula',
    bpm: bpm,
    beatsPerBar: 2,
    totalBeats: bars * 2.0,
    events: events,
  );
}

// 6. «Розпрягайте, хлопці, коней» — Em, 4/4, 118 BPM (12 тактів = 48 долей ≈ 24.4 с)
MelodyScore _buildRozpryahaite() {
  final events = <NoteEvent>[];
  const bpm = 118.0;
  const bars = 12;

  final chords = <(int, List<int>)>[
    (40, [52, 55, 59]), // Em
    (43, [55, 59, 62]), // G
    (45, [52, 57, 60]), // Am
    (47, [54, 59, 63]), // B7
    (40, [52, 55, 59]), // Em
    (48, [55, 60, 64]), // C
    (43, [55, 59, 62]), // G
    (47, [54, 59, 63]), // B7
    (40, [52, 55, 59]), // Em
    (45, [52, 57, 60]), // Am
    (47, [54, 59, 63]), // B7
    (40, [52, 55, 59]), // Em
  ];

  for (var bar = 0; bar < bars; bar++) {
    final c = chords[bar];
    _addChordBar(
      events,
      startBeat: bar * 4.0,
      beats: 4,
      bassMidi: c.$1,
      chordMidi: c.$2,
      arpVel: 0.23,
      bassVel: 0.42,
      withPerc: true,
    );
  }

  final melody = <(double, double, int, double)>[
    // Розпрягайте, хлопці, коней
    (0.0, 0.5, 64, 0.70),
    (0.5, 0.5, 67, 0.70),
    (1.0, 0.5, 71, 0.74),
    (1.5, 0.5, 71, 0.70),
    (2.0, 1.0, 71, 0.74),
    (3.0, 1.0, 69, 0.70),
    // Та й лягайте спочивать
    (4.0, 0.5, 67, 0.70),
    (4.5, 0.5, 67, 0.68),
    (5.0, 0.5, 71, 0.74),
    (5.5, 0.5, 74, 0.76),
    (6.0, 1.0, 72, 0.72),
    (7.0, 1.0, 71, 0.70),
    // А я піду в сад зелений
    (8.0, 0.5, 69, 0.70),
    (8.5, 0.5, 69, 0.68),
    (9.0, 0.5, 72, 0.74),
    (9.5, 0.5, 71, 0.70),
    (10.0, 1.0, 69, 0.72),
    (11.0, 1.0, 67, 0.68),
    // В сад криниченьку копать
    (12.0, 0.5, 66, 0.70),
    (12.5, 0.5, 64, 0.68),
    (13.0, 0.5, 66, 0.70),
    (13.5, 0.5, 67, 0.72),
    (14.0, 1.9, 64, 0.74),

    // Друга половина (широко, піднесено)
    (16.0, 0.5, 71, 0.76),
    (16.5, 0.5, 71, 0.72),
    (17.0, 0.5, 74, 0.78),
    (17.5, 0.5, 72, 0.74),
    (18.0, 1.0, 71, 0.76),
    (19.0, 1.0, 69, 0.70),

    (20.0, 0.5, 67, 0.72),
    (20.5, 0.5, 71, 0.74),
    (21.0, 0.5, 76, 0.78),
    (21.5, 0.5, 74, 0.74),
    (22.0, 1.0, 72, 0.74),
    (23.0, 1.0, 71, 0.72),

    (24.0, 0.5, 69, 0.72),
    (24.5, 0.5, 71, 0.72),
    (25.0, 0.5, 72, 0.74),
    (25.5, 0.5, 74, 0.76),
    (26.0, 1.0, 71, 0.74),
    (27.0, 1.0, 67, 0.70),

    (28.0, 0.5, 66, 0.70),
    (28.5, 0.5, 69, 0.72),
    (29.0, 0.5, 67, 0.70),
    (29.5, 0.5, 66, 0.68),
    (30.0, 1.9, 64, 0.74),

    // Фінальний куплет із підголоском
    (32.0, 0.5, 64, 0.72),
    (32.5, 0.5, 67, 0.72),
    (33.0, 0.5, 71, 0.76),
    (33.5, 0.5, 74, 0.78),
    (34.0, 1.0, 76, 0.78),
    (35.0, 1.0, 74, 0.74),

    (36.0, 0.5, 72, 0.74),
    (36.5, 0.5, 71, 0.72),
    (37.0, 0.5, 69, 0.72),
    (37.5, 0.5, 67, 0.70),
    (38.0, 1.0, 69, 0.72),
    (39.0, 1.0, 71, 0.72),

    (40.0, 0.5, 69, 0.72),
    (40.5, 0.5, 67, 0.70),
    (41.0, 0.5, 66, 0.70),
    (41.5, 0.5, 64, 0.68),
    (42.0, 1.0, 66, 0.72),
    (43.0, 1.0, 62, 0.68),

    (44.0, 3.8, 64, 0.74),
    (44.0, 3.8, 71, 0.46),
  ];

  _addMelody(events, melody);

  return MelodyScore(
    id: 'rozpryahaite',
    bpm: bpm,
    beatsPerBar: 4,
    totalBeats: bars * 4.0,
    events: events,
  );
}
