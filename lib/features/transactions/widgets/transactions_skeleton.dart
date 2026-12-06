import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/strings.dart';
import '../../../ui/widgets/states.dart';

/// The list's shape while it loads (web: two days of rows), under one shimmer.
class TransactionsSkeleton extends StatelessWidget {
  const TransactionsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.t('جارٍ تحميل العمليات'),
      child: const ExcludeSemantics(
        child: Shimmer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SkeletonBox(width: 110, height: 14, radius: 6),
              SizedBox(height: 14),
              SkeletonBox(width: 130, height: 13, radius: 6),
              SizedBox(height: 10),
              _CardBone(rows: 3),
              SizedBox(height: 18),
              SkeletonBox(width: 120, height: 13, radius: 6),
              SizedBox(height: 10),
              _CardBone(rows: 2),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardBone extends StatelessWidget {
  const _CardBone({required this.rows});

  final int rows;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (var i = 0; i < rows; i++)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  SkeletonBox(width: 40, height: 40, radius: 13),
                  SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [SkeletonBox(width: 130, height: 12), SizedBox(height: 8), SkeletonBox(width: 90, height: 10)])),
                  SkeletonBox(width: 70, height: 14),
                ],
              ),
            ),
        ],
      );
}
