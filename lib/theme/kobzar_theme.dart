import 'package:material_ui/material_ui.dart';

/// Серіфний стек для заголовка «Кобзар», назв творів і тексту пісень (офлайн).
const String kSerifFontFamily = 'Liberation Serif';
const List<String> kSerifFontFallback = <String>[
  'DejaVu Serif',
  'Noto Serif',
  'Georgia',
  'Times New Roman',
  'serif',
];

/// Гротескний стек для елементів інтерфейсу (офлайн, без CDN).
const String kSansFontFamily = 'Noto Sans';
const List<String> kSansFontFallback = <String>[
  'Ubuntu',
  'Liberation Sans',
  'DejaVu Sans',
  'Segoe UI',
  'Roboto',
  'sans-serif',
];

/// Табличні цифри для таймкодів, BPM, дБ, RMS, пікових рівнів та частот.
const List<FontFeature> kTabularFigures = <FontFeature>[
  FontFeature.tabularFigures(),
];

/// Брейкпойнти адаптивного макета.
const double kMobileBreakpoint = 640;
const double kDesktopBreakpoint = 960;

/// Мінімальні зони натискання.
const double kMinTouchTargetMobile = 48;
const double kMinTouchTargetDesktop = 32;

/// Уніфікована колірна система «Кобзаря» з правками контрасту WCAG 2.1 AA.
@immutable
class KobzarColors extends ThemeExtension<KobzarColors> {
  const KobzarColors({
    required this.bgCanvas,
    required this.bgSurface,
    required this.bgElevated,
    required this.bgHover,
    required this.bgActiveRow,
    required this.bgDisabled,
    required this.borderSubtle,
    required this.borderStrong,
    required this.borderFocus,
    required this.borderDisabled,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textDisabled,
    required this.textOnAccent,
    required this.accentPrimary,
    required this.accentPrimaryHover,
    required this.accentPrimarySoft,
    required this.accentSecondary,
    required this.accentSecondaryHover,
    required this.accentSecondaryText,
    required this.accentSecondarySoft,
    required this.kalynaRed,
    required this.errorBg,
    required this.success,
    required this.successBg,
    required this.warning,
    required this.warningBg,
    required this.trackRail,
    required this.isDark,
  });

  final Color bgCanvas;
  final Color bgSurface;
  final Color bgElevated;
  final Color bgHover;
  final Color bgActiveRow;
  final Color bgDisabled;
  final Color borderSubtle;
  final Color borderStrong;
  final Color borderFocus;
  final Color borderDisabled;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textDisabled;
  final Color textOnAccent;
  final Color accentPrimary;
  final Color accentPrimaryHover;
  final Color accentPrimarySoft;
  final Color accentSecondary;
  final Color accentSecondaryHover;
  final Color accentSecondaryText;
  final Color accentSecondarySoft;
  final Color kalynaRed;
  final Color errorBg;
  final Color success;
  final Color successBg;
  final Color warning;
  final Color warningBg;
  final Color trackRail;
  final bool isDark;

  /// Темна тема «Карпатська ніч» (із піднятим контрастом trackRail і borderStrong).
  static const KobzarColors dark = KobzarColors(
    bgCanvas: Color(0xFF0B0F19),
    bgSurface: Color(0xFF111827),
    bgElevated: Color(0xFF1A2234),
    bgHover: Color(0xFF222C42),
    bgActiveRow: Color(0xFF26334D),
    bgDisabled: Color(0xFF161D2B),
    borderSubtle: Color(0xFF243044),
    borderStrong: Color(0xFF7389AC),
    borderFocus: Color(0xFFF5C542),
    borderDisabled: Color(0xFF334155),
    textPrimary: Color(0xFFF3F0E8),
    textSecondary: Color(0xFFB4BCC9),
    textMuted: Color(0xFF9AA8BC),
    textDisabled: Color(0xFF64748B),
    textOnAccent: Color(0xFF0B0F19),
    accentPrimary: Color(0xFFEAB308),
    accentPrimaryHover: Color(0xFFF5C542),
    accentPrimarySoft: Color(0xFF2A281A),
    accentSecondary: Color(0xFF60A5FA),
    accentSecondaryHover: Color(0xFF93C5FD),
    accentSecondaryText: Color(0xFF93C5FD),
    accentSecondarySoft: Color(0xFF17253B),
    kalynaRed: Color(0xFFF87171),
    errorBg: Color(0xFF2C1619),
    success: Color(0xFF34D399),
    successBg: Color(0xFF102A22),
    warning: Color(0xFFFBBF24),
    warningBg: Color(0xFF2B2412),
    trackRail: Color(0xFF6B7E9D),
    isDark: true,
  );

