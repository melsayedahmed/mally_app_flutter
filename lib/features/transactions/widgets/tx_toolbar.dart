import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/strings.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/palette.dart';
import '../../../core/theme/tokens.dart';
import '../../../ui/motion/pressable.dart';
import '../transactions_controller.dart';

/// Search, the filter button and the type chips, pinned under the header so
/// they stay in reach while the list scrolls. Transparent at rest; the page
/// colour and a hairline once the list passes under it.
class TxToolbarSliver extends StatelessWidget {
  const TxToolbarSliver({super.key, required this.controller, required this.search, required this.onFilters, required this.gutter});

  final TransactionsController controller;
  final TextEditingController search;
  final VoidCallback onFilters;
  final double gutter;

  static const extent = 124.0;

  @override
  Widget build(BuildContext context) => SliverPersistentHeader(
        pinned: true,
        delegate: _ToolbarDelegate(
          gutter: gutter,
          builder: (context, elevated) => _Toolbar(controller: controller, search: search, onFilters: onFilters, gutter: gutter, elevated: elevated),
        ),
      );
}

class _ToolbarDelegate extends SliverPersistentHeaderDelegate {
  _ToolbarDelegate({required this.builder, required this.gutter});

  final Widget Function(BuildContext context, bool elevated) builder;
  final double gutter;

  @override
  double get minExtent => TxToolbarSliver.extent;
  @override
  double get maxExtent => TxToolbarSliver.extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => builder(context, overlapsContent || shrinkOffset > 0);

  @override
  bool shouldRebuild(_ToolbarDelegate old) => old.gutter != gutter;
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.controller, required this.search, required this.onFilters, required this.gutter, required this.elevated});

  final TransactionsController controller;
  final TextEditingController search;
  final VoidCallback onFilters;
  final double gutter;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AnimatedContainer(
      duration: context.motion(Motion.medium),
      curve: Motion.easeOutSoft,
      decoration: BoxDecoration(
        color: elevated ? p.background : p.background.withValues(alpha: 0),
        border: Border(bottom: BorderSide(color: elevated ? (p.isDark ? const Color(0x14FFFFFF) : MallyColors.slate200) : Colors.transparent)),
      ),
      child: ValueListenableBuilder<TxFilters>(
        valueListenable: controller.filters,
        builder: (context, f, _) => Column(
          children: [
            const SizedBox(height: 10),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: Row(
                children: [
                  Expanded(child: _SearchField(controller: search, onChanged: controller.setSearch)),
                  const SizedBox(width: 8),
                  _FilterButton(count: f.count, onTap: onFilters),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: gutter),
                children: [
                  for (final chip in TypeChip.values) ...[
                    if (chip != TypeChip.all) const SizedBox(width: 8),
                    _TypeChip(label: context.t(chip.label), selected: f.chip == chip, onTap: () => controller.setChip(chip)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _SearchField extends StatefulWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_changed);
    widget.controller.addListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final focused = _focus.hasFocus;
    final hasText = widget.controller.text.isNotEmpty;
    return AnimatedContainer(
      duration: context.motion(Motion.fast),
      height: 48,
      padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
      decoration: BoxDecoration(
        color: p.isDark ? const Color(0x0DFFFFFF) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: focused ? (p.isDark ? MallyColors.brand400 : MallyColors.brand500) : (p.isDark ? const Color(0x17FFFFFF) : MallyColors.slate200), width: focused ? 1.5 : 1),
        boxShadow: focused ? [BoxShadow(color: MallyColors.brand500.withValues(alpha: 0.16), blurRadius: 0, spreadRadius: 3)] : null,
      ),
      child: Row(
        children: [
          Icon(LucideIcons.search, size: 18, color: focused ? p.brandText : p.textFaint),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              onChanged: widget.onChanged,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _focus.unfocus(),
              style: TextStyle(fontSize: 15, color: p.textStrong),
              cursorColor: p.brandText,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: context.t('بحث بالاسم أو الملاحظة أو المبلغ'),
                hintStyle: TextStyle(fontSize: 14, color: p.textFaint),
                hintMaxLines: 1,
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: context.motion(Motion.fast),
            transitionBuilder: (child, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: a, child: child)),
            child: hasText
                ? Tooltip(
                    key: const ValueKey('clear'),
                    message: context.t('مسح البحث'),
                    child: Pressable(
                      onTap: () {
                        widget.controller.clear();
                        widget.onChanged('');
                      },
                      scale: 0.85,
                      semanticLabel: context.t('مسح البحث'),
                      child: SizedBox.square(dimension: 40, child: Icon(LucideIcons.x, size: 17, color: p.textMuted)),
                    ),
                  )
                : const SizedBox(key: ValueKey('none'), width: 8),
          ),
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final on = count > 0;
    final label = on ? context.t('الفلاتر ({0} مفعّل)', [count]) : context.t('الفلاتر');
    return Tooltip(
      message: label,
      child: Pressable(
        onTap: onTap,
        scale: 0.92,
        haptic: PressHaptic.selection,
        semanticLabel: label,
        child: AnimatedContainer(
          duration: context.motion(Motion.fast),
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: on ? p.brandSoft : (p.isDark ? const Color(0x0DFFFFFF) : Colors.white),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: on ? (p.isDark ? MallyColors.brand400 : MallyColors.brand500) : (p.isDark ? const Color(0x17FFFFFF) : MallyColors.slate200)),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Icon(LucideIcons.slidersHorizontal, size: 20, color: on ? p.brandText : p.textMuted),
              PositionedDirectional(
                top: -6,
                end: -6,
                child: AnimatedScale(
                  scale: on ? 1 : 0,
                  duration: context.motion(Motion.medium),
                  curve: Motion.easeOutSoft,
                  child: Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: MallyColors.brand600, shape: BoxShape.circle, border: Border.all(color: p.background, width: 2)),
                    child: Text('$count', style: const TextStyle(fontSize: 10.5, height: 1, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A type chip: solid when chosen (web), the colour change animated.
class _TypeChip extends StatelessWidget {
  const _TypeChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final solid = p.isDark ? MallyColors.slate100 : MallyColors.slate900;
    return Semantics(
      selected: selected,
      child: Pressable(
        onTap: onTap,
        scale: 0.94,
        haptic: PressHaptic.selection,
        semanticLabel: label,
        child: AnimatedContainer(
          duration: context.motion(Motion.medium),
          curve: Motion.easeOutSoft,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? solid : (p.isDark ? const Color(0x0AFFFFFF) : Colors.white),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? solid : (p.isDark ? const Color(0x17FFFFFF) : MallyColors.slate200)),
          ),
          child: ExcludeSemantics(
            child: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: selected ? (p.isDark ? MallyColors.slate900 : Colors.white) : p.text)),
          ),
        ),
      ),
    );
  }
}
