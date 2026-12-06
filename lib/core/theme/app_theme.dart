import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/transitions.dart';
import 'palette.dart';
import 'tokens.dart';

/// Material theme built from Mally's tokens: Cairo everywhere, dark-first,
/// brand-600 as the primary action colour, tightened radii.
abstract final class AppTheme {
  static const fontFamily = 'Cairo';

  static ThemeData light() => _build(MallyPalette.light, Brightness.light);
  static ThemeData dark() => _build(MallyPalette.dark, Brightness.dark);

  static ThemeData _build(MallyPalette p, Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: MallyColors.brand600,
      brightness: brightness,
      primary: MallyColors.brand600,
      onPrimary: Colors.white,
      surface: p.card,
      onSurface: p.text,
      error: p.expense,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      dividerColor: p.divider,
      // Touch feedback is the press scale (Pressable); no ink splash over glass.
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: MallyPageTransitionsBuilder(),
        TargetPlatform.iOS: MallyPageTransitionsBuilder(),
      }),
      extensions: [p],
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(bodyColor: p.text, displayColor: p.textStrong, fontFamily: fontFamily),
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        systemOverlayStyle: p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.isDark ? MallyColors.slate100 : MallyColors.slate900,
        contentTextStyle: TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w600, color: p.isDark ? MallyColors.slate900 : Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MallyRadii.xxl)),
      ),
      textSelectionTheme: TextSelectionThemeData(cursorColor: MallyColors.brand600, selectionHandleColor: MallyColors.brand600, selectionColor: MallyColors.brand500.withValues(alpha: 0.25)),
    );
  }
}
