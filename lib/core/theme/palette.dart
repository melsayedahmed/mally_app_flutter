import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// The colours a screen needs, resolved for the current theme — the same
/// light / dark pairs the web pages write as `x dark:y` classes.
@immutable
class MallyPalette extends ThemeExtension<MallyPalette> {
  const MallyPalette({
    required this.isDark,
    required this.background,
    required this.card,
    required this.cardBorder,
    required this.tile,
    required this.tileBorder,
    required this.raised,
    required this.divider,
    required this.text,
    required this.textStrong,
    required this.textMuted,
    required this.textFaint,
    required this.brandText,
    required this.brandSoft,
    required this.income,
    required this.incomeSoft,
    required this.expense,
    required this.expenseSoft,
    required this.warning,
    required this.warningSoft,
    required this.cardDebt,
    required this.neutralSoft,
    required this.heroBackground,
    required this.heroBorder,
    required this.navBackground,
    required this.chartExpense,
    required this.cardShadow,
  });

  final bool isDark;
  final Color background;
  final Color card;
  final Color cardBorder;
  final Color tile;
  final Color tileBorder;
  final Color raised;
  final Color divider;
  final Color text;
  final Color textStrong;
  final Color textMuted;
  final Color textFaint;
  final Color brandText;
  final Color brandSoft;
  final Color income;
  final Color incomeSoft;
  final Color expense;
  final Color expenseSoft;
  final Color warning;
  final Color warningSoft;
  final Color cardDebt;
  final Color neutralSoft;
  final Color heroBackground;
  final Color heroBorder;
  final Color navBackground;
  final Color chartExpense;
  final List<BoxShadow> cardShadow;

  static const light = MallyPalette(
    isDark: false,
    background: MallyColors.slate50,
    card: Colors.white,
    cardBorder: Color(0xCCDDE0E7), // slate-200/80
    tile: MallyColors.slate50,
    tileBorder: Color(0xCCDDE0E7),
    raised: MallyColors.slate100,
    divider: MallyColors.slate100,
    text: MallyColors.slate800,
    textStrong: MallyColors.slate900,
    textMuted: MallyColors.slate500,
    textFaint: MallyColors.slate400,
    brandText: MallyColors.brand700,
    brandSoft: Color(0x1F13AB86), // brand-500/12
    income: MallyColors.emerald700,
    incomeSoft: Color(0x1A059669), // emerald-600/10
    expense: MallyColors.rose700,
    expenseSoft: Color(0x1AF43F5E), // rose-500/10
    warning: MallyColors.amber700,
    warningSoft: Color(0x1AF59E0B),
    cardDebt: MallyColors.orange700,
    neutralSoft: MallyColors.slate100,
    heroBackground: Colors.white,
    heroBorder: MallyColors.brand100,
    navBackground: Color(0xF2FFFFFF), // white/95
    chartExpense: MallyColors.chartExpenseLight,
    cardShadow: [
      BoxShadow(color: Color(0x0A10131A), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(color: Color(0x0F10131A), blurRadius: 8, spreadRadius: -2, offset: Offset(0, 2)),
    ],
  );

  static const dark = MallyPalette(
    isDark: true,
    background: MallyColors.slate950,
    card: MallyColors.slate900,
    cardBorder: MallyColors.slate800,
    tile: Color(0x09FFFFFF), // white/3.5
    tileBorder: MallyColors.slate800,
    raised: MallyColors.slate850,
    divider: MallyColors.slate800,
    text: MallyColors.slate200,
    textStrong: Colors.white,
    textMuted: MallyColors.slate400,
    textFaint: MallyColors.slate500,
    brandText: MallyColors.brand400,
    brandSoft: Color(0x2434C79F), // brand-400/14
    income: MallyColors.emerald400,
    incomeSoft: Color(0x2134D399), // emerald-400/13
    expense: MallyColors.rose400,
    expenseSoft: Color(0x21FB7185), // rose-400/13
    warning: MallyColors.amber400,
    warningSoft: Color(0x1AF59E0B),
    cardDebt: MallyColors.orange400,
    neutralSoft: MallyColors.slate850,
    heroBackground: MallyColors.heroDark,
    heroBorder: MallyColors.heroBorderDark,
    navBackground: Color(0xF2101317),
    chartExpense: MallyColors.chartExpenseDark,
    cardShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 2, offset: Offset(0, 1))],
  );

  @override
  MallyPalette copyWith() => this;

  @override
  MallyPalette lerp(MallyPalette? other, double t) => t < 0.5 ? this : (other ?? this);
}

extension MallyPaletteContext on BuildContext {
  MallyPalette get palette => Theme.of(this).extension<MallyPalette>()!;
}
