import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'motion.dart';
import 'tokens.dart';

/// Bundled Plus Jakarta Sans (static 400/500/600/700, OFL).
const String orbitFontFamily = 'OrbitSans';

/// Hindi and other scripts the bundled font lacks fall through to these.
const List<String> orbitFontFallback = ['Noto Sans Devanagari', 'sans-serif'];

/// Tabular figures for sizes, counts, clocks, and progress so digits do not
/// jitter as values change.
TextStyle orbitTabularStyle([TextStyle? base]) =>
    (base ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

/// TextStyle with the Orbit family and fallback. Sub-theme styles replace
/// DefaultTextStyle instead of merging with it, so each one carries the
/// family explicitly.
TextStyle _type({
  double? fontSize,
  double? height,
  FontWeight? fontWeight,
  double? letterSpacing,
  Color? color,
}) =>
    TextStyle(
      fontFamily: orbitFontFamily,
      fontFamilyFallback: orbitFontFallback,
      fontSize: fontSize,
      height: height,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      color: color,
    );

/// System bars match the canvas. Reads the active palette when [dark]
/// matches it, so a wallpaper seed tints the navigation bar too.
SystemUiOverlayStyle orbitOverlayStyle({required bool dark}) {
  final Color navigation;
  if (dark == OrbitColors.isDark) {
    navigation = OrbitColors.background;
  } else {
    navigation = dark ? const Color(0xFF080808) : const Color(0xFFF3F5F9);
  }
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: navigation,
    systemNavigationBarIconBrightness:
        dark ? Brightness.light : Brightness.dark,
  );
}

/// Samsung One UI basic interpolator: fast acceleration, gentle settle.
const Curve orbitSamsungCurve = Cubic(0.22, 0.25, 0.0, 1.0);

/// Full-width horizontal page slide used for every push and pop, matching
/// Samsung One UI Settings: the incoming page slides in from the right edge
/// on the emphasized decelerate curve while the page underneath parallaxes
/// back by [_parallax]. Pop reverses both through the same tweens, so no
/// direction flag is needed. Reduced motion keeps only a short fade.
const double _parallax = 0.28;

class OrbitPageTransitionsBuilder extends PageTransitionsBuilder {
  const OrbitPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Button pops ease in and out. While a predictive back swipe is live
    // the animation value already follows the finger, so the slide must
    // track it linearly or the page would lag far behind the gesture.
    final inGesture = route.popGestureInProgress;
    final curve = inGesture ? Curves.linear : OrbitMotion.emphasizedDecelerate;
    final Widget transitions;
    if (MediaQuery.of(context).disableAnimations) {
      // M3 reduced motion: a short plain fade instead of a jump cut, and
      // no slide, scale, or parallax at all.
      transitions = FadeTransition(opacity: animation, child: child);
    } else if (route is OrbitPageRoute<dynamic> &&
        (route as OrbitPageRoute<dynamic>).fadeThrough) {
      // Container-transform style open for the viewer: the page fades and
      // settles in scale while the shared Hero image flies, instead of
      // sliding the whole page in under the flight.
      transitions = FadeTransition(
        opacity: animation.drive(
          CurveTween(curve: Interval(0, 0.7, curve: curve)),
        ),
        child: ScaleTransition(
          scale: animation.drive(
            Tween<double>(begin: 0.96, end: 1).chain(CurveTween(curve: curve)),
          ),
          child: FadeTransition(
            opacity: secondaryAnimation.drive(
              Tween<double>(begin: 1, end: 0.88)
                  .chain(CurveTween(curve: curve)),
            ),
            child: ScaleTransition(
              scale: secondaryAnimation.drive(
                Tween<double>(begin: 1, end: 0.97)
                    .chain(CurveTween(curve: curve)),
              ),
              child: child,
            ),
          ),
        ),
      );
    } else {
      transitions = SlideTransition(
        position: animation.drive(
          Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).chain(CurveTween(curve: curve)),
        ),
        child: SlideTransition(
          position: secondaryAnimation.drive(
            Tween<Offset>(
              begin: Offset.zero,
              end: const Offset(-_parallax, 0),
            ).chain(
              CurveTween(
                curve: inGesture ? Curves.linear : OrbitMotion.emphasized,
              ),
            ),
          ),
          child: child,
        ),
      );
    }
    return _OrbitPredictiveBackDetector(route: route, child: transitions);
  }
}

