import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/strings.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/palette.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/transactions/transaction_models.dart';
import '../../../ui/motion/pressable.dart';
import '../../../ui/widgets/states.dart';
import '../transactions_controller.dart';
import 'tx_row.dart';
import '../../../data/wallets/payment_instruments.dart' show instrumentOptionLabel;

/// The filter sheet (web FilterSheet): wallet, currency (when the account has
/// more than one), then source/category and tags for income or expenses.
/// Every choice applies at once — the list behind updates — and the main
/// button says how many results there are.
Future<void> showFilterSheet(BuildContext context, TransactionsController controller) {
  final p = context.palette;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: p.isDark ? const Color(0xFF12161B) : Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    sheetAnimationStyle: AnimationStyle(duration: context.motion(const Duration(milliseconds: 320)), curve: Motion.easeOutSoft, reverseDuration: context.motion(Motion.medium)),
    builder: (sheet) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.86),
      child: _FilterSheet(controller: controller),
    ),
  );
}

class _FilterSheet extends StatelessWidget {
  const _FilterSheet({required this.controller});

  final TransactionsController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Semantics(header: true, child: Text(context.t('الفلاتر'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong))),
        ),
        Flexible(
          child: ListenableBuilder(
            listenable: Listenable.merge([controller.filters, controller.options]),
            builder: (context, _) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: _groups(context, controller.filters.value, controller.options.value),
            ),
          ),
        ),
        _Footer(controller: controller),
      ],
    );
  }

  Widget _groups(BuildContext context, TxFilters f, FilterOptions? options) {
    final p = context.palette;
    if (options == null) {
      return const Shimmer(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [SkeletonBox(width: 80, height: 14), SizedBox(height: 12), SkeletonBox(height: 40, radius: 20), SizedBox(height: 22), SkeletonBox(width: 80, height: 14), SizedBox(height: 12), SkeletonBox(height: 40, radius: 20)]));
    }
    final currencies = options.currencies;
    final kind = f.chip.txKind;
    final refs = kind == TxKind.income ? options.incomeSources : options.categories;
    // Every instrument (archived too: their records stay), of the chosen wallet when there is one.
    final instruments = [for (final i in options.instruments) if (f.walletId == null || i.walletId == f.walletId) i];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ChipGroup(label: context.t('المحفظة'), children: [
          FilterChoice(label: context.t('كل المحافظ'), selected: f.walletId == null, onTap: () => controller.setWallet(null)),
          for (final w in options.wallets)
            if (f.currency == null || w.currency == f.currency)
              FilterChoice(label: currencies.length > 1 ? '${w.name} · ${w.currency}' : w.name, selected: f.walletId == w.id, onTap: () => controller.setWallet(w.id)),
        ]),
        if (currencies.length > 1)
          _ChipGroup(label: context.t('العملة'), children: [
            FilterChoice(label: context.t('كل العملات'), selected: f.currency == null, onTap: () => controller.setCurrency(null)),
            for (final c in currencies) FilterChoice(label: c, selected: f.currency == c, onTap: () => controller.setCurrency(c)),
          ]),
        if (kind != null) ...[
          _ChipGroup(label: context.t(kind == TxKind.income ? 'مصدر الدخل' : 'التصنيف'), children: [
            FilterChoice(label: context.t(kind == TxKind.income ? 'كل المصادر' : 'كل التصنيفات'), selected: f.refId == null, onTap: () => controller.setRef(null)),
            for (final r in refs) FilterChoice(label: r.name, dot: r.color == null ? null : Color(r.color!), selected: f.refId == r.id, onTap: () => controller.setRef(r.id)),
          ]),
          if (kind == TxKind.expense && (refs.where((r) => r.id == f.refId).firstOrNull?.subcategories.isNotEmpty ?? false))
            _ChipGroup(label: context.t('التصنيف الفرعي'), children: [
              FilterChoice(label: context.t('كل التصنيفات الفرعية'), selected: f.subcategoryId == null, onTap: () => controller.setSubcategory(null)),
              for (final s in refs.firstWhere((r) => r.id == f.refId).subcategories) FilterChoice(label: s.name, selected: f.subcategoryId == s.id, onTap: () => controller.setSubcategory(s.id)),
            ]),
          if (instruments.isNotEmpty)
            _ChipGroup(label: context.t('وسيلة الدفع'), children: [
              FilterChoice(label: context.t('كل وسائل الدفع'), selected: f.instrumentId == null, onTap: () => controller.setInstrument(null)),
              for (final i in instruments)
                FilterChoice(label: instrumentOptionLabel(i, context.t), selected: f.instrumentId == i.id, onTap: () => controller.setInstrument(i.id)),
            ]),
          if (options.tags.isNotEmpty)
            _ChipGroup(label: context.t('الوسوم'), children: [
              for (final t in options.tags) FilterChoice(label: t.name, dot: tagDot(t.color), selected: f.tagIds.contains(t.id), onTap: () => controller.toggleTag(t.id)),
            ]),
        ] else
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: p.neutralSoft, borderRadius: BorderRadius.circular(14)),
            child: Text(context.t('التصنيف ومصدر الدخل والوسوم متاحة عند اختيار «مصروفات» أو «دخل».'), style: TextStyle(fontSize: 12, height: 1.6, color: p.textMuted)),
          ),
      ],
    );
  }
}

