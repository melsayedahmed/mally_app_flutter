import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import 'form_controls.dart';

/// Typing an amount: digits and one decimal point, at most [decimals]
/// places, Arabic-Indic digits and the Arabic decimal separator accepted and
/// written as Latin. The text is the exact decimal the API receives — no
/// floating point anywhere between the keyboard and the server.
class AmountInputFormatter extends TextInputFormatter {
  const AmountInputFormatter({this.decimals = 2, this.maxWhole = 12});

  final int decimals;
  final int maxWhole;

  static String normalize(String s) {
    final out = StringBuffer();
    for (final r in s.runes) {
      if (r >= 0x0660 && r <= 0x0669) {
        out.writeCharCode(0x30 + r - 0x0660); // ٠-٩
      } else if (r >= 0x06F0 && r <= 0x06F9) {
        out.writeCharCode(0x30 + r - 0x06F0); // ۰-۹
      } else if (r == 0x066B || r == 0x2C) {
        out.write('.'); // ٫ and , typed as the decimal point
      } else {
        out.writeCharCode(r);
      }
    }
    return out.toString();
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = normalize(newValue.text);
    final pattern = RegExp('^\\d{0,$maxWhole}(\\.\\d{0,$decimals})?\$');
    if (!pattern.hasMatch(text)) return oldValue;
    return newValue.copyWith(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

/// Checks an amount the way the API's money fields do: a positive number with at most two decimals.
/// Returns an Arabic message key, or null.
String? amountError(String text, {bool required = true, bool allowZero = false}) {
  final t = text.trim();
  if (t.isEmpty) return required ? 'هذا الحقل مطلوب' : null;
  if (!RegExp(r'^\d{1,12}(\.\d{1,2})?$').hasMatch(t)) return 'أدخل مبلغاً صحيحاً (رقم موجب بحد أقصى منزلتين عشريتين)';
  if (!allowZero && Money.parse(t).isZero) return 'المبلغ يجب أن يكون أكبر من صفر';
  return null;
}

/// An amount field: large tabular figures, LTR, the currency after the number.
class MoneyField extends StatelessWidget {
  const MoneyField({super.key, required this.label, required this.controller, this.currency = 'EGP', this.error, this.onChanged, this.focusNode, this.hint = '0.00', this.large = false, this.textInputAction, this.onSubmitted});

  final String label;
  final TextEditingController controller;
  final String currency;
  final String? error;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;
  final String hint;

  /// The amount-first field of a form: bigger figures.
  final bool large;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return MallyTextField(
      label: label,
      controller: controller,
      focusNode: focusNode,
      error: error,
      ltr: true,
      hint: hint,
      icon: large ? null : LucideIcons.banknote,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: const [AmountInputFormatter()],
      textInputAction: textInputAction,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: TextStyle(fontSize: large ? 28 : 17, fontWeight: FontWeight.w800, color: p.textStrong, fontFeatures: const [FontFeature.tabularFigures()]),
      trailing: Text(currency == 'EGP' ? context.t('ج.م') : currency, style: TextStyle(fontSize: large ? 15 : 13, fontWeight: FontWeight.w700, color: p.textMuted)),
    );
  }
}
