import '../money/money.dart';

/// Reading the API's JSON: money arrives as decimal strings and stays exact;
/// dates are ISO days (no time zone — a calendar day in Cairo); colours "#rrggbb".
typedef Json = Map<String, dynamic>;

extension JsonRead on Json {
  Money money(String key) => Money.parse(this[key] as String? ?? '0');

  Money? moneyOrNull(String key) => this[key] == null ? null : Money.parse(this[key] as String);

  /// "2026-12-05" → that calendar day (local midnight).
  DateTime day(String key) => parseDay(this[key] as String);

  DateTime? dayOrNull(String key) => this[key] == null ? null : parseDay(this[key] as String);

  /// An ISO timestamp, shown in the phone's time.
  DateTime time(String key) => DateTime.parse(this[key] as String).toLocal();

  DateTime? timeOrNull(String key) => this[key] == null ? null : DateTime.parse(this[key] as String).toLocal();

  int? colorOrNull(String key) => parseColor(this[key] as String?);

  String? str(String key) => this[key] as String?;

  List<Json> list(String key) => [for (final e in (this[key] as List? ?? const [])) e as Json];

  Json obj(String key) => this[key] as Json;
}

DateTime parseDay(String iso) {
  final d = DateTime.parse(iso.length > 10 ? iso.substring(0, 10) : iso);
  return DateTime(d.year, d.month, d.day);
}

/// A calendar day as the API writes it.
String isoDay(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

int? parseColor(String? hex) {
  if (hex == null || !hex.startsWith('#') || hex.length != 7) return null;
  final v = int.tryParse(hex.substring(1), radix: 16);
  return v == null ? null : 0xFF000000 | v;
}

String colorHex(int argb) => '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
