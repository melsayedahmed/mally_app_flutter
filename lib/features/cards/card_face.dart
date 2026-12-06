import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';

// A credit card's face as on the web (shared credit-cards/appearance.ts and
// web CardFace): its own colour — a curated preset or the user's #rrggbb —
// with the ink (white or near-black) that reads best on it, worked out with
// the WCAG contrast formula (colour channels, not money), the network as a
// plain wordmark, the nickname, the issuer and the masked number. Only the
// last four digits ever exist.

/// The curated colours (CARD_COLOR_PRESETS): key → (label, stops, solid).
const cardColorPresets = <String, (String, List<String>, bool)>{
  'violet': ('بنفسجي', ['#7c3aed', '#4f46e5', '#1e293b'], false),
  'blue': ('أزرق', ['#245fe2', '#1d4ed8', '#172554'], false),
  'teal': ('فيروزي', ['#0f766e', '#115e59', '#042f2e'], false),
  'emerald': ('زمردي', ['#047857', '#065f46', '#022c22'], false),
  'red': ('أحمر', ['#ca2323', '#b91c1c', '#450a0a'], false),
  'gold': ('ذهبي', ['#9b5e07', '#854d0e', '#422006'], false),
  'graphite': ('جرافيت', ['#52525b', '#27272a', '#09090b'], false),
  'solid_violet': ('بنفسجي سادة', ['#6d28d9'], true),
  'solid_navy': ('كحلي سادة', ['#1e3a8a'], true),
  'solid_emerald': ('أخضر سادة', ['#047857'], true),
  'solid_graphite': ('جرافيت سادة', ['#27272a'], true),
};
const defaultCardColor = 'violet';
const cardNetworkLabels = {'visa': 'Visa', 'mastercard': 'Mastercard', 'meeza': 'ميزة', 'amex': 'American Express', 'other': 'أخرى'};
const cardNumberDisplayLabels = {'last_four': 'آخر 4 أرقام', 'grouped': 'الرقم مُقنّعاً كاملاً', 'hidden': 'بدون رقم'};

final _hex = RegExp(r'^#[0-9a-f]{6}$');

List<int> _channels(String hex) => [for (final i in [1, 3, 5]) int.parse(hex.substring(i, i + 2), radix: 16)];
String _toHex(List<num> rgb) => '#${rgb.map((c) => (c.clamp(0, 255) + 0.5).floor().toRadixString(16).padLeft(2, '0')).join()}';
Color colorOf(String hex) => Color(int.parse('ff${hex.substring(1)}', radix: 16));

double _luminance(String hex) {
  final c = _channels(hex).map((v) {
    final s = v / 255;
    return s <= 0.03928 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }).toList();
  return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
}

double _contrast(String a, String b) {
  final l = [_luminance(a), _luminance(b)]..sort((x, y) => y.compareTo(x));
  return (l[0] + 0.05) / (l[1] + 0.05);
}

String _mix(String a, String b, double amount) {
  final x = _channels(a), y = _channels(b);
  return _toHex([for (var i = 0; i < 3; i++) x[i] + (y[i] - x[i]) * amount]);
}

const _lightInk = '#ffffff';
const _darkInk = '#0f172a';

String _inkFor(List<String> stops) {
  double worst(String ink) => stops.map((s) => _contrast(ink, s)).reduce(math.min);
  return worst(_lightInk) >= worst(_darkInk) ? _lightInk : _darkInk;
}

double _mutedContrast(String stop, String ink) => _contrast(_mix(stop, ink, 0.9), stop);

String _readableStop(String stop, String ink) {
  final away = ink == _lightInk ? '#000000' : '#ffffff';
  var out = stop;
  for (var i = 1; i <= 20 && _mutedContrast(out, ink) < 4.5; i++) {
    out = _mix(stop, away, i * 0.04);
  }
  return out;
}

/// How a card looks: its stops (light end first), ink, secondary ink and chip accent.
class CardLook {
  const CardLook({required this.preset, required this.stops, required this.ink, required this.inkMuted, required this.accent});

  final String preset;
  final List<Color> stops;
  final Color ink;
  final Color inkMuted;
  final Color accent;

  factory CardLook.of(String? color, [String? accent]) {
    final value = (color ?? defaultCardColor).toLowerCase();
    String preset;
    List<String> stops;
    if (cardColorPresets.containsKey(value)) {
      preset = value;
      stops = [...cardColorPresets[value]!.$2];
    } else if (_hex.hasMatch(value)) {
      preset = 'custom';
      final ink = _inkFor([value]);
      stops = [value, ink == _lightInk ? _mix(value, '#000000', 0.45) : _mix(value, '#ffffff', 0.35)];
    } else {
      return CardLook.of(defaultCardColor, accent);
    }
    final ink = _inkFor(stops);
    stops = [for (final s in stops) _readableStop(s, ink)];
    final light = ink == _lightInk;
    final validAccent = accent != null && _hex.hasMatch(accent.toLowerCase()) ? colorOf(accent.toLowerCase()) : null;
    return CardLook(
      preset: preset,
      stops: [for (final s in stops) colorOf(s)],
      ink: colorOf(ink),
      inkMuted: light ? const Color(0xE6FFFFFF) : const Color(0xE60F172A),
      accent: validAccent ?? (light ? const Color(0x38FFFFFF) : const Color(0x2E0F172A)),
    );
  }