/// Forwards Android predictive-back gesture events to the route, mirroring
/// the detector inside the stock `PredictiveBackPageTransitionsBuilder`.
/// The stock builder would swap our slide for a zoom on Android, so it
/// cannot be used directly. `TransitionRoute` already turns these calls
/// into animation progress, which makes the slide above follow the finger
/// during an edge swipe and settle on release. Inert on every platform
/// that never sends back-gesture events.
class _OrbitPredictiveBackDetector extends StatefulWidget {
  const _OrbitPredictiveBackDetector(
      {required this.route, required this.child});

  final PredictiveBackRoute route;
  final Widget child;

  @override
  State<_OrbitPredictiveBackDetector> createState() =>
      _OrbitPredictiveBackDetectorState();
}

class _OrbitPredictiveBackDetectorState
    extends State<_OrbitPredictiveBackDetector> with WidgetsBindingObserver {
  bool get _enabled => widget.route.isCurrent && widget.route.popGestureEnabled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent || !_enabled) return false;
    widget.route.handleStartBackGesture(progress: 1 - backEvent.progress);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    widget.route
        .handleUpdateBackGestureProgress(progress: 1 - backEvent.progress);
  }

  @override
  void handleCancelBackGesture() {
    widget.route.handleCancelBackGesture();
  }

  @override
  void handleCommitBackGesture() {
    widget.route.handleCommitBackGesture();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Material route with Orbit's faster timings. Under reduced motion the
/// duration drops to a short fade instead of zero, so navigation never
/// jump-cuts. [fadeThrough] swaps the page slide for a fade-and-scale
/// entrance, used by the viewer so its Hero flight reads as a container
/// transform.
class OrbitPageRoute<T> extends MaterialPageRoute<T> {
  OrbitPageRoute({
    required super.builder,
    super.settings,
    this.fadeThrough = false,
  });

  final bool fadeThrough;

  bool _reduceMotion = false;

  @override
  void install() {
    final context = navigator?.context;
    _reduceMotion = context != null && MediaQuery.of(context).disableAnimations;
    super.install();
  }

  @override
  Duration get transitionDuration => _reduceMotion
      ? const Duration(milliseconds: 120)
      : const Duration(milliseconds: 300);

  @override
  Duration get reverseTransitionDuration => _reduceMotion
      ? const Duration(milliseconds: 120)
      : const Duration(milliseconds: 260);
}

final Map<String, ThemeData> _themeCache = {};

/// Returns the cached theme for [dark] and [dynamicSeed].
///
/// The seed is explicit on every call: `orbitTheme(dark: true)` always builds
/// the default Orbit blue palette, and callers that honor the wallpaper pass
/// `dynamicSeed: orbitDynamicSeed` (or the seed they loaded). Building
/// ThemeData runs ColorScheme.fromSeed and allocates dozens of sub-themes, so
/// rebuilding it on every app frame is wasted work and changes Theme identity
/// needlessly.
ThemeData orbitTheme({bool dark = false, Color? dynamicSeed}) {
  setOrbitDynamicSeed(dynamicSeed);
  setOrbitDarkMode(dark);
  final key = '$dark:${dynamicSeed?.value}';
  final cached = _themeCache[key];
  if (cached != null) return cached;
  if (_themeCache.length >= 8) _themeCache.clear();
  return _themeCache[key] = _buildOrbitTheme(dark: dark, seed: dynamicSeed);
}

ThemeData _buildOrbitTheme({required bool dark, Color? seed}) {
  final brightness = dark ? Brightness.dark : Brightness.light;
  final base = ColorScheme.fromSeed(
    seedColor: seed ?? OrbitColors.accent,
    brightness: brightness,
  );
  final scheme = base.copyWith(
    primary: OrbitColors.accent,
    onPrimary: OrbitColors.onAccent,
    primaryContainer: OrbitColors.accentSoft,
    onPrimaryContainer: OrbitColors.textPrimary,
    secondary: OrbitColors.accentAlt,
    onSecondary: OrbitColors.onAccent,
    secondaryContainer: OrbitColors.accentSoft,
    onSecondaryContainer: OrbitColors.textPrimary,
    tertiary: OrbitColors.accentAlt,
    onTertiary: OrbitColors.onAccent,
    surface: OrbitColors.background,
    onSurface: OrbitColors.textPrimary,
    surfaceContainerLowest: OrbitColors.background,
    surfaceContainerLow: OrbitColors.surface,
    surfaceContainer: OrbitColors.surface,
    surfaceContainerHigh: OrbitColors.surfaceRaised,
    surfaceContainerHighest: OrbitColors.surfaceRaised,
    onSurfaceVariant: OrbitColors.textSecondary,
    inverseSurface: OrbitColors.toastBackground,
    onInverseSurface: OrbitColors.toastForeground,
    inversePrimary: OrbitColors.toastAction,
    error: OrbitColors.danger,
    onError: dark ? const Color(0xFF2C0404) : Colors.white,
    outline: OrbitColors.hairline,
    outlineVariant: OrbitColors.hairline,
    surfaceTint: Colors.transparent,
  );

  // One UI readability floor: body and label text never drop below 13sp,
  // except the 12sp uppercase section label.
  final textTheme = TextTheme(
    displayMedium: _type(
      fontSize: 36,
      height: 1.1,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.9,
      color: OrbitColors.textPrimary,
    ),
    displaySmall: _type(
      fontSize: 30,
      height: 1.12,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.7,
      color: OrbitColors.textPrimary,
    ),
    headlineMedium: _type(
      fontSize: 24,
      height: 1.18,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
      color: OrbitColors.textPrimary,
    ),
    headlineSmall: _type(
      fontSize: 21,
      height: 1.2,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
      color: OrbitColors.textPrimary,
    ),
    titleLarge: _type(
      fontSize: 19,
      height: 1.26,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
      color: OrbitColors.textPrimary,
    ),
    titleMedium: _type(
      fontSize: 16,
      height: 1.3,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.1,
      color: OrbitColors.textPrimary,
    ),
    titleSmall: _type(
      fontSize: 14.5,
      height: 1.32,
      fontWeight: FontWeight.w600,
      color: OrbitColors.textPrimary,
    ),
    bodyLarge: _type(
      fontSize: 16,
      height: 1.42,
      color: OrbitColors.textPrimary,
    ),
    bodyMedium: _type(
      fontSize: 14.5,
      height: 1.42,
      color: OrbitColors.textPrimary,
    ),
    bodySmall: _type(
      fontSize: 13,
      height: 1.38,
      color: OrbitColors.textSecondary,
    ),
    labelLarge: _type(
      fontSize: 14.5,
      height: 1.25,
      fontWeight: FontWeight.w600,
      color: OrbitColors.textPrimary,
    ),
    labelMedium: _type(
      fontSize: 13,
      height: 1.25,
      fontWeight: FontWeight.w600,
      color: OrbitColors.textSecondary,
    ),
    labelSmall: _type(
      fontSize: 12,
      height: 1.25,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.8,
      color: OrbitColors.textSecondary,
    ),
  );

  final snackBackground = OrbitColors.toastBackground;
  final snackForeground = OrbitColors.toastForeground;
  final snackAction = OrbitColors.toastAction;
  final buttonLabel = _type(fontSize: 15, fontWeight: FontWeight.w600);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: orbitFontFamily,
    fontFamilyFallback: orbitFontFallback,
    textTheme: textTheme,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: OrbitPageTransitionsBuilder(),
        TargetPlatform.fuchsia: OrbitPageTransitionsBuilder(),
        TargetPlatform.iOS: OrbitPageTransitionsBuilder(),
        TargetPlatform.linux: OrbitPageTransitionsBuilder(),
        TargetPlatform.macOS: OrbitPageTransitionsBuilder(),
        TargetPlatform.windows: OrbitPageTransitionsBuilder(),
      },
    ),
    primaryColor: OrbitColors.accent,
    scaffoldBackgroundColor: OrbitColors.background,
    canvasColor: OrbitColors.background,
    iconTheme: IconThemeData(color: OrbitColors.textPrimary),
    // InkRipple, not InkSparkle: no fragment shader compile on low-end phones.
    splashFactory: InkRipple.splashFactory,
    splashColor:
        dark ? Colors.white.withOpacity(0.11) : Colors.black.withOpacity(0.075),
    highlightColor: dark
        ? Colors.white.withOpacity(0.065)
        : Colors.black.withOpacity(0.045),
    hoverColor:
        dark ? Colors.white.withOpacity(0.045) : Colors.black.withOpacity(0.03),
    appBarTheme: AppBarTheme(
      backgroundColor: OrbitColors.background,
      foregroundColor: OrbitColors.textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: 60,
      systemOverlayStyle: orbitOverlayStyle(dark: dark),
      titleTextStyle: _type(
        fontSize: 20,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: OrbitColors.textPrimary,
      ),
      toolbarTextStyle: _type(
        fontSize: 14.5,
        color: OrbitColors.textPrimary,
      ),
      iconTheme: IconThemeData(color: OrbitColors.textPrimary),
      actionsIconTheme: IconThemeData(color: OrbitColors.textPrimary),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 64,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      indicatorColor: OrbitColors.accentSoft,
      indicatorShape: const StadiumBorder(),
      labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return _type(
          fontSize: 13,
          height: 1.2,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? OrbitColors.accent : OrbitColors.textSecondary,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        return IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? OrbitColors.accent
              : OrbitColors.textSecondary,
        );
      }),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Colors.transparent,
      elevation: 0,
      indicatorColor: OrbitColors.accentSoft,
      indicatorShape: const StadiumBorder(),
      useIndicator: true,
      labelType: NavigationRailLabelType.selected,
      minWidth: 72,
      selectedIconTheme: IconThemeData(color: OrbitColors.accent, size: 24),
      unselectedIconTheme:
          IconThemeData(color: OrbitColors.textSecondary, size: 24),
      selectedLabelTextStyle: _type(
        fontSize: 13,
        height: 1.2,
        fontWeight: FontWeight.w700,
        color: OrbitColors.accent,
      ),
      unselectedLabelTextStyle: _type(
        fontSize: 13,
        height: 1.2,
        fontWeight: FontWeight.w500,
        color: OrbitColors.textSecondary,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(44, 44),
        foregroundColor: OrbitColors.textPrimary,
        disabledForegroundColor: OrbitColors.textSecondary,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 50),
        backgroundColor: OrbitColors.accent,
        foregroundColor: OrbitColors.onAccent,
        disabledBackgroundColor: OrbitColors.surface,
        disabledForegroundColor: OrbitColors.textSecondary,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        textStyle: buttonLabel,
        shape: const StadiumBorder(),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 50),
        foregroundColor: OrbitColors.accent,
        backgroundColor: OrbitColors.surfaceRaised,
        disabledForegroundColor: OrbitColors.textSecondary,
        side: BorderSide(color: OrbitColors.hairline, width: 1.2),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        textStyle: buttonLabel,
        shape: const StadiumBorder(),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 44),
        foregroundColor: OrbitColors.accent,
        disabledForegroundColor: OrbitColors.textSecondary,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        textStyle: _type(fontSize: 14.5, fontWeight: FontWeight.w600),
        shape: const StadiumBorder(),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: OrbitColors.accent,
      foregroundColor: OrbitColors.onAccent,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      extendedIconLabelSpacing: 8,
      extendedPadding: const EdgeInsets.symmetric(horizontal: 20),
      extendedTextStyle: _type(
        fontSize: 15,
        height: 1.2,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(OrbitRadii.medium),
      ),
    ),
    cardTheme: CardTheme(
      color: OrbitColors.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(OrbitRadii.large)),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: OrbitColors.hairline,
      thickness: 1,
      space: 1,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: OrbitColors.textSecondary,
      textColor: OrbitColors.textPrimary,
      contentPadding: const EdgeInsets.symmetric(horizontal: OrbitSpacing.four),
      minVerticalPadding: 10,
      titleTextStyle: _type(
        fontSize: 16,
        height: 1.3,
        fontWeight: FontWeight.w600,
        color: OrbitColors.textPrimary,
      ),
      subtitleTextStyle: _type(
        fontSize: 13,
        height: 1.38,
        color: OrbitColors.textSecondary,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: OrbitColors.settingsCard,
      selectedColor: OrbitColors.settingsCta,
      disabledColor: OrbitColors.settingsWell,
      side: BorderSide(color: OrbitColors.settingsCardBorder),
      shape: const StadiumBorder(),
      labelStyle: _type(
        fontSize: 13.5,
        height: 1.2,
        fontWeight: FontWeight.w500,
      ).copyWith(
        color: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? OrbitColors.settingsCtaForeground
              : OrbitColors.textPrimary,
        ),
      ),
      secondaryLabelStyle: _type(
        fontSize: 13.5,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: OrbitColors.settingsCtaForeground,
      ),
      deleteIconColor: OrbitColors.textSecondary,
      iconTheme: IconThemeData(size: 18, color: OrbitColors.textPrimary),
      checkmarkColor: OrbitColors.settingsCtaForeground,
      showCheckmark: false,
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      elevation: 0,
      pressElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: OrbitColors.surfaceRaised,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: _type(color: OrbitColors.textSecondary),
      labelStyle: _type(color: OrbitColors.textSecondary),
      helperStyle: _type(fontSize: 13, color: OrbitColors.textSecondary),
      errorStyle: _type(fontSize: 13, color: OrbitColors.danger),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(OrbitRadii.medium),
        borderSide: BorderSide(color: OrbitColors.hairline),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(OrbitRadii.medium),
        borderSide: BorderSide(color: OrbitColors.hairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(OrbitRadii.medium),
        borderSide: BorderSide(color: OrbitColors.accent, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(OrbitRadii.medium),
        borderSide: BorderSide(color: OrbitColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(OrbitRadii.medium),
        borderSide: BorderSide(color: OrbitColors.danger, width: 1.8),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: OrbitColors.settingsCard,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: Colors.black.withOpacity(0.32),
      menuPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: OrbitColors.settingsCardBorder),
      ),
      textStyle: _type(
        fontSize: 15,
        height: 1.25,
        fontWeight: FontWeight.w500,
        color: OrbitColors.textPrimary,
      ),
      labelTextStyle: WidgetStatePropertyAll(
        _type(
          fontSize: 15,
          height: 1.25,
          fontWeight: FontWeight.w500,
          color: OrbitColors.textPrimary,
        ),
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(OrbitColors.settingsCard),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shadowColor: WidgetStatePropertyAll(
          Colors.black.withOpacity(0.32),
        ),
        elevation: const WidgetStatePropertyAll(8),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: OrbitColors.settingsCardBorder),
          ),
        ),
      ),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      textStyle: _type(
        fontSize: 15,
        height: 1.25,
        fontWeight: FontWeight.w500,
        color: OrbitColors.textPrimary,
      ),
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(OrbitColors.settingsCard),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shadowColor: WidgetStatePropertyAll(
          Colors.black.withOpacity(0.32),
        ),
        elevation: const WidgetStatePropertyAll(8),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: OrbitColors.settingsCardBorder),
          ),
        ),
      ),
    ),
    dialogTheme: DialogTheme(
      backgroundColor: OrbitColors.settingsCard,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(OrbitRadii.large),
        side: BorderSide(color: OrbitColors.settingsCardBorder),
      ),
      titleTextStyle: _type(
        fontSize: 20,
        height: 1.25,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: OrbitColors.textPrimary,
      ),
      contentTextStyle: _type(
        fontSize: 14.5,
        height: 1.45,
        color: OrbitColors.textSecondary,
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: OrbitColors.settingsBackground,
      modalBackgroundColor: OrbitColors.settingsBackground,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      showDragHandle: true,
      dragHandleColor: OrbitColors.textSecondary.withOpacity(0.35),
      dragHandleSize: const Size(36, 4),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(OrbitRadii.sheet),
        ),
        side: BorderSide(color: OrbitColors.settingsCardBorder),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: snackBackground,
      contentTextStyle: _type(
        fontSize: 14.5,
        height: 1.3,
        fontWeight: FontWeight.w500,
        color: snackForeground,
      ),
      actionTextColor: snackAction,
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(OrbitRadii.toast),
      ),
      insetPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: OrbitColors.accent,
      inactiveTrackColor: OrbitColors.accentSoft,
      thumbColor: OrbitColors.accent,
      overlayColor: OrbitColors.accent.withOpacity(0.14),
      trackHeight: 4.5,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
      valueIndicatorColor: OrbitColors.accent,
      valueIndicatorTextStyle: orbitTabularStyle(
        _type(
          color: OrbitColors.onAccent,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return OrbitColors.textSecondary.withOpacity(0.5);
        }
        return states.contains(WidgetState.selected)
            ? OrbitColors.onAccent
            : OrbitColors.textSecondary;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return OrbitColors.surface;
        }
        return states.contains(WidgetState.selected)
            ? OrbitColors.accent
            : OrbitColors.surface;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.transparent
            : OrbitColors.textSecondary.withOpacity(0.55),
      ),
      trackOutlineWidth: const WidgetStatePropertyAll(1.6),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: snackBackground,
        borderRadius: BorderRadius.circular(OrbitRadii.small),
      ),
      textStyle: _type(fontSize: 13, color: snackForeground),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: OrbitColors.accent,
      selectionColor: OrbitColors.accent.withOpacity(0.22),
      selectionHandleColor: OrbitColors.accent,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: OrbitColors.accent,
      linearTrackColor: OrbitColors.accentSoft,
      circularTrackColor: OrbitColors.accentSoft,
    ),
  );
}
