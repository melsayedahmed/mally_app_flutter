import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../motion/pressable.dart';

/// A short confirmation at the bottom: saved, deleted…
void showDone(BuildContext context, String message) {
  HapticFeedback.lightImpact();
  _snack(context, message, LucideIcons.circleCheck, context.palette.income);
}

/// A refusal or failure the user should see (the server's message).
void showProblem(BuildContext context, String message) {
  HapticFeedback.mediumImpact();
  _snack(context, message, LucideIcons.circleAlert, context.palette.expense);
}

void _snack(BuildContext context, String message, IconData icon, Color color) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 2600),
        content: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

/// Ask before something that can't be undone. Returns true when confirmed.
Future<bool> confirmAction(BuildContext context, {required String title, required String message, required String confirmLabel, bool destructive = true}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: context.palette.isDark ? const Color(0xFF12161B) : Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    sheetAnimationStyle: AnimationStyle(duration: context.motion(const Duration(milliseconds: 300)), curve: Motion.easeOutSoft, reverseDuration: context.motion(Motion.medium)),
    builder: (sheet) {
      final p = sheet.palette;
      final color = destructive ? p.expense : p.brandText;
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.paddingOf(sheet).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: destructive ? p.expenseSoft : p.brandSoft, shape: BoxShape.circle),
                child: Icon(destructive ? LucideIcons.trash2 : LucideIcons.circleHelp, size: 24, color: color),
              ),
            ),
            const SizedBox(height: 14),
            Semantics(header: true, child: Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong))),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.7, color: p.textMuted)),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(child: SheetButton(label: sheet.t('إلغاء'), onTap: () => Navigator.of(sheet).pop(false))),
                const SizedBox(width: 10),
                Expanded(child: SheetButton(label: confirmLabel, color: color, onTap: () => Navigator.of(sheet).pop(true))),
              ],
            ),
          ],
        ),
      );
    },
  );
  return result ?? false;
}

/// A 50 dp button for sheets: outlined, or filled with [color].
class SheetButton extends StatelessWidget {
  const SheetButton({super.key, required this.label, required this.onTap, this.color, this.icon, this.busy = false});

  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final filled = color != null;
    final fg = filled ? Colors.white : p.text;
    return Pressable(
      onTap: busy ? null : onTap,
      haptic: PressHaptic.light,
      semanticLabel: label,
      child: AnimatedOpacity(
        opacity: onTap == null ? 0.5 : 1,
        duration: context.motion(Motion.fast),
        child: Container(
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled ? color : (p.isDark ? const Color(0x0DFFFFFF) : p.background),
            borderRadius: BorderRadius.circular(16),
            border: filled ? null : Border.all(color: p.isDark ? const Color(0x17FFFFFF) : p.divider),
          ),
          child: busy
              ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: fg))
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[Icon(icon, size: 17, color: fg), const SizedBox(width: 8)],
                    Flexible(child: ExcludeSemantics(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: fg)))),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Asks for a short reason (required by the server for cancelling, deleting, undoing). Null when dismissed.
Future<String?> askReason(BuildContext context, {required String title, required String message, required String confirmLabel}) {
  final controller = TextEditingController();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: context.palette.isDark ? const Color(0xFF12161B) : Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, setSheet) {
        final p = sheet.palette;
        final empty = controller.text.trim().isEmpty;
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(sheet).bottom + MediaQuery.paddingOf(sheet).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
            const SizedBox(height: 6),
            Text(message, style: TextStyle(fontSize: 13.5, height: 1.6, color: p.textMuted)),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              autofocus: true,
              maxLength: 300,
              maxLines: 3,
              minLines: 1,
              onChanged: (_) => setSheet(() {}),
              decoration: InputDecoration(hintText: sheet.t('السبب'), border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14)))),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: SheetButton(label: sheet.t('إلغاء'), onTap: () => Navigator.of(sheet).pop())),
              const SizedBox(width: 10),
              Expanded(child: SheetButton(label: confirmLabel, color: p.expense, onTap: empty ? null : () => Navigator.of(sheet).pop(controller.text.trim()))),
            ]),
          ]),
        );
      },
    ),
  ).whenComplete(controller.dispose);
}
