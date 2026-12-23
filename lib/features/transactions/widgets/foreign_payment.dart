import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/repositories.dart' show AppRepositories;
import '../../../core/api/json.dart';
import '../../../core/i18n/strings.dart';
import '../../../core/theme/palette.dart';
import '../../../core/money/money.dart';
import '../../../data/transactions/transaction_writes.dart';
import '../../../core/motion/motion.dart';
import '../../../ui/widgets/choices.dart';
import '../../../ui/widgets/feedback.dart' show SheetButton;
import '../../../ui/widgets/form_controls.dart';
import '../../../ui/widgets/money_text.dart';

/// «الشراء كان بعملة تانية» (server 0142), for an expense and a card purchase: the purchase's currency, the bank's
/// rate (quoted as [ratePair]) and what the wallet or card is charged — their conversion ([convertForeign]).
/// The amount field above it then holds what was paid, in that currency.

/// The account's saved rates (empty when they can't be loaded: the rate is typed then).
Future<List<Json>> loadSavedRates(AppRepositories repos) async {
  try {
    return await repos.parity.extras.exchangeRates();
  } catch (_) {
    return const [];
  }
}

/// The currencies a purchase may be in: the account's in use first, then the others it may use.
Future<List<String>> loadPurchaseCurrencies(AppRepositories repos) async {
  try {
    final j = await repos.parity.extras.currencies();
    return {for (final c in [...(j['inUse'] as List? ?? const []), ...(j['available'] as List? ?? const [])]) c as String}.toList();
  } catch (_) {
    return const [];
  }
}

/// The currencies offered for a purchase (the wallet's own left out); the usual ones when the list can't be loaded.
List<String> foreignChoices(List<String> currencies, String walletCurrency, String current) {
  final list = currencies.isEmpty ? const ['USD', 'EUR', 'SAR', 'AED', 'GBP', 'EGP'] : currencies;
  return [for (final c in {...list, if (current.isNotEmpty) current}) if (c != walletCurrency) c];
}

/// The saved rate for the pair in effect on [date] (the latest on or before it), on the side a purchase takes (the
/// bank sells the other currency: its buying rate when the wallet's currency is the base, its selling rate otherwise —
/// defaultRateSide). A purchase dated before the pair's oldest rate — the automatic rates start on the day they were
/// first fetched, so a purchase from before then has none — takes the oldest one after it, the closest there is,
/// rather than an empty field (the user confirms or changes it before saving).
String savedRateFor(List<Json> rates, String currency, String walletCurrency, DateTime date) {
  if (currency == walletCurrency) return '';
  final (base, quote) = ratePair(currency, walletCurrency, accountCurrency: '');
  final day = isoDay(date);
  String dayOf(Json r) => r['effectiveDate'] as String? ?? '';
  final forPair = [for (final r in rates) if (r['baseCurrency'] == base && r['quoteCurrency'] == quote && dayOf(r).isNotEmpty) r];
  final before = [for (final r in forPair) if (dayOf(r).compareTo(day) <= 0) r]..sort((a, b) => dayOf(b).compareTo(dayOf(a)));
  final after = [for (final r in forPair) if (dayOf(r).compareTo(day) > 0) r]..sort((a, b) => dayOf(a).compareTo(dayOf(b)));
  final entry = before.firstOrNull ?? after.firstOrNull;
  if (entry == null) return '';
  return (entry[base == walletCurrency ? 'buyRate' : 'sellRate'] as String?) ?? '';
}

/// The rate's error, or null (as the API's rateValue: positive, at most 6 decimals).
String? foreignRateError(String rate) {
  final r = rate.trim();
  if (r.isEmpty) return 'أدخل سعر الصرف';
  if (!RegExp(r'^\d{1,12}(\.\d{1,6})?$').hasMatch(r) || (double.tryParse(r) ?? 0) == 0) return 'سعر الصرف يجب أن يكون رقماً أكبر من صفر بحد أقصى 6 منازل عشرية';
  return null;
}

class ForeignPaymentSection extends StatelessWidget {
  const ForeignPaymentSection({
    super.key,
    required this.on,
    required this.onToggle,
    required this.currency,
    required this.onCurrency,
    required this.choices,
    required this.rate,
    required this.amount,
    required this.walletCurrency,
    required this.walletName,
    this.currencyError,
    this.rateError,
    this.onEdited,
  });

  final bool on;
  final ValueChanged<bool> onToggle;
  final String currency;
  final ValueChanged<String> onCurrency;
  final List<String> choices;
  final TextEditingController rate;

