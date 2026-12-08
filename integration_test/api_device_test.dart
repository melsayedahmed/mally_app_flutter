import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/features/transactions/widgets/tx_row.dart';
import 'package:mally/ui/shell/bottom_nav.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

/// On the phone, against the laptop's local API (`adb reverse tcp:4000 tcp:4000`):
/// sign in through the screen, the session kept in the Android Keystore, the
/// first-run wizard when the account hasn't finished it, the dashboard's real figures, an expense recorded from «+» and found in the
/// list, then deleted. Uses the development account of the local database only.
///   flutter test integration_test/api_device_test.dart --flavor direct -d DEVICE_ID
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester tester, [int seconds = 3]) async {
    for (var i = 0; i < seconds * 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  testWidgets('sign in, record an expense, find it, delete it — on the real API', (tester) async {
    tester.testTextInput.register();
    // A fresh session for the test: the Keystore entry is written and read through the real persistence.
    const persistence = SecureCookiePersistence();
    await persistence.write({});
    final repos = AppRepositories.api(persistence: persistence);
    await tester.pumpWidget(MallyApp(repositories: repos));
    await settle(tester);

    await tester.enterText(find.byType(TextField).at(0), 'flutter.dev@mally.test');
    await tester.enterText(find.byType(TextField).at(1), 'FlutterDev2026');
    await tester.tap(find.byType(PrimaryButton));
    await settle(tester, 5);

    // An account that hasn't finished the first-run wizard lands there: go through it as a user would (saved by the server).
    if (find.text('الخطوة 1 من 6').evaluate().isNotEmpty) {
      for (final button in ['لنبدأ', 'التالي', 'التالي', 'تخطي الآن', 'التالي', 'ابدأ استخدام مالي']) {
        await tester.tap(find.text(button).last);
        await settle(tester, 3);
      }
    }
    expect(find.text('إجمالي أرصدة المحافظ'), findsOneWidget, reason: 'the real dashboard after signing in');
    expect((await persistence.read()).containsKey('pfm_session'), isTrue, reason: 'the session is kept in the Keystore');

    // «+» → expense.
    await tester.tap(find.byType(MallyAddButton));
    await settle(tester, 1);
    await tester.tap(find.text('مصروف').last);
    await settle(tester, 3);
    final stamp = 'جهاز ${DateTime.now().millisecondsSinceEpoch % 100000}';
    await tester.enterText(find.byType(TextField).first, '7.25');
    await tester.tap(find.text('أكل').first);
    await tester.enterText(find.byType(TextField).at(1), stamp);
    await tester.pump();
    await tester.ensureVisible(find.widgetWithText(PrimaryButton, 'حفظ'));
    await tester.tap(find.widgetWithText(PrimaryButton, 'حفظ'));
    // The confirmation shows for 2.6 s: look while it is up.
    var confirmed = false;
    for (var i = 0; i < 16 && !confirmed; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      confirmed = find.text('تم تسجيل المصروف').evaluate().isNotEmpty;
    }
    expect(confirmed, isTrue, reason: 'the server confirmed the expense');
    await settle(tester, 3);

    await tester.tap(find.text('العمليات'));
    await settle(tester, 4);
    final row = find.widgetWithText(TxRow, 'أكل · $stamp');
    final anyRow = find.textContaining(stamp);
    expect(anyRow, findsWidgets, reason: 'the new expense is in the month\'s list');

    // Open it, delete it.
    await tester.tap(row.evaluate().isNotEmpty ? row.first : anyRow.first);
    await settle(tester, 3);
    await tester.tap(find.text('حذف').last);
    await settle(tester, 1);
    await tester.tap(find.text('حذف').last);
    var deleted = false;
    for (var i = 0; i < 16 && !deleted; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      deleted = find.text('تم حذف المصروف').evaluate().isNotEmpty;
    }
    expect(deleted, isTrue, reason: 'the server deleted the expense');
    await settle(tester, 3);
    expect(find.textContaining(stamp), findsNothing);
  });
}
