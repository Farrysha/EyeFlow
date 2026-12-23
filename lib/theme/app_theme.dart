// EyeFlow — Central design system.
//
// Every visual decision in the app resolves here: one palette, one type scale,
// one set of radii/spacing/shadows, and one Material 3 ThemeData that styles
// AppBars, buttons, inputs, cards, dialogs and snackbars app-wide.
//
// Pages should read tokens from AppPalette / AppSpace / AppRadius / AppShadow
// instead of hardcoding Color(0x...) values, so the look stays consistent.
//
// No third-party packages are used — Material 3 + the bundled Roboto family
// only, so nothing new needs to be added to pubspec.yaml.

// CupertinoPageTransitionsBuilder moved from material.dart to cupertino.dart
// in Flutter 3.44, so both imports are needed for pageTransitionsTheme below.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Colour tokens
// ─────────────────────────────────────────────────────────────────────────────
class AppPalette {
  const AppPalette._();

  // Brand — a single, deeper crimson replaces the three different reds that
  // used to be scattered across the pages.
  static const brand = Color(0xFFC81E24);
  static const brandDark = Color(0xFF9F1419);
  static const brandSoft = Color(0xFFFEF2F2);
  static const brandBorder = Color(0xFFF4C9CB);

  // Neutrals (cool slate ramp — clean and minimal).
  static const ink = Color(0xFF0F172A); // headings
  static const inkSoft = Color(0xFF334155); // body
  static const muted = Color(0xFF64748B); // secondary text
  static const faint = Color(0xFF94A3B8); // hints, disabled
  static const line = Color(0xFFE2E8F0); // borders
  static const lineSoft = Color(0xFFEEF2F6); // dividers, zebra rows
  static const field = Color(0xFFF8FAFC); // input fill
  static const surface = Color(0xFFFFFFFF); // cards
  static const canvas = Color(0xFFF6F8FB); // page background
  static const shell = Color(0xFF0B1220); // dark header / letterbox

  // Semantic.
  static const success = Color(0xFF15803D);
  static const successSoft = Color(0xFFECFDF3);
  static const warning = Color(0xFFB45309);
  static const warningSoft = Color(0xFFFFFBEB);
  static const danger = Color(0xFFB42318);
  static const dangerSoft = Color(0xFFFEF3F2);
  static const info = Color(0xFF1D4ED8);
  static const infoSoft = Color(0xFFEFF6FF);

  // Soft module tints used by the dashboard cards.
  static const tintGreen = Color(0xFFE9F7EF);
  static const tintBlue = Color(0xFFEAF1FD);
  static const tintAmber = Color(0xFFFFF6E0);
  static const tintTeal = Color(0xFFE4F4F6);
  static const tintRose = Color(0xFFFDECEA);
  static const tintViolet = Color(0xFFF2EDFE);
}

// ─────────────────────────────────────────────────────────────────────────────
// Spacing / radius / shadow / motion tokens
// ─────────────────────────────────────────────────────────────────────────────
class AppSpace {
  const AppSpace._();
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;

  /// Horizontal page gutter — generous, but still comfortable on a 360 dp phone.
  static const gutter = 20.0;
}

class AppRadius {
  const AppRadius._();
  static const sm = 8.0;
  static const field = 12.0;
  static const button = 12.0;
  static const card = 18.0;
  static const sheet = 24.0;
  static const pill = 999.0;

  static const cardShape = BorderRadius.all(Radius.circular(card));
  static const fieldShape = BorderRadius.all(Radius.circular(field));
}

class AppShadow {
  const AppShadow._();

  /// Resting elevation for cards — soft and low-contrast, not a drop shadow.
  static const card = <BoxShadow>[
    BoxShadow(color: Color(0x0D0F172A), blurRadius: 18, offset: Offset(0, 6)),
    BoxShadow(color: Color(0x080F172A), blurRadius: 4, offset: Offset(0, 1)),
  ];

  /// Raised state (pressed cards, floating bars).
  static const raised = <BoxShadow>[
    BoxShadow(color: Color(0x140F172A), blurRadius: 28, offset: Offset(0, 12)),
  ];
}

class AppMotion {
  const AppMotion._();
  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 260);
  static const slow = Duration(milliseconds: 420);
  static const curve = Curves.easeOutCubic;
}

// ─────────────────────────────────────────────────────────────────────────────
// ThemeData
// ─────────────────────────────────────────────────────────────────────────────
class AppTheme {
  const AppTheme._();

