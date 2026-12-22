import 'package:flutter_test/flutter_test.dart';
import 'package:kobzar/audio/player_controller.dart';
import 'package:kobzar/main.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _setSurfaceSize(
  WidgetTester tester,
  Size size, {
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

void main() {
  group('Kobzar UI', () {
    testWidgets('Desktop 1280x800: вкладки, темна/світла тема, EQ і пошук', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(1280, 800));
      final controller = PlayerController(enableAudioBackend: false);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        KobzarApp(controller: controller, autoInit: false),
      );
      await tester.pumpAndSettle();

      expect(find.text('Кобзар'), findsOneWidget);
      expect(find.text('Щедрик'), findsWidgets);
      expect(find.text('44.1 kHz · 16-bit · Stereo WAV'), findsWidgets);
      expect(tester.takeException(), isNull);

      // Перемикаємо тему на світлу та назад
      expect(controller.isDarkTheme, isTrue);
      await tester.tap(find.byIcon(Icons.light_mode_rounded));
      await tester.pumpAndSettle();
      expect(controller.isDarkTheme, isFalse);
      expect(tester.takeException(), isNull);

      // Пошук мелодії
      await tester.enterText(find.byType(TextField), 'калина');
      await tester.pump(const Duration(milliseconds: 220));
      await tester.pumpAndSettle();
      expect(find.text('Ой у лузі червона калина'), findsOneWidget);
      expect(find.text('Розпрягайте, хлопці, коней'), findsNothing);

      // Очищаємо пошук
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Розпрягайте, хлопці, коней'), findsOneWidget);

      // Фільтр «Улюблені» (порожній стан)
      await tester.tap(find.text('Улюблені (0)'));
      await tester.pumpAndSettle();
      expect(find.text('Немає улюблених треків'), findsOneWidget);
      await tester.tap(find.text('Показати всі'));
      await tester.pumpAndSettle();

      // Вкладка «Текст пісні»: джерело + кнопки пошуку та імпорту .LRC
      await tester.tap(find.text('Текст пісні'));
      await tester.pumpAndSettle();
      expect(find.textContaining('щедрівочка'), findsWidgets);
      expect(find.text('Вбудований'), findsOneWidget);
      expect(find.text('Знайти текст'), findsOneWidget);
      expect(find.text('Імпорт .LRC'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Вкладка «Звук і EQ»: картки тембрів, крива АЧХ, A/B байпас, телеметрія
      await tester.tap(find.text('Звук і EQ'));
      await tester.pumpAndSettle();
      expect(find.text('Тембр інструмента'), findsOneWidget);
      expect(find.text('Бандура'), findsWidgets);
      expect(find.text('Сопілка'), findsOneWidget);
      expect(find.text('Фортепіано'), findsOneWidget);
      expect(find.text('Послухати'), findsNWidgets(3));
      expect(find.text('Обхід EQ (A/B)'), findsOneWidget);
      expect(find.text('Телеметрія / Калібрування'), findsOneWidget);
      expect(find.text('120 Гц'), findsOneWidget);
      expect(find.text('1 кГц'), findsOneWidget);
      expect(find.text('6 кГц'), findsOneWidget);
      expect(find.text('Реверберація / Луна'), findsOneWidget);
      expect(find.text('Плоский'), findsOneWidget);
      expect(find.text('Глибокий бас'), findsOneWidget);
      expect(find.text('Вокал'), findsOneWidget);
      expect(find.text('Акустика'), findsOneWidget);

      // Перемикаємо тембр і перевіряємо індикатор «Тембр змінено: X → Y»
      await tester.ensureVisible(find.text('Сопілка'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сопілка'));
      await tester.pumpAndSettle();
      expect(find.text('Тембр змінено: Бандура → Сопілка'), findsOneWidget);

      // Перемикаємо A/B байпас EQ
      await tester.ensureVisible(find.text('Обхід EQ (A/B)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Обхід EQ (A/B)'));
      await tester.pumpAndSettle();
      expect(controller.eq.bypassEq, isTrue);

      // Перемикаємо пресет і перевіряємо оновлення EQ
      await tester.ensureVisible(find.text('Глибокий бас'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Глибокий бас'));
      await tester.pumpAndSettle();
      expect(controller.eq.lowDb, 7.0);
      expect(controller.eq.presetId, 'deep_bass');

      expect(tester.takeException(), isNull);
    });

    testWidgets('Desktop 960x680: без RenderFlex overflow (у т.ч. Текст і Звук)', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(960, 680));
      final controller = PlayerController(enableAudioBackend: false);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        KobzarApp(controller: controller, autoInit: false),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Текст пісні'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Звук і EQ'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Desktop 960x680 при TextScaler 2.0x: усі вкладки без overflow', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(960, 680), textScale: 2.0);
      final controller = PlayerController(enableAudioBackend: false);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        KobzarApp(controller: controller, autoInit: false),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Текст пісні'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Звук і EQ'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Mobile 360x740 при TextScaler 2.0x: усі вкладки без overflow', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(360, 740), textScale: 2.0);
      final controller = PlayerController(enableAudioBackend: false);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        KobzarApp(controller: controller, autoInit: false),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Переходимо по всіх вкладках нижньої NavigationBar
      await tester.tap(find.text('Список'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Текст'));
      await tester.pumpAndSettle();
      expect(find.text('Знайти текст'), findsOneWidget);
      expect(find.text('Імпорт .LRC'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Звук'));
      await tester.pumpAndSettle();
      expect(find.text('Баси · 120 Гц'), findsOneWidget);
      expect(find.text('Обхід EQ (A/B)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Landscape Mobile 740x360: компактний двоколонковий режим', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(740, 360));
      final controller = PlayerController(enableAudioBackend: false);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        KobzarApp(controller: controller, autoInit: false),
      );
      await tester.pumpAndSettle();
      expect(find.text('Список'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
