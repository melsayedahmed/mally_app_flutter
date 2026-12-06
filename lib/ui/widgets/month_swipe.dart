import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';

/// A horizontal swipe on [child] steps the month: towards the earlier side
/// shows the previous one. Earlier lies at the reading start — left in
/// English, right in Arabic. Screen readers get «الشهر السابق» / «الشهر التالي».
class MonthSwipe extends StatelessWidget {
  const MonthSwipe({super.key, required this.child, required this.onStep, required this.canGoNext});

  final Widget child;

  /// −1 (previous month) or +1 (next month).
  final ValueChanged<int> onStep;
  final bool canGoNext;

  @override
  Widget build(BuildContext context) {
    final ltr = Directionality.of(context) == TextDirection.ltr;
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: context.t('الشهر السابق')): () => onStep(-1),
        if (canGoNext) CustomSemanticsAction(label: context.t('الشهر التالي')): () => onStep(1),
      },
      child: GestureDetector(
        onHorizontalDragEnd: (details) {
          final v = details.primaryVelocity ?? 0;
          if (v.abs() < 250) return;
          onStep((v > 0) == ltr ? -1 : 1);
        },
        child: child,
      ),
    );
  }
}
