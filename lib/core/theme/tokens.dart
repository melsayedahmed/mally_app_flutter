import 'package:material_ui/material_ui.dart';

/// Mally's colour tokens, copied from the web app's single source
/// (`apps/web/src/index.css` → `@theme`, and `brand/mally-logo`).
/// Semantic colours are the Tailwind defaults the web pages use
/// (emerald = income, rose = expense / danger, amber = warning, orange = card debt).
abstract final class MallyColors {
  // Neutrals — "slate" (cool graphite). Dark-first: 950 app background, 900 cards, 800 borders.
  static const slate50 = Color(0xFFF6F7F9);
  static const slate100 = Color(0xFFECEEF2);
  static const slate200 = Color(0xFFDDE0E7);
  static const slate300 = Color(0xFFC3C8D2);
  static const slate400 = Color(0xFF959CAB);
  static const slate500 = Color(0xFF6B7282);
  static const slate600 = Color(0xFF4F5563);
  static const slate700 = Color(0xFF363B46);
  static const slate800 = Color(0xFF22262E);
  static const slate850 = Color(0xFF1B1F26);
  static const slate900 = Color(0xFF14171C);
  static const slate950 = Color(0xFF0B0D10);

  // Brand — deep emerald-teal (Direction A · Mint). 600 is the primary (white text passes AA).
  static const brand50 = Color(0xFFECFDF7);
  static const brand100 = Color(0xFFD1F8EA);
  static const brand200 = Color(0xFFA6EED6);
  static const brand300 = Color(0xFF6DDFBD);
  static const brand400 = Color(0xFF34C79F);
  static const brand500 = Color(0xFF13AB86);
  static const brand600 = Color(0xFF0A8168);
  static const brand700 = Color(0xFF0C6E59);
  static const brand800 = Color(0xFF0E5849);
  static const brand900 = Color(0xFF0E483D);
  static const brand950 = Color(0xFF052A23);

  // Semantic (Tailwind defaults used by the web app).
  static const emerald50 = Color(0xFFECFDF5);
  static const emerald400 = Color(0xFF34D399);
  static const emerald600 = Color(0xFF059669);
  static const emerald700 = Color(0xFF047857);
  static const rose50 = Color(0xFFFFF1F2);
  static const rose200 = Color(0xFFFECDD3);
  static const rose300 = Color(0xFFFDA4AF);
  static const rose400 = Color(0xFFFB7185);
  static const rose500 = Color(0xFFF43F5E);
  static const rose700 = Color(0xFFBE123C);
  static const amber400 = Color(0xFFFBBF24);
  static const amber500 = Color(0xFFF59E0B);
  static const amber700 = Color(0xFFB45309);
  static const orange400 = Color(0xFFFB923C);
  static const orange700 = Color(0xFFC2410C);

  // Chart series (validated in both themes).
  static const chartExpenseLight = Color(0xFF4F46E5);
  static const chartExpenseDark = Color(0xFF6366F1);

  // Mobile shell surfaces from the web's phone layout (MobileDashboard / MobileNav).
  static const heroDark = Color(0xFF0F1916);
  static const heroBorderDark = Color(0xFF1D3A32);
  static const navDark = Color(0xFF101317);
}

/// Radii from the web tokens (lg 8 · xl 10 · 2xl 14) plus the phone layout's hero (20) and tiles (14).
abstract final class MallyRadii {
  static const lg = 8.0;
  static const xl = 10.0;
  static const xxl = 14.0;
  static const hero = 20.0;
}
