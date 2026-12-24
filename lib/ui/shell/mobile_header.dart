import 'package:flutter/foundation.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../app/navigation.dart';
import '../brand/mally_symbol.dart';
import '../motion/pressable.dart';

/// The dashboard's header as a pinned sliver (web MobileHeader): brand mark
/// ([back]: the way back, on a page over the tabs), the month pill, the privacy eye and the bell (search lives with the
/// transactions, where it is used). Transparent over
/// the ambient light at rest; it takes the page colour and a hairline once
/// content scrolls under it.
class DashboardHeaderSliver extends StatelessWidget {
  const DashboardHeaderSliver({super.key, required this.periodLabel, this.onPeriod, this.onNotifications, this.back = false});

  final String periodLabel;

  /// A page over the tabs («العمليات»): back stands where the brand mark is.
  final bool back;

  /// Defaults (inside the app shell): the month picker and the notification centre.
  final VoidCallback? onPeriod;
  final VoidCallback? onNotifications;

  static const height = 64.0;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return SliverPersistentHeader(
      pinned: true,
      delegate: _HeaderDelegate(
        extent: height + top,
        builder: (context, overlaps) {
          final shell = ShellNavigation.maybeOf(context);
          return _Header(
            top: top,
            elevated: overlaps,
            periodLabel: periodLabel,
            onPeriod: onPeriod ?? (shell == null ? () {} : () => pickMonth(context, shell.period)),
            onNotifications: onNotifications ?? shell?.openNotifications ?? () {},
            onSearch: shell?.openSearch,
            unread: shell?.unread,
            back: back,
          );
        },
        label: periodLabel,
      ),
    );
  }
}

class _HeaderDelegate extends SliverPersistentHeaderDelegate {
  _HeaderDelegate({required this.extent, required this.builder, required this.label});

  final double extent;
  final Widget Function(BuildContext context, bool overlaps) builder;
  final String label;

  @override
  double get minExtent => extent;
  @override
  double get maxExtent => extent;

  // A pinned header that is the first sliver never gets overlapsContent = true;
  // shrinkOffset is the scroll offset under it, so > 0 means content is passing beneath.
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => builder(context, overlapsContent || shrinkOffset > 0);

  @override
  bool shouldRebuild(_HeaderDelegate old) => old.extent != extent || old.label != label;
}

class _Header extends StatelessWidget {
  const _Header({required this.top, required this.elevated, required this.periodLabel, required this.onPeriod, required this.onNotifications, this.onSearch, this.unread, this.back = false});

  final bool back;
  final double top;
  final bool elevated;
  final String periodLabel;
  final VoidCallback onPeriod;
  final VoidCallback onNotifications;
  final VoidCallback? onSearch;
  final ValueListenable<int>? unread;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final settings = SettingsScope.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final button = width >= 430 ? 46.0 : 44.0;
    return AnimatedContainer(
      duration: context.motion(Motion.medium),
      curve: Motion.easeOutSoft,
      padding: EdgeInsets.only(top: top, left: width < 360 ? 12 : 16, right: width < 360 ? 12 : 16),
      decoration: BoxDecoration(
        // Opaque once content passes under it: translucency without blur shows text through as noise.
        color: elevated ? p.background : p.background.withValues(alpha: 0),
        border: Border(bottom: BorderSide(color: elevated ? (p.isDark ? const Color(0x14FFFFFF) : MallyColors.slate200) : Colors.transparent)),
      ),
      child: Row(
        children: [
          if (back) BackButton(color: p.textStrong) else Semantics(header: true, label: context.t('الرئيسية'), child: const MallySymbol(size: 36)),
          SizedBox(width: back ? 2 : 10),
          // The pill takes what the buttons leave, so the month's name shows in full.
          Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: _PeriodPill(label: periodLabel, onTap: onPeriod))),
          ValueListenableBuilder<bool>(
            valueListenable: settings.amountsHidden,
            builder: (context, hidden, _) => HeaderIconButton(
              icon: hidden ? LucideIcons.eyeOff : LucideIcons.eye,
              tooltip: context.t(hidden ? 'إظهار المبالغ' : 'إخفاء المبالغ'),
              size: button,
              active: hidden,
              onTap: settings.toggleAmounts,
            ),
          ),
          if (onSearch != null && width >= 360) HeaderIconButton(icon: LucideIcons.search, tooltip: context.t('بحث'), size: button, onTap: onSearch!),
          ValueListenableBuilder<int>(
            valueListenable: unread ?? const _Zero(),
            builder: (context, count, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                HeaderIconButton(icon: LucideIcons.bell, tooltip: count > 0 ? '${context.t('الإشعارات')} ($count)' : context.t('الإشعارات'), size: button, onTap: onNotifications),
                if (count > 0)
                  PositionedDirectional(
                    top: 9,
                    end: 10,
                    child: IgnorePointer(child: Container(width: 9, height: 9, decoration: BoxDecoration(color: p.expense, shape: BoxShape.circle, border: Border.all(color: p.background, width: 1.5)))),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class HeaderIconButton extends StatelessWidget {
  const HeaderIconButton({super.key, required this.icon, required this.tooltip, required this.onTap, this.size = 44, this.active = false});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        toggled: active ? true : null,
        child: Pressable(
          onTap: onTap,
          scale: 0.9,
          haptic: PressHaptic.selection,
          semanticLabel: tooltip,
          child: AnimatedContainer(
            duration: context.motion(Motion.fast),
            width: size,
            height: size,
            decoration: BoxDecoration(color: active ? p.brandSoft : Colors.transparent, borderRadius: BorderRadius.circular(14)),
            child: AnimatedSwitcher(
              duration: context.motion(Motion.fast),
              transitionBuilder: (child, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.7, end: 1.0).animate(a), child: child)),
              child: Icon(icon, key: ValueKey(icon), size: 22, color: active ? p.brandText : p.textMuted),
            ),
          ),
        ),
      ),
    );
  }
}

/// The selected month as a glass pill (web PeriodPill); opens the period picker.
class _PeriodPill extends StatelessWidget {
  const _PeriodPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Pressable(
      onTap: onTap,
      scale: 0.96,
      haptic: PressHaptic.selection,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: p.isDark ? const Color(0x0FFFFFFF) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.isDark ? const Color(0x17FFFFFF) : MallyColors.slate200),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.calendarDays, size: 16, color: p.brandText),
            const SizedBox(width: 7),
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.textStrong))),
            const SizedBox(width: 4),
            Icon(LucideIcons.chevronDown, size: 15, color: p.textMuted),
          ],
        ),
      ),
    );
  }
}

class _Zero extends ValueListenable<int> {
  const _Zero();

  @override
  int get value => 0;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
