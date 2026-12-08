import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/data/transactions/transaction_json.dart';
import 'package:mally/data/transactions/transaction_models.dart';
import 'package:mally/features/transactions/transactions_controller.dart';
import 'package:mally/features/transactions/widgets/tx_row.dart';
import 'package:material_ui/material_ui.dart';

/// A movement kind this build doesn't know (P1·S12). An older build failed the whole list — the home page, the
/// month's movements, a wallet's statement — on one kind added to the server later. Now it is «حركة أخرى»: never
/// income or expense, no sign of its own (the direction is the server's), its own kind kept; balances and running
/// balances still come from the server. Illustrative data.
void main() {
  Map<String, dynamic> row(String? kind) => {
        'kind': kind,
        'sourceId': 9,
        'walletId': 2,
        'walletName': 'حساب البنك',
        'currency': 'EGP',
        'date': '2026-12-01',
        'amount': '250.00',
        'description': null,
        'createdAt': '2026-12-01T10:00:00Z',
      };

  group('reading', () {
    test('every kind the server sends today is known, the same way as before', () {
      for (final k in MovementKind.values.where((k) => k != MovementKind.unknown)) {
        expect(MovementKind.fromApi(k.api), k);
        expect(ledgerMovementFromJson(row(k.api)).rawKind, k.api);
      }
      expect(MovementKind.fromApi('expense_refund'), MovementKind.expenseRefund);
      expect(MovementKind.fromApi('consolidation_adjustment_out'), MovementKind.consolidationAdjustmentOut);
    });

    test('a kind added later never fails: «حركة أخرى», no class of income or expense, no direction; its own kind kept', () {
      for (final raw in ['a_kind_added_later', '', null]) {
        final m = ledgerMovementFromJson(row(raw));
        expect(m.kind, MovementKind.unknown);
        expect((m.kind.movementClass, m.kind.effect, m.kind.isInflow, m.kind.label), (MovementClass.other, 0, false, 'حركة أخرى'));
        expect(m.amount, Money.parse('250'));
      }
      expect(ledgerMovementFromJson(row('a_kind_added_later')).rawKind, 'a_kind_added_later');
      // A whole list with one of them still reads.
      final list = [for (final k in ['income', 'a_kind_added_later', 'expense']) ledgerMovementFromJson(row(k))];
      expect(list.map((m) => m.kind), [MovementKind.income, MovementKind.unknown, MovementKind.expense]);
    });

    test('in the list it is neither money in nor money out', () {
      final item = MovementItem(ledgerMovementFromJson(row('a_kind_added_later')));
      expect(item.inflow, isFalse);
      expect(item.signedAmount, Money.parse('250'));
      expect(MovementItem(ledgerMovementFromJson(row('expense'))).signedAmount, Money.parse('-250'));
    });
  });

  testWidgets('its row: «حركة أخرى», a neutral icon, the amount without a sign', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(SettingsScope(
      settings: AppSettings(),
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: Column(children: [
            TxRow(item: MovementItem(ledgerMovementFromJson(row('a_kind_added_later'))), onTap: () {}),
            TxRow(item: MovementItem(ledgerMovementFromJson(row('expense_refund'))), onTap: () {}),
          ]),
        ),
      ),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('حركة أخرى'), findsOneWidget);
    expect(find.text('استرداد مصروف'), findsOneWidget);
    expect(find.textContaining('+'), findsOneWidget);
  });
}
