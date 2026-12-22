import 'package:material_ui/material_ui.dart';

import 'audio/player_controller.dart';
import 'screens/home_screen.dart';
import 'theme/kobzar_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KobzarApp());
}

/// Кореневий віджет музичного плеєра «Кобзар».
class KobzarApp extends StatefulWidget {
  const KobzarApp({super.key, this.controller, this.autoInit = true});

  final PlayerController? controller;
  final bool autoInit;

  @override
  State<KobzarApp> createState() => _KobzarAppState();
}

class _KobzarAppState extends State<KobzarApp> {
  static final ThemeData _lightTheme = kobzarLightTheme();
  static final ThemeData _darkTheme = kobzarDarkTheme();

  late final PlayerController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? PlayerController();
    if (widget.autoInit) {
      _controller.init();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: _controller.themeModeNotifier,
      builder: (context, themeMode, _) {
        return MaterialApp(
          title: 'Кобзар — Український музичний плеєр',
          debugShowCheckedModeBanner: false,
          themeMode: themeMode,
          theme: _lightTheme,
          darkTheme: _darkTheme,
          home: HomeScreen(controller: _controller),
        );
      },
    );
  }
}
