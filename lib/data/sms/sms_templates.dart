/// Bank message templates (P2), as the server's packages/shared/src/sms-templates.ts: the administrator taught how a
/// bank writes its messages — the bank's words with {amount}, {card}, {merchant} and {#} (any number) in place of a
/// message's values. The phone downloads the active ones and tries those of a message's sender before its general
/// reading. Tested on the same messages as the server (test/sms_templates_test.dart).
library;

class SmsTemplateRule {
  const SmsTemplateRule({required this.id, required this.sender, required this.direction, required this.currency, required this.template});

  factory SmsTemplateRule.fromJson(Map<String, dynamic> j) => SmsTemplateRule(
        id: j['id'] as int,
        sender: j['sender'] as String,
        direction: j['direction'] as String,
        currency: (j['currency'] as String? ?? 'EGP').trim(),
        template: j['template'] as String,
      );

  final int id;
  final String sender;

  /// 'debit' or 'credit'.
  final String direction;
  final String currency;
  final String template;

  Map<String, dynamic> toJson() => {'id': id, 'sender': sender, 'direction': direction, 'currency': currency, 'template': template};
}

/// Arabic digits as Latin ones, Arabic decimal and thousands marks as «.» and «,», one space between words.
String normalizeSms(String text) {
  final b = StringBuffer();
  for (final r in text.runes) {
    if (r >= 0x660 && r <= 0x669) {
      b.write(r - 0x660);
    } else if (r >= 0x6f0 && r <= 0x6f9) {
      b.write(r - 0x6f0);
    } else if (r == 0x66b) {
      b.write('.');
    } else if (r == 0x66c) {
      b.write(',');
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

final _token = RegExp(r'\{(amount|card|merchant|#)\}');
String _escape(String s) => s.replaceAllMapped(RegExp(r'[.*+?^${}()|[\]\\]'), (m) => '\\${m[0]}');

/// The template as a pattern: its words as the bank writes them (spacing aside), its values as groups.
RegExp compileSmsTemplate(String template) {
  final source = StringBuffer();
  var at = 0;
  final parts = _token.allMatches(template).toList();
  for (var i = 0; i < parts.length; i++) {
    final m = parts[i];
    source.write(_escape(template.substring(at, m.start)).replaceAll(' ', r'\s*'));
    final last = i == parts.length - 1 && template.substring(m.end).trim().isEmpty;
    source.write(switch (m[1]) {
      'amount' => r'(?<amount>\d[\d,]*(?:\.\d{1,2})?)',
      'card' => r'(?<card>\d{4})',
      'merchant' => last ? r'(?<merchant>.+)' : r'(?<merchant>.+?)',
      _ => r'\d[\d,./:\-]*',
    });
    at = m.end;
  }
  source.write(_escape(template.substring(at)).replaceAll(' ', r'\s*'));
  return RegExp(source.toString(), caseSensitive: false, unicode: true);
}

typedef TemplateRead = ({String amount, String? card, String? merchant});

/// What a message says by a template, or null when it isn't written that way.
TemplateRead? matchSmsTemplate(String template, String message) {
  final m = compileSmsTemplate(template).firstMatch(normalizeSms(message));
  final raw = m?.namedGroup('amount');
  if (m == null || raw == null) return null;
  final amount = raw.replaceAll(',', '').replaceFirst(RegExp(r'\.$'), '');
  if (!((double.tryParse(amount) ?? 0) > 0)) return null;
  String? group(String name) => m.groupNames.contains(name) ? m.namedGroup(name) : null;
  final merchant = group('merchant')?.trim();
  return (amount: amount, card: group('card'), merchant: merchant == null || merchant.isEmpty ? null : merchant);
}

String _fold(String s) => s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');

/// The first template that reads the message, the sender's own first.
({SmsTemplateRule rule, TemplateRead read})? readWithTemplates(List<SmsTemplateRule> templates, String message, {String? sender}) {
  final from = sender == null ? null : _fold(sender);
  final ordered = [...templates]..sort((a, b) => (from != null && _fold(b.sender) == from ? 1 : 0) - (from != null && _fold(a.sender) == from ? 1 : 0));
  for (final t in ordered) {
    final r = matchSmsTemplate(t.template, message);
    if (r != null) return (rule: t, read: r);
  }
  return null;
}