  /// The face's background (the web's 135° gradient through the middle stop at 55%).
  Gradient get gradient => LinearGradient(
        begin: AlignmentDirectional.topStart.resolve(TextDirection.ltr),
        end: AlignmentDirectional.bottomEnd.resolve(TextDirection.ltr),
        colors: stops.length == 1 ? [stops[0], stops[0]] : [stops[0], stops[1], stops.last],
        stops: stops.length == 1 ? null : const [0, 0.55, 1],
      );
}

/// The masked number as shown on the card (null: hidden). Never more than the last four digits.
String? cardNumberText(String? lastFour, String display) {
  if (display == 'hidden') return null;
  final tail = lastFour ?? '••••';
  return display == 'grouped' ? '•••• •••• •••• $tail' : '•••• $tail';
}

/// What a face shows — a saved card, or the form's live values.
class CardFaceData {
  const CardFaceData({required this.name, this.nickname, this.issuer, this.network, this.lastFour, this.color, this.accentColor, this.numberDisplay = 'last_four', this.status = 'active'});

  final String name;
  final String? nickname;
  final String? issuer;
  final String? network;
  final String? lastFour;
  final String? color;
  final String? accentColor;
  final String numberDisplay;
  final String status;
}

class CardFace extends StatelessWidget {
  const CardFace({super.key, required this.card, this.compact = false});

  final CardFaceData card;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final look = CardLook.of(card.color, card.accentColor);
    final number = cardNumberText(card.lastFour, card.numberDisplay);
    Widget face = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: look.gradient,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: Stack(children: [
        PositionedDirectional(top: -40, end: -24, child: _blob(128, 0.10)),
        PositionedDirectional(bottom: -48, end: 64, child: _blob(112, 0.05)),
        Padding(
          padding: EdgeInsets.all(compact ? 16 : 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(card.issuer?.isNotEmpty == true ? card.issuer! : context.t('بطاقة ائتمان'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: look.inkMuted)),
                  Text(
                    card.name.isEmpty ? context.t('اسم البطاقة') : card.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: compact ? 16 : 18, height: 1.3, fontWeight: FontWeight.w800, color: look.ink),
                  ),
                  if (card.nickname?.isNotEmpty == true) Text(card.nickname!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: look.inkMuted)),
                ]),
              ),
              const SizedBox(width: 12),
              _NetworkMark(network: card.network, color: look.ink, compact: compact),
            ]),
            SizedBox(height: compact ? 12 : 20),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Container(width: compact ? 32 : 40, height: compact ? 24 : 28, decoration: BoxDecoration(color: look.accent, borderRadius: BorderRadius.circular(6))),
              const Spacer(),
              if (number != null) Text(number, textDirection: TextDirection.ltr, style: TextStyle(fontFamily: 'monospace', fontSize: 14, letterSpacing: 2.5, color: look.inkMuted)),
            ]),
          ]),
        ),
      ]),
    );
    if (card.status != 'active') {
      // A disabled / archived card keeps its colour, muted.
      face = ColorFiltered(colorFilter: const ColorFilter.matrix([0.5, 0.35, 0.15, 0, 0, 0.15, 0.7, 0.15, 0, 0, 0.15, 0.35, 0.5, 0, 0, 0, 0, 0, 1, 0]), child: face);
    }
    return Semantics(label: '${card.name} ${number ?? ''}', child: face);
  }

  Widget _blob(double size, double alpha) => Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: alpha)));
}

/// The network as a plain wordmark in the card's ink (no brand artwork).
class _NetworkMark extends StatelessWidget {
  const _NetworkMark({required this.network, required this.color, required this.compact});

  final String? network;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (network == null || network == 'other') return Icon(LucideIcons.creditCard, size: compact ? 20 : 24, color: color.withValues(alpha: 0.9));
    final text = const {'visa': 'VISA', 'mastercard': 'mastercard', 'meeza': 'meeza', 'amex': 'AMEX'}[network] ?? '';
    return Text(
      text,
      textDirection: TextDirection.ltr,
      semanticsLabel: cardNetworkLabels[network],
      style: TextStyle(fontSize: compact ? 14 : 16, height: 1, fontWeight: FontWeight.w900, letterSpacing: -0.4, fontStyle: network == 'visa' ? FontStyle.italic : FontStyle.normal, color: color),
    );
  }
}
