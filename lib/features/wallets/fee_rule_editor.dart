import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';

/// The values of a fee rule as typed (a payment method's own fee, server 0136). Paid by the wallet it draws on.
class FeeRuleController {
  FeeRuleController(WalletFeeRule rule)
      : enabled = rule.enabled,
        method = rule.method ?? 'percentage',
        rounding = rule.unitRounding,
        fixed = TextEditingController(text: rule.fixed ?? ''),
        percent = TextEditingController(text: rule.percent == null ? '' : _trim(rule.percent!)),
        perUnit = TextEditingController(text: rule.perUnit ?? ''),
        unit = TextEditingController(text: rule.unitAmount ?? ''),
        min = TextEditingController(text: rule.min ?? ''),
        max = TextEditingController(text: rule.max ?? '');

  bool enabled;
  String method;
  String rounding;
  final TextEditingController fixed, percent, perUnit, unit, min, max;

  static String _trim(String v) => v.contains('.') ? v.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '') : v;
  static String? _opt(String v) => v.trim().isEmpty ? null : v.trim();

  /// What is missing from a rule turned on (the server checks it again).
  Map<String, String> problems() => {
        if (enabled && method == 'fixed' && _opt(fixed.text) == null) 'transferFeeFixed': 'هذا الحقل مطلوب',
        if (enabled && method == 'percentage' && _opt(percent.text) == null) 'transferFeePercent': 'هذا الحقل مطلوب',
        if (enabled && method == 'per_unit' && _opt(perUnit.text) == null) 'transferFeePerUnit': 'هذا الحقل مطلوب',
        if (enabled && method == 'per_unit' && _opt(unit.text) == null) 'transferFeeUnitAmount': 'هذا الحقل مطلوب',
      };

  WalletFeeRule get rule => WalletFeeRule(
        enabled: enabled,
        method: method,
        fixed: _opt(fixed.text),
        percent: method == 'percentage' ? _opt(percent.text) : null,
        perUnit: method == 'per_unit' ? _opt(perUnit.text) : null,
        unitAmount: method == 'per_unit' ? _opt(unit.text) : null,
        min: method == 'fixed' ? null : _opt(min.text),
        max: method == 'fixed' ? null : _opt(max.text),
        unitRounding: rounding,
      );

  void dispose() {
    for (final c in [fixed, percent, perUnit, unit, min, max]) {
      c.dispose();
    }
  }
}

/// «رسوم وسيلة الدفع»: a payment method's own fee (InstaPay's), which replaces its wallet's on every expense, transfer
/// and association installment paid with it while turned on. The same fields as a wallet's «رسوم التحويل».
class FeeRuleEditor extends StatefulWidget {
  const FeeRuleEditor({super.key, required this.controller, required this.errors, required this.onChanged, this.currency = 'EGP'});

  final FeeRuleController controller;
  final Map<String, String> errors;
  final VoidCallback onChanged;
  final String currency;

  @override
  State<FeeRuleEditor> createState() => _FeeRuleEditorState();
}

class _FeeRuleEditorState extends State<FeeRuleEditor> {
  FeeRuleController get c => widget.controller;

  void _set(VoidCallback change) {
    setState(change);
    widget.onChanged();
  }

  String? _err(String key) => widget.errors[key] == null ? null : context.t(widget.errors[key]!);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget money(String label, TextEditingController ctl, String key, {String hint = '0.00'}) =>
        MoneyField(label: context.t(label), controller: ctl, currency: widget.currency, hint: hint, error: _err(key), onChanged: (_) => widget.onChanged());
    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ToggleRow(
          icon: LucideIcons.receipt,
          title: context.t('رسوم وسيلة الدفع'),
          subtitle: context.t('لهذه الوسيلة رسوم خاصة بها (مثل رسوم إنستاباي)'),
          value: c.enabled,
          onChanged: (v) => _set(() => c.enabled = v),
        ),
        if (c.enabled) ...[
          const SizedBox(height: 8),
          Segmented<String>(
            options: [('fixed', context.t('مبلغ ثابت')), ('percentage', context.t('نسبة')), ('per_unit', context.t('لكل شريحة'))],
            value: c.method,
            onChanged: (m) => _set(() => c.method = m),
          ),
          const SizedBox(height: 14),
          if (c.method == 'fixed') money('قيمة الرسوم', c.fixed, 'transferFeeFixed'),
          if (c.method == 'percentage') ...[
            MallyTextField(
              label: context.t('النسبة %'),
              controller: c.percent,
              ltr: true,
              hint: '0.1',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: const [AmountInputFormatter(decimals: 4, maxWhole: 3)],
              error: _err('transferFeePercent'),
              onChanged: (_) => widget.onChanged(),
            ),
            const SizedBox(height: 12),
            money('مبلغ ثابت يُضاف (اختياري)', c.fixed, 'transferFeeFixed'),
          ],
          if (c.method == 'per_unit') ...[
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: money('الرسوم لكل شريحة', c.perUnit, 'transferFeePerUnit')),
              const SizedBox(width: 10),
              Expanded(child: money('حجم الشريحة', c.unit, 'transferFeeUnitAmount', hint: '1000')),
            ]),
            const SizedBox(height: 12),
            ChoiceGroup(label: context.t('عدّ الشرائح'), children: [
              for (final (v, l) in const [('proportional', 'بالتناسب'), ('ceiling', 'تقريب لأعلى'), ('floor', 'تقريب لأسفل')])
                ChoicePill(label: context.t(l), selected: c.rounding == v, onTap: () => _set(() => c.rounding = v)),
            ]),
          ],
          if (c.method != 'fixed') ...[
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: money('حد أدنى (اختياري)', c.min, 'transferFeeMin')),
              const SizedBox(width: 10),
              Expanded(child: money('حد أقصى (اختياري)', c.max, 'transferFeeMax')),
            ]),
          ],
          const SizedBox(height: 8),
          Text(
            context.t('عند التشغيل تُحسب هذه الرسوم بدل رسوم المحفظة على كل مصروف أو تحويل أو قسط جمعية تدفعه بها، وتُسجّل كمصروف منفصل. عند الإيقاف تُطبق رسوم المحفظة كالمعتاد.'),
            style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted),
          ),
        ],
      ]),
    );
  }
}
