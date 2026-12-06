import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../motion/pressable.dart';

/// One row of a list card (web ObligationRow / RecentActivity row): a tinted
/// icon tile, a title (with an optional badge), a subtitle and a trailing
/// amount. 68 dp tall at least — comfortable for a thumb.
class ListRow extends StatelessWidget {
  const ListRow({super.key, required this.leading, required this.title, required this.subtitle, required this.trailing, this.badge, this.onTap});

  final Widget leading;
  final String title;
  final Widget subtitle;
  final Widget trailing;
  final Widget? badge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Narrow screens: the badge wraps under the title instead of being clipped.
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.text)),
                        ?badge,
                      ],
                    ),
                    const SizedBox(height: 3),
                    DefaultTextStyle.merge(style: TextStyle(fontSize: 12, color: p.textMuted, height: 1.4), child: subtitle),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// A hairline between rows inside a glass card, inset past the icon.
class RowDivider extends StatelessWidget {
  const RowDivider({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 66),
        child: Divider(height: 1, thickness: 1, color: context.palette.isDark ? const Color(0x0FFFFFFF) : context.palette.divider),
      );
}
