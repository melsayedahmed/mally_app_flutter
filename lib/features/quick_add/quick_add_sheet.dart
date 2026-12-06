import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/feedback.dart';
import '../transactions/tx_form_screen.dart';

/// One entry of the quick-add menu.
class QuickAction {
  const QuickAction({required this.label, required this.hint, required this.icon, required this.tone, required this.open});

  final String label;
  final String hint;
  final IconData icon;

  /// 0 income (green), 1 expense (rose), 2 neutral.
  final int tone;

  /// Opens the form; resolves to a confirmation message (Arabic key) or null.
  final Future<String?> Function(BuildContext context) open;
}

/// The centre «+» (web QuickAdd): what to record. Expense first — the most
/// frequent — then income and a transfer, then the other records the app keeps.
Future<void> showQuickAdd(BuildContext context, {List<QuickAction> more = const [], int? walletId}) async {
  final actions = <QuickAction>[
    QuickAction(label: 'مصروف', hint: 'صرفت فلوس', icon: LucideIcons.receipt, tone: 1, open: (c) => openTxForm(c, kind: FormKind.expense, walletId: walletId)),
    QuickAction(label: 'دخل', hint: 'دخلت فلوس', icon: LucideIcons.trendingUp, tone: 0, open: (c) => openTxForm(c, kind: FormKind.income, walletId: walletId)),
    QuickAction(label: 'تحويل', hint: 'بين محفظتين', icon: LucideIcons.arrowLeftRight, tone: 2, open: (c) => openTxForm(c, kind: FormKind.transfer, walletId: walletId)),
    ...more,
  ];
  final chosen = await showModalBottomSheet<QuickAction>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: context.palette.isDark ? const Color(0xFF12161B) : Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    sheetAnimationStyle: AnimationStyle(duration: context.motion(const Duration(milliseconds: 300)), curve: Motion.easeOutSoft, reverseDuration: context.motion(Motion.medium)),
    builder: (sheet) {
      final p = sheet.palette;
      return Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.paddingOf(sheet).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 12), child: Text(sheet.t('إضافة'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong))),
            // A fixed tile height (not a ratio): the labels fit at any width and text size.
            GridView(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, mainAxisExtent: 124),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [for (final a in actions) _Tile(action: a, onTap: () => Navigator.of(sheet).pop(a))],
            ),
          ],
        ),
      );
    },
  );
  if (chosen == null || !context.mounted) return;
  final message = await chosen.open(context);
  if (message != null && context.mounted) showDone(context, context.t(message));
}

class _Tile extends StatelessWidget {
  const _Tile({required this.action, required this.onTap});

  final QuickAction action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg) = switch (action.tone) {
      0 => (p.incomeSoft, p.income),
      1 => (p.expenseSoft, p.expense),
      _ => (p.brandSoft, p.brandText),
    };
    return Pressable(
      onTap: onTap,
      haptic: PressHaptic.selection,
      semanticLabel: context.t(action.label),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: p.isDark ? const Color(0x0AFFFFFF) : p.background,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.isDark ? const Color(0x14FFFFFF) : p.divider),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(width: 46, height: 46, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(15)), child: Icon(action.icon, size: 22, color: fg)),
            const SizedBox(height: 8),
            ExcludeSemantics(child: Text(context.t(action.label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong))),
            ExcludeSemantics(child: Text(context.t(action.hint), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: p.textMuted))),
          ],
        ),
      ),
    );
  }
}
