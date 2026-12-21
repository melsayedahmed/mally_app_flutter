import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/features/installments/line_look.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('an installment line: «مستحق» yellow; on its own due day «مستحق اليوم» orange; the rest as before', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: Builder(builder: (c) => (ctx = c, const SizedBox()).$2)));
    final today = DateTime(2026, 12, 21);
    final billed = installmentLineLook(ctx, 'due', DateTime(2026, 12, 28), today: today);
    final turn = installmentLineLook(ctx, 'due', DateTime(2026, 12, 21, 9), today: today);
    expect((billed.$3, billed.$2), ('مستحق', const Color(0xFFA16207)));
    expect((turn.$3, turn.$2), ('مستحق اليوم', const Color(0xFFEA580C)));
    expect(installmentLineLook(ctx, 'upcoming', DateTime(2026, 12, 21), today: today).$3, 'قادم', reason: 'only a line already due turns orange');
    expect(installmentLineLook(ctx, 'paid', DateTime(2026, 12, 21), today: today).$3, 'مدفوع');
  });
}