  /// Світла тема «Лляний папір» (accentSecondaryText #92400E на теплих поверхнях).
  static const KobzarColors light = KobzarColors(
    bgCanvas: Color(0xFFF5F3EE),
    bgSurface: Color(0xFFFAF9F6),
    bgElevated: Color(0xFFFFFFFF),
    bgHover: Color(0xFFEAE6DC),
    bgActiveRow: Color(0xFFE2DDD1),
    bgDisabled: Color(0xFFECE8DF),
    borderSubtle: Color(0xFFDDD7CA),
    borderStrong: Color(0xFF837B6D),
    borderFocus: Color(0xFF1D4ED8),
    borderDisabled: Color(0xFFC2BBAE),
    textPrimary: Color(0xFF141923),
    textSecondary: Color(0xFF434E5E),
    textMuted: Color(0xFF556070),
    textDisabled: Color(0xFF7B828D),
    textOnAccent: Color(0xFFFFFFFF),
    accentPrimary: Color(0xFF1D4ED8),
    accentPrimaryHover: Color(0xFF1E40AF),
    accentPrimarySoft: Color(0xFFE8EEFC),
    accentSecondary: Color(0xFFB45309),
    accentSecondaryHover: Color(0xFF92400E),
    accentSecondaryText: Color(0xFF92400E),
    accentSecondarySoft: Color(0xFFFBF0E1),
    kalynaRed: Color(0xFFB91C1C),
    errorBg: Color(0xFFFCEAEA),
    success: Color(0xFF166534),
    successBg: Color(0xFFE7F4EC),
    warning: Color(0xFF92400E),
    warningBg: Color(0xFFFBF0E1),
    trackRail: Color(0xFF8F8779),
    isDark: false,
  );