  /// The amount field's (what was paid): the charge is shown as it is typed.
  final TextEditingController amount;
  final String walletCurrency;
  final String walletName;
  final String? currencyError;
  final String? rateError;
  final VoidCallback? onEdited;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (choices.isEmpty && !on) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ToggleRow(icon: LucideIcons.arrowLeftRight, title: context.t('الشراء كان بعملة تانية'), value: on, onChanged: onToggle),
        if (on) ...[
          ChoiceGroup(
            label: context.t('عملة الشراء'),
            error: currencyError,
            children: [for (final c in choices) ChoicePill(label: c, selected: currency == c, onTap: () => onCurrency(c))],
          ),
          const SizedBox(height: 12),
          if (currency.isNotEmpty && currency != walletCurrency) ...[
            Builder(builder: (context) {
              final (base, quote) = ratePair(currency, walletCurrency, accountCurrency: '');
              return MallyTextField(
                label: '${context.t('سعر الصرف')} ($base/$quote)',
                controller: rate,
                ltr: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                hint: context.t('السعر اللي البنك حسب بيه، ومعاه رسوم الشراء بعملة أجنبية لو فيه.'),
                error: rateError,
                onChanged: (_) => onEdited?.call(),
              );
            }),
            const SizedBox(height: 10),
            ListenableBuilder(
              listenable: Listenable.merge([amount, rate]),
              builder: (context, _) {
                final out = convertForeign(amount.text, currency, walletCurrency, rate.text);
                return Row(
                  children: [
                    Flexible(child: Text(context.t('هيتخصم من «{0}»:', [walletName]), style: TextStyle(fontSize: 13, color: p.textMuted))),
                    const SizedBox(width: 6),
                    if (out != null)
                      MoneyText(out, currency: walletCurrency, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong))
                    else
                      Text(context.t('اكتب المبلغ والسعر'), style: TextStyle(fontSize: 13, color: p.textMuted)),
                  ],
                );
              },
            ),
          ],
        ],
      ],
    );
  }
}

/// The rate, confirmed before every save of a purchase in another currency (the user's choice: a wrong rate is a
/// wrong balance). The sheet shows the rate in its own field — started from the saved one, editable (50 → 55 or
/// 45; it is the form's own [rate] controller) — and what [walletName] is charged as it is typed. True: save.
Future<bool> confirmForeignRate(
  BuildContext context, {
  required Money paid,
  required String currency,
  required TextEditingController rate,
  required TextEditingController amount,
  required String walletCurrency,
  required String walletName,
}) async {
  final (base, quote) = ratePair(currency, walletCurrency, accountCurrency: '');
  final result = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: context.palette.isDark ? const Color(0xFF12161B) : Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    sheetAnimationStyle: AnimationStyle(duration: context.motion(const Duration(milliseconds: 300)), curve: Motion.easeOutSoft, reverseDuration: context.motion(Motion.medium)),
    builder: (sheet) {
      final p = sheet.palette;
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(sheet).bottom + MediaQuery.paddingOf(sheet).bottom),
        child: ListenableBuilder(
          listenable: rate,
          builder: (sheet, _) {
            final out = convertForeign(amount.text, currency, walletCurrency, rate.text);
            final error = foreignRateError(rate.text);
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(header: true, child: Text(sheet.t('تأكيد سعر الصرف'), textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong))),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(child: Text(sheet.t('هتدفع'), style: TextStyle(fontSize: 14, color: p.textMuted))),
                  const SizedBox(width: 6),
                  MoneyText(paid, currency: currency, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
                ]),
                const SizedBox(height: 4),
                Text(sheet.t('ده سعر الصرف دلوقتي — غيّره لو البنك حسب بسعر تاني.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.6, color: p.textMuted)),
                const SizedBox(height: 14),
                MallyTextField(
                  label: '${sheet.t('سعر الصرف')} ($base/$quote)',
                  controller: rate,
                  ltr: true,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  error: error == null ? null : sheet.t(error),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Flexible(child: Text(sheet.t('هيتخصم من «{0}»:', [walletName]), style: TextStyle(fontSize: 13.5, color: p.textMuted))),
                  const SizedBox(width: 6),
                  if (out != null) MoneyText(out, currency: walletCurrency, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)) else const Text('—'),
                ]),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(child: SheetButton(label: sheet.t('رجوع'), onTap: () => Navigator.of(sheet).pop(false))),
                  const SizedBox(width: 10),
                  Expanded(child: SheetButton(label: sheet.t('أيوه، احفظ'), color: p.brandText, onTap: error != null || out == null ? null : () => Navigator.of(sheet).pop(true))),
                ]),
              ],
            );
          },
        ),
      );
    },
  );
  return result ?? false;
}