  static ThemeData light() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppPalette.brand,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppPalette.brand,
          onPrimary: Colors.white,
          primaryContainer: AppPalette.brandSoft,
          onPrimaryContainer: AppPalette.brandDark,
          secondary: AppPalette.ink,
          onSecondary: Colors.white,
          surface: AppPalette.surface,
          onSurface: AppPalette.ink,
          onSurfaceVariant: AppPalette.muted,
          error: AppPalette.danger,
          onError: Colors.white,
          errorContainer: AppPalette.dangerSoft,
          onErrorContainer: AppPalette.danger,
          outline: AppPalette.line,
          outlineVariant: AppPalette.lineSoft,
        );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'Roboto',
      scaffoldBackgroundColor: AppPalette.canvas,
      canvasColor: AppPalette.surface,
      dividerColor: AppPalette.line,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
    );

    return base.copyWith(
      textTheme: _textTheme(base.textTheme),

      // ── App bar ───────────────────────────────────────────────────────────
      appBarTheme: const AppBarTheme(
        backgroundColor: AppPalette.shell,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
        iconTheme: IconThemeData(color: Colors.white, size: 22),
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),

      // ── Inputs ────────────────────────────────────────────────────────────
      // Filled, 1 dp resting border that thickens and turns brand-red on focus.
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppPalette.field,
        isDense: false,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg,
          vertical: AppSpace.lg,
        ),
        hintStyle: const TextStyle(
          color: AppPalette.faint,
          fontSize: 15,
          fontWeight: FontWeight.w400,
        ),
        labelStyle: const TextStyle(
          color: AppPalette.muted,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: const TextStyle(
          color: AppPalette.brand,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        prefixIconColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? AppPalette.brand
              : AppPalette.faint,
        ),
        suffixIconColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? AppPalette.brand
              : AppPalette.faint,
        ),
        errorStyle: const TextStyle(
          color: AppPalette.danger,
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          height: 1.3,
        ),
        border: _fieldBorder(AppPalette.line),
        enabledBorder: _fieldBorder(AppPalette.line),
        focusedBorder: _fieldBorder(AppPalette.brand, width: 1.6),
        errorBorder: _fieldBorder(AppPalette.danger),
        focusedErrorBorder: _fieldBorder(AppPalette.danger, width: 1.6),
        disabledBorder: _fieldBorder(AppPalette.lineSoft),
      ),

      // ── Buttons ───────────────────────────────────────────────────────────
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppPalette.brand,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppPalette.brandBorder,
          disabledForegroundColor: Colors.white,
          minimumSize: const Size.fromHeight(54),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
          elevation: 0,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(AppRadius.button)),
          ),
          textStyle: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppPalette.ink,
          minimumSize: const Size.fromHeight(54),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
          side: const BorderSide(color: AppPalette.line, width: 1.4),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(AppRadius.button)),
          ),
          textStyle: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppPalette.brand,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.md,
            vertical: AppSpace.sm,
          ),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(AppRadius.sm)),
          ),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: AppPalette.inkSoft,
          minimumSize: const Size.square(44), // NFR-07: >= 44 dp tap target
        ),
      ),

      // ── Surfaces ──────────────────────────────────────────────────────────
      cardTheme: const CardThemeData(
        color: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardShape,
          side: BorderSide(color: AppPalette.line),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.sheet)),
        ),
        titleTextStyle: TextStyle(
          color: AppPalette.ink,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(
          color: AppPalette.muted,
          fontSize: 14.5,
          height: 1.45,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        showDragHandle: true,
        dragHandleColor: AppPalette.line,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppPalette.ink,
        contentTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        insetPadding: EdgeInsets.all(AppSpace.lg),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.field)),
        ),
      ),

      // ── Small components ──────────────────────────────────────────────────
      dividerTheme: const DividerThemeData(
        color: AppPalette.line,
        thickness: 1,
        space: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppPalette.field,
        selectedColor: AppPalette.brandSoft,
        labelStyle: const TextStyle(
          color: AppPalette.inkSoft,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        side: const BorderSide(color: AppPalette.line),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.pill)),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: AppSpace.sm,
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: AppPalette.brand,
        unselectedLabelColor: AppPalette.muted,
        indicatorColor: AppPalette.brand,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: AppPalette.line,
        labelStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        unselectedLabelStyle: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppPalette.brand,
        linearTrackColor: AppPalette.lineSoft,
        circularTrackColor: Colors.transparent,
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: AppPalette.muted,
        textColor: AppPalette.ink,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.fieldShape),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppPalette.brand
              : Colors.transparent,
        ),
        side: const BorderSide(color: AppPalette.faint, width: 1.5),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(5)),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : AppPalette.faint,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppPalette.brand
              : AppPalette.lineSoft,
        ),
      ),
      tooltipTheme: const TooltipThemeData(
        decoration: BoxDecoration(
          color: AppPalette.ink,
          borderRadius: BorderRadius.all(Radius.circular(AppSpace.sm)),
        ),
        textStyle: TextStyle(color: Colors.white, fontSize: 12.5),
      ),

      // Smooth, platform-consistent page transitions app-wide.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }

  /// Tighter, more deliberate type scale than the Material default.
  static TextTheme _textTheme(TextTheme base) {
    return base
        .copyWith(
          displaySmall: const TextStyle(
            fontSize: 32,
            height: 1.15,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
          headlineMedium: const TextStyle(
            fontSize: 26,
            height: 1.2,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
          headlineSmall: const TextStyle(
            fontSize: 22,
            height: 1.25,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
          titleLarge: const TextStyle(
            fontSize: 18,
            height: 1.3,
            fontWeight: FontWeight.w700,
          ),
          titleMedium: const TextStyle(
            fontSize: 15.5,
            height: 1.35,
            fontWeight: FontWeight.w700,
          ),
          titleSmall: const TextStyle(
            fontSize: 13.5,
            height: 1.35,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
          bodyLarge: const TextStyle(fontSize: 15.5, height: 1.5),
          bodyMedium: const TextStyle(fontSize: 14.5, height: 1.5),
          bodySmall: const TextStyle(fontSize: 13, height: 1.45),
          labelLarge: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
          labelMedium: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
          labelSmall: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
        )
        .apply(
          bodyColor: AppPalette.inkSoft,
          displayColor: AppPalette.ink,
        );
  }

  static OutlineInputBorder _fieldBorder(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: AppRadius.fieldShape,
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
