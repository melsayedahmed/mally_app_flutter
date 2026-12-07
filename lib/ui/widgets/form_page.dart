import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../motion/pressable.dart';
import 'choices.dart';
import 'form_controls.dart';
import 'glass.dart';

/// A full-screen form (add / edit): a close button and the title on top,
/// the fields scrolling, the save button pinned above the keyboard — in
/// reach of the thumb. Back with unsaved changes asks first ([dirty]).
class FormPage extends StatelessWidget {
  const FormPage({super.key, required this.title, required this.children, required this.saveLabel, required this.onSave, this.phase = ButtonPhase.idle, this.dirty = false, this.formError, this.actions = const [], this.header, this.danger = false});

  final String title;
  final List<Widget> children;
  final String saveLabel;
  final VoidCallback? onSave;
  final ButtonPhase phase;

  /// Something typed and not saved: leaving asks first.
  final bool dirty;
  final String? formError;
  final List<Widget> actions;

  /// Under the title bar, not scrolling (e.g. a kind switch).
  final Widget? header;

  /// The save button is red (a destructive action, e.g. deleting the account).
  final bool danger;

  Future<bool> _confirmLeave(BuildContext context) async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(d.t('تجاهل التغييرات؟')),
        content: Text(d.t('لم تُحفظ التغييرات بعد. هل تريد الخروج بدون حفظ؟')),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: Text(d.t('متابعة التعديل'))),
          TextButton(onPressed: () => Navigator.of(d).pop(true), child: Text(d.t('خروج بدون حفظ'), style: TextStyle(color: d.palette.expense))),
        ],
      ),
    );
    return leave ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopScope(
      canPop: !dirty || phase != ButtonPhase.idle,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave(context) && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: AmbientBackground(
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                  child: Row(
                    children: [
                      Tooltip(
                        message: context.t('إغلاق'),
                        child: Pressable(
                          onTap: () => Navigator.of(context).maybePop(),
                          scale: 0.9,
                          semanticLabel: context.t('إغلاق'),
                          child: SizedBox.square(dimension: 48, child: Icon(LucideIcons.x, size: 22, color: p.text)),
                        ),
                      ),
                      Expanded(child: Semantics(header: true, child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)))),
                      ...actions,
                    ],
                  ),
                ),
                ?header,
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  decoration: BoxDecoration(color: p.background, border: Border(top: BorderSide(color: p.isDark ? const Color(0x14FFFFFF) : MallyColors.slate200))),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AnimatedSize(
                        duration: context.motion(Motion.medium),
                        curve: Motion.easeOutSoft,
                        child: formError == null ? const SizedBox(width: double.infinity) : Padding(padding: const EdgeInsets.only(bottom: 10), child: FormAlert(message: formError!)),
                      ),
                      PrimaryButton(label: saveLabel, phase: phase, onPressed: onSave, danger: danger),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A section of a form: a quiet label above its fields.
class FormSection extends StatelessWidget {
  const FormSection({super.key, required this.child, this.label, this.top = 18});

  final String? label;
  final Widget child;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (label != null) ...[Text(label!, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.palette.text)), const SizedBox(height: 10)],
            child,
          ],
        ),
      );
}

/// The day of a record: «اليوم» · «أمس» · another day from the calendar.
class DateChoice extends StatelessWidget {
  const DateChoice({super.key, required this.value, required this.onChanged, this.label, this.error, this.firstDate, this.lastDate});

  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final String? label;
  final String? error;
  final DateTime? firstDate;
  final DateTime? lastDate;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final isToday = value == today;
    final isYesterday = value == yesterday;
    return ChoiceGroup(
      label: label ?? context.t('التاريخ'),
      error: error,
      children: [
        ChoicePill(label: context.t('اليوم'), selected: isToday, onTap: () => onChanged(today)),
        ChoicePill(label: context.t('أمس'), selected: isYesterday, onTap: () => onChanged(yesterday)),
        ChoicePill(
          label: isToday || isYesterday ? context.t('يوم آخر') : context.longDate(value),
          icon: LucideIcons.calendarDays,
          selected: !isToday && !isYesterday,
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: value,
              firstDate: firstDate ?? DateTime(2000),
              lastDate: lastDate ?? DateTime(now.year + 5, 12, 31),
            );
            if (picked != null) onChanged(DateTime(picked.year, picked.month, picked.day));
          },
        ),
      ],
    );
  }
}