class _ChipGroup extends StatelessWidget {
  const _ChipGroup({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Semantics(
          container: true,
          label: label,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(child: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: context.palette.text))),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: children),
            ],
          ),
        ),
      );
}

/// A choice of the filter sheet: brand-tinted when selected.
class FilterChoice extends StatelessWidget {
  const FilterChoice({super.key, required this.label, required this.selected, required this.onTap, this.dot});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      selected: selected,
      child: Pressable(
        onTap: onTap,
        scale: 0.95,
        haptic: PressHaptic.selection,
        semanticLabel: label,
        child: AnimatedContainer(
          duration: context.motion(Motion.fast),
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? p.brandSoft : (p.isDark ? const Color(0x0AFFFFFF) : Colors.white),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? (p.isDark ? MallyColors.brand400 : MallyColors.brand500) : (p.isDark ? const Color(0x17FFFFFF) : MallyColors.slate200)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dot != null) ...[ColorDot(color: dot!), const SizedBox(width: 7)],
              ExcludeSemantics(child: Text(label, style: TextStyle(fontSize: 13.5, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: selected ? p.brandText : p.text))),
              if (selected) ...[const SizedBox(width: 6), Icon(LucideIcons.check, size: 15, color: p.brandText)],
            ],
          ),
        ),
      ),
    );
  }
}

/// «مسح» and «عرض {n} نتيجة».
class _Footer extends StatelessWidget {
  const _Footer({required this.controller});

  final TransactionsController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: p.isDark ? const Color(0x14FFFFFF) : p.divider))),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: _Button(label: context.t('مسح'), onTap: controller.clearSheetFilters),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: ValueListenableBuilder<ResultsState>(
              valueListenable: controller.results,
              builder: (context, state, _) => _Button(
                primary: true,
                label: state is ResultsReady && !state.stale ? context.t('عرض {0} نتيجة', [context.count(state.total)]) : context.t('عرض النتائج'),
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({required this.label, required this.onTap, this.primary = false});

  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Pressable(
      onTap: onTap,
      haptic: PressHaptic.light,
      semanticLabel: label,
      child: Container(
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: primary ? null : (p.isDark ? const Color(0x0DFFFFFF) : p.background),
          gradient: primary ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [MallyColors.brand500, MallyColors.brand700]) : null,
          borderRadius: BorderRadius.circular(16),
          border: primary ? null : Border.all(color: p.isDark ? const Color(0x17FFFFFF) : p.divider),
        ),
        child: ExcludeSemantics(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: primary ? Colors.white : p.text)),
        ),
      ),
    );
  }
}
