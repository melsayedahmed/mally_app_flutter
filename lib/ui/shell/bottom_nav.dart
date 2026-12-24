import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../brand/uncle_star.dart';
import '../motion/pressable.dart';

enum MobileTab { home, wallets, assistant, more }

/// The phone's bottom navigation: الرئيسية · المحافظ · [+ إضافة] · عم فلوس · المزيد («العمليات» is the first row of
/// «المزيد»; the website's phone bar keeps its own order).
/// Translucent so content glides under it (the Scaffold uses extendBody);
/// the current tab's pill and icon animate, every tap ticks a haptic.
class MallyBottomNav extends StatelessWidget {
  const MallyBottomNav({super.key, required this.current, required this.onTab});

  final MobileTab current;
  final ValueChanged<MobileTab> onTab;

  static const height = 68.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Semantics(
      container: true,
      label: context.t('التنقل الرئيسي'),
      child: DecoratedBox(
        decoration: BoxDecoration(
          // Opaque: content passing under it must not show through the labels (no live blur, by design).
          color: p.isDark ? const Color(0xFF0D1013) : Colors.white,
          border: Border(top: BorderSide(color: p.isDark ? const Color(0x14FFFFFF) : MallyColors.slate200)),
        ),
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: SizedBox(
            height: height,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 576),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _NavItem(tab: MobileTab.home, icon: _line(LucideIcons.house), label: 'الرئيسية', active: current == MobileTab.home, onTab: onTab),
                    _NavItem(tab: MobileTab.wallets, icon: _line(LucideIcons.wallet), label: 'المحافظ', active: current == MobileTab.wallets, onTab: onTab),
                    const Expanded(child: _AddLabel()),
                    _NavItem(tab: MobileTab.assistant, icon: (color, active) => UncleStar(size: 25, color: active ? null : color), label: 'عم فلوس', active: current == MobileTab.assistant, onTab: onTab),
                    _NavItem(tab: MobileTab.more, icon: _line(LucideIcons.layoutGrid), label: 'المزيد', active: current == MobileTab.more, onTab: onTab),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A tab's drawing in the bar's colour for it (the star has its own once its tab is open).
typedef _TabIcon = Widget Function(Color color, bool active);

_TabIcon _line(IconData icon) => (color, _) => Icon(icon, size: 22, color: color);

class _NavItem extends StatelessWidget {
  const _NavItem({required this.tab, required this.icon, required this.label, required this.active, required this.onTab});

  final MobileTab tab;
  final _TabIcon icon;
  final String label;
  final bool active;
  final ValueChanged<MobileTab> onTab;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = active ? p.brandText : p.textMuted;
    final duration = context.motion(Motion.medium);
    return Expanded(
      child: Semantics(
        selected: active,
        child: Pressable(
          onTap: () => onTab(tab),
          haptic: PressHaptic.selection,
          scale: 0.9,
          semanticLabel: context.t(label),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: duration,
                curve: Motion.easeOutSoft,
                width: active ? 56 : 40,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: active ? p.brandSoft : Colors.transparent, borderRadius: BorderRadius.circular(16)),
                child: AnimatedScale(scale: active ? 1.06 : 1, duration: duration, curve: Motion.easeOutSoft, child: icon(color, active)),
              ),
              const SizedBox(height: 4),
              ExcludeSemantics(
                child: AnimatedDefaultTextStyle(
                  duration: duration,
                  style: TextStyle(fontFamily: 'Cairo', fontSize: 11, height: 1.2, fontWeight: active ? FontWeight.w800 : FontWeight.w600, color: color),
                  child: Text(context.t(label), maxLines: 1, overflow: TextOverflow.fade, softWrap: false),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The centre slot of the bar: only the «إضافة» label — the button itself is
/// [MallyAddButton], placed by [AddButtonLocation] so its whole area takes taps.
class _AddLabel extends StatelessWidget {
  const _AddLabel();

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ExcludeSemantics(child: Text(context.t('إضافة'), style: TextStyle(fontSize: 11, height: 1.2, fontWeight: FontWeight.w700, color: context.palette.textMuted))),
        ),
      );
}

/// The raised centre "+" (58 dp, brand gradient, ringed by the page colour) — the Scaffold's floating action button.
class MallyAddButton extends StatelessWidget {
  const MallyAddButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Pressable(
      onTap: onTap,
      haptic: PressHaptic.light,
      scale: 0.92,
      semanticLabel: context.t('إضافة عملية'),
      child: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [MallyColors.brand500, MallyColors.brand700]),
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: p.background, width: 5, strokeAlign: BorderSide.strokeAlignOutside),
          boxShadow: const [BoxShadow(color: Color(0x610B8A6D), blurRadius: 22, offset: Offset(0, 10))],
        ),
        child: const Icon(LucideIcons.plus, size: 28, color: Colors.white),
      ),
    );
  }
}

/// Puts [MallyAddButton] in the bar's centre slot, its top 20 dp above the bar (web: -mt-5).
class AddButtonLocation extends FloatingActionButtonLocation {
  const AddButtonLocation();

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry geometry) {
    final x = (geometry.scaffoldSize.width - geometry.floatingActionButtonSize.width) / 2;
    // contentBottom is the top edge of the bottom navigation bar.
    return Offset(x, geometry.contentBottom - 20);
  }
}