  @override
  KobzarColors copyWith({
    Color? bgCanvas,
    Color? bgSurface,
    Color? bgElevated,
    Color? bgHover,
    Color? bgActiveRow,
    Color? bgDisabled,
    Color? borderSubtle,
    Color? borderStrong,
    Color? borderFocus,
    Color? borderDisabled,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? textDisabled,
    Color? textOnAccent,
    Color? accentPrimary,
    Color? accentPrimaryHover,
    Color? accentPrimarySoft,
    Color? accentSecondary,
    Color? accentSecondaryHover,
    Color? accentSecondaryText,
    Color? accentSecondarySoft,
    Color? kalynaRed,
    Color? errorBg,
    Color? success,
    Color? successBg,
    Color? warning,
    Color? warningBg,
    Color? trackRail,
    bool? isDark,
  }) {
    return KobzarColors(
      bgCanvas: bgCanvas ?? this.bgCanvas,
      bgSurface: bgSurface ?? this.bgSurface,
      bgElevated: bgElevated ?? this.bgElevated,
      bgHover: bgHover ?? this.bgHover,
      bgActiveRow: bgActiveRow ?? this.bgActiveRow,
      bgDisabled: bgDisabled ?? this.bgDisabled,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderStrong: borderStrong ?? this.borderStrong,
      borderFocus: borderFocus ?? this.borderFocus,
      borderDisabled: borderDisabled ?? this.borderDisabled,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      textDisabled: textDisabled ?? this.textDisabled,
      textOnAccent: textOnAccent ?? this.textOnAccent,
      accentPrimary: accentPrimary ?? this.accentPrimary,
      accentPrimaryHover: accentPrimaryHover ?? this.accentPrimaryHover,
      accentPrimarySoft: accentPrimarySoft ?? this.accentPrimarySoft,
      accentSecondary: accentSecondary ?? this.accentSecondary,
      accentSecondaryHover: accentSecondaryHover ?? this.accentSecondaryHover,
      accentSecondaryText: accentSecondaryText ?? this.accentSecondaryText,
      accentSecondarySoft: accentSecondarySoft ?? this.accentSecondarySoft,
      kalynaRed: kalynaRed ?? this.kalynaRed,
      errorBg: errorBg ?? this.errorBg,
      success: success ?? this.success,
      successBg: successBg ?? this.successBg,
      warning: warning ?? this.warning,
      warningBg: warningBg ?? this.warningBg,
      trackRail: trackRail ?? this.trackRail,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  KobzarColors lerp(ThemeExtension<KobzarColors>? other, double t) {
    if (other is! KobzarColors) {
      return this;
    }
    return KobzarColors(
      bgCanvas: Color.lerp(bgCanvas, other.bgCanvas, t) ?? bgCanvas,
      bgSurface: Color.lerp(bgSurface, other.bgSurface, t) ?? bgSurface,
      bgElevated: Color.lerp(bgElevated, other.bgElevated, t) ?? bgElevated,
      bgHover: Color.lerp(bgHover, other.bgHover, t) ?? bgHover,
      bgActiveRow: Color.lerp(bgActiveRow, other.bgActiveRow, t) ?? bgActiveRow,
      bgDisabled: Color.lerp(bgDisabled, other.bgDisabled, t) ?? bgDisabled,
      borderSubtle:
          Color.lerp(borderSubtle, other.borderSubtle, t) ?? borderSubtle,
      borderStrong:
          Color.lerp(borderStrong, other.borderStrong, t) ?? borderStrong,
      borderFocus: Color.lerp(borderFocus, other.borderFocus, t) ?? borderFocus,
      borderDisabled:
          Color.lerp(borderDisabled, other.borderDisabled, t) ?? borderDisabled,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      textDisabled:
          Color.lerp(textDisabled, other.textDisabled, t) ?? textDisabled,
      textOnAccent:
          Color.lerp(textOnAccent, other.textOnAccent, t) ?? textOnAccent,
      accentPrimary:
          Color.lerp(accentPrimary, other.accentPrimary, t) ?? accentPrimary,
      accentPrimaryHover:
          Color.lerp(accentPrimaryHover, other.accentPrimaryHover, t) ??
          accentPrimaryHover,
      accentPrimarySoft:
          Color.lerp(accentPrimarySoft, other.accentPrimarySoft, t) ??
          accentPrimarySoft,
      accentSecondary:
          Color.lerp(accentSecondary, other.accentSecondary, t) ??
          accentSecondary,
      accentSecondaryHover:
          Color.lerp(accentSecondaryHover, other.accentSecondaryHover, t) ??
          accentSecondaryHover,
      accentSecondaryText:
          Color.lerp(accentSecondaryText, other.accentSecondaryText, t) ??
          accentSecondaryText,
      accentSecondarySoft:
          Color.lerp(accentSecondarySoft, other.accentSecondarySoft, t) ??
          accentSecondarySoft,
      kalynaRed: Color.lerp(kalynaRed, other.kalynaRed, t) ?? kalynaRed,
      errorBg: Color.lerp(errorBg, other.errorBg, t) ?? errorBg,
      success: Color.lerp(success, other.success, t) ?? success,
      successBg: Color.lerp(successBg, other.successBg, t) ?? successBg,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningBg: Color.lerp(warningBg, other.warningBg, t) ?? warningBg,
      trackRail: Color.lerp(trackRail, other.trackRail, t) ?? trackRail,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

/// Узгоджена типографіка «Кобзаря» без жодних шрифтів менше `12px`.
class KobzarTypography {
  const KobzarTypography._();

  static TextStyle serif({
    required double size,
    required FontWeight weight,
    required Color color,
    double height = 1.25,
    double letterSpacing = 0,
  }) {
    return TextStyle(
      fontFamily: kSerifFontFamily,
      fontFamilyFallback: kSerifFontFallback,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle sans({
    required double size,
    required FontWeight weight,
    required Color color,
    double height = 1.35,
    double letterSpacing = 0,
    bool tabular = false,
  }) {
    return TextStyle(
      fontFamily: kSansFontFamily,
      fontFamilyFallback: kSansFontFallback,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontFeatures: tabular ? kTabularFigures : null,
    );
  }
}

extension KobzarColorsContext on BuildContext {
  KobzarColors get kobzarColors {
    return Theme.of(this).extension<KobzarColors>() ?? KobzarColors.dark;
  }
}

ThemeData kobzarDarkTheme() => _buildTheme(KobzarColors.dark);

ThemeData kobzarLightTheme() => _buildTheme(KobzarColors.light);

ThemeData _buildTheme(KobzarColors colors) {
  final brightness = colors.isDark ? Brightness.dark : Brightness.light;
  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: colors.accentPrimary,
    onPrimary: colors.textOnAccent,
    secondary: colors.accentSecondary,
    onSecondary: colors.textOnAccent,
    error: colors.kalynaRed,
    onError: colors.textOnAccent,
    surface: colors.bgSurface,
    onSurface: colors.textPrimary,
    surfaceContainerLowest: colors.bgCanvas,
    surfaceContainerLow: colors.bgSurface,
    surfaceContainer: colors.bgElevated,
    surfaceContainerHigh: colors.bgHover,
    surfaceContainerHighest: colors.bgActiveRow,
    outline: colors.borderStrong,
    outlineVariant: colors.borderSubtle,
  );

  final baseTextTheme = TextTheme(
    headlineSmall: KobzarTypography.serif(
      size: 24,
      weight: FontWeight.w600,
      color: colors.textPrimary,
      height: 1.22,
      letterSpacing: -0.2,
    ),
    titleLarge: KobzarTypography.serif(
      size: 20,
      weight: FontWeight.w600,
      color: colors.textPrimary,
      height: 1.2,
      letterSpacing: 0.2,
    ),
    titleMedium: KobzarTypography.sans(
      size: 16,
      weight: FontWeight.w600,
      color: colors.textPrimary,
      height: 1.3,
    ),
    titleSmall: KobzarTypography.sans(
      size: 14,
      weight: FontWeight.w600,
      color: colors.textPrimary,
      height: 1.35,
    ),
    bodyLarge: KobzarTypography.sans(
      size: 15,
      weight: FontWeight.w400,
      color: colors.textPrimary,
      height: 1.45,
    ),
    bodyMedium: KobzarTypography.sans(
      size: 14,
      weight: FontWeight.w400,
      color: colors.textSecondary,
      height: 1.45,
    ),
    bodySmall: KobzarTypography.sans(
      size: 12,
      weight: FontWeight.w400,
      color: colors.textMuted,
      height: 1.35,
    ),
    labelLarge: KobzarTypography.sans(
      size: 14,
      weight: FontWeight.w600,
      color: colors.textPrimary,
      height: 1.2,
      letterSpacing: 0.1,
    ),
    labelMedium: KobzarTypography.sans(
      size: 13,
      weight: FontWeight.w500,
      color: colors.textSecondary,
      height: 1.2,
      letterSpacing: 0.1,
    ),
    labelSmall: KobzarTypography.sans(
      size: 12,
      weight: FontWeight.w500,
      color: colors.textMuted,
      height: 1.25,
      letterSpacing: 0.15,
      tabular: true,
    ),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: colors.bgCanvas,
    canvasColor: colors.bgSurface,
    fontFamily: kSansFontFamily,
    fontFamilyFallback: kSansFontFallback,
    textTheme: baseTextTheme,
    extensions: <ThemeExtension<dynamic>>[colors],
    dividerTheme: DividerThemeData(
      color: colors.borderSubtle,
      thickness: 1,
      space: 1,
    ),
    iconTheme: IconThemeData(color: colors.textSecondary, size: 22),
    focusColor: colors.borderFocus.withValues(alpha: 0.24),
    hoverColor: colors.bgHover,
    splashColor: colors.accentPrimary.withValues(alpha: 0.14),
    highlightColor: colors.accentPrimary.withValues(alpha: 0.08),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: colors.bgElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.borderStrong),
      ),
      textStyle: KobzarTypography.sans(
        size: 12,
        weight: FontWeight.w500,
        color: colors.textPrimary,
      ),
      waitDuration: const Duration(milliseconds: 400),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.bgElevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.borderStrong),
      ),
      titleTextStyle: KobzarTypography.serif(
        size: 20,
        weight: FontWeight.w600,
        color: colors.textPrimary,
      ),
      contentTextStyle: KobzarTypography.sans(
        size: 14,
        weight: FontWeight.w400,
        color: colors.textSecondary,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.bgElevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.borderStrong),
      ),
      textStyle: KobzarTypography.sans(
        size: 14,
        weight: FontWeight.w500,
        color: colors.textPrimary,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.bgSurface,
      indicatorColor: colors.accentPrimarySoft,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return KobzarTypography.sans(
          size: 12,
          weight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? colors.accentPrimary : colors.textSecondary,
          height: 1.15,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 24,
          color: selected ? colors.accentPrimary : colors.textSecondary,
        );
      }),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: colors.accentPrimary,
      inactiveTrackColor: colors.trackRail,
      thumbColor: colors.accentPrimary,
      overlayColor: colors.accentPrimary.withValues(alpha: 0.18),
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.bgElevated,
      hintStyle: KobzarTypography.sans(
        size: 14,
        weight: FontWeight.w400,
        color: colors.textMuted,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.borderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.borderFocus, width: 2),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.textPrimary,
        side: BorderSide(color: colors.borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        textStyle: KobzarTypography.sans(
          size: 14,
          weight: FontWeight.w600,
          color: colors.textPrimary,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.accentPrimary,
        foregroundColor: colors.textOnAccent,
        disabledBackgroundColor: colors.bgDisabled,
        disabledForegroundColor: colors.textDisabled,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        textStyle: KobzarTypography.sans(
          size: 14,
          weight: FontWeight.w600,
          color: colors.textOnAccent,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: colors.bgElevated,
      contentTextStyle: KobzarTypography.sans(
        size: 14,
        weight: FontWeight.w500,
        color: colors.textPrimary,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.borderStrong),
      ),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
