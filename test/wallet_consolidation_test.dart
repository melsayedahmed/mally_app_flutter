import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/json.dart';
import 'package:mally/core/i18n/strings.dart' show loadServerEnglish;
import 'package:mally/core/money/money.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/data/transactions/transaction_models.dart';
import 'package:mally/data/transactions/transaction_writes.dart';
import 'package:mally/data/wallets/consolidations.dart';
import 'package:mally/data/wallets/wallets_repository.dart';
import 'package:mally/features/wallets/consolidation.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// Merging a wallet into an account on the phone (P1·S9), as the server (S8) and the web: which wallets can be
/// merged and where, the balance answer turned into the two amounts the server expects, the server's preview read as
/// it is, a wallet's merge section (merged into / merged here, undo), the step-by-step screen sending the preview's
/// hash, the adjustment as a movement of its own class, and a merge transfer read with its link. Illustrative data.
void main() {
  Wallet wallet(int id, String name, {String status = 'active', bool isCreditCard = false, String currency = 'EGP', String balance = '0'}) => Wallet(
        id: id,
        name: name,
        type: WalletType.bank,
        currency: currency,
        status: status,
        color: 0xFF2563EB,
        balance: Money.parse(balance),
        openingBalance: Money.zero,
        openingDate: DateTime(2026),
        isCreditCard: isCreditCard,
      );
  final bank = wallet(1, 'حساب البنك', balance: '13000');
  final oldCard = wallet(2, 'كارت البنك القديم', balance: '1700');
  final visa = wallet(3, 'فيزا', isCreditCard: true);
  final usd = wallet(4, 'دولار', currency: 'USD');
  final archived = wallet(5, 'محفظة مؤرشفة', status: 'archived');
  final all = [bank, oldCard, visa, usd, archived];

  final previewJson = <String, dynamic>{
    'source': {'id': 2, 'name': 'كارت البنك القديم', 'currency': 'EGP', 'status': 'active', 'balance': '1700.00', 'openingDate': '2026-01-01', 'movements': 2, 'firstDate': '2026-03-01', 'lastDate': '2026-03-05', 'instruments': 0},
    'target': {'id': 1, 'name': 'حساب البنك', 'currency': 'EGP', 'status': 'active', 'balance': '13000.00', 'openingDate': '2026-01-01'},
    'breakdown': {'opening': '0.00', 'transfersWithTarget': '2000.00', 'other': '-300.00'},
    'possibleDuplicates': [
      {'kind': 'expense', 'date': '2026-03-05', 'amount': '300.00', 'sourceDescription': 'سوبر ماركت', 'targetDescription': null},
    ],
    'treatment': {'transferAmount': '1700.00', 'adjustmentAmount': '0.00', 'problem': null},
    'after': {'sourceBalance': '0.00', 'targetBalance': '14700.00', 'netWorthChange': '0.00'},
    'bankCheck': null,
    'settings': [
      {'key': 'recurring', 'rowId': 7, 'name': 'اشتراك شهري'},
      {'key': 'salary_schedule', 'rowId': 9, 'name': ''},
    ],
    'goalWarning': false,
    'notMoving': ['fee_rule'],
    'instrument': {'kind': 'debit_card', 'name': 'كارت البنك القديم', 'lastFour': null},
    'renameTo': null,
    'blockers': <Json>[],
    'previewHash': 'a' * 64,
  };
  final mergeJson = <String, dynamic>{
    'id': 1,
    'sourceWalletId': 2,
    'sourceWalletName': 'كارت البنك القديم',
    'targetWalletId': 1,
    'targetWalletName': 'حساب البنك',
    'instrumentId': 30,
    'instrumentName': 'كارت البنك القديم',
    'date': '2026-12-01',
    'transferId': 40,
    'transferAmount': '1000.00',
    'adjustmentAmount': '700.00',
    'currency': 'EGP',
    'settings': <Json>[],
    'renamedFrom': null,
    'createdAt': '2026-12-01T10:00:00Z',
    'undoneAt': null,
  };

  group('what can be merged, and where', () {
    test('a wallet that is neither a credit card nor archived; into an active account of the same currency', () {
      expect([bank, oldCard, visa, usd, archived].map(canMergeFrom), [true, true, false, true, false]);
      expect(mergeTargets(all, oldCard).map((w) => w.id), [1]);
      expect(mergeTargets(all, usd), isEmpty);
      expect(mergeTargets(all, null), isEmpty);
    });

    test('the balance answer becomes a transfer, an adjustment or both, always adding up to the balance', () {
      final b = Money.parse('1700');
      expect(treatmentAmounts(TreatmentMode.transfer, b, ''), ('1700.00', '0.00'));
      expect(treatmentAmounts(TreatmentMode.adjustment, b, ''), ('0.00', '1700.00'));
      expect(treatmentAmounts(TreatmentMode.split, b, '1000'), ('1000.00', '700.00'));
      expect(treatmentAmounts(TreatmentMode.split, b, '2000'), isNull);
      expect(treatmentAmounts(TreatmentMode.split, b, 'x'), isNull);
      expect(treatmentAmounts(TreatmentMode.adjustment, Money.zero, ''), ('0.00', '0.00'));
    });

    test('the request, the preview and a merge read and write the server’s shapes', () {
      final request = ConsolidationRequest(sourceWalletId: 2, targetWalletId: 1, date: DateTime(2026, 12, 8), transferAmount: '1000.00', adjustmentAmount: '700.00', instrumentKind: 'debit_card', lastFour: '4821');
      expect(request.toJson(), {
        'sourceWalletId': 2,
        'targetWalletId': 1,
        'date': '2026-12-08',
        'transferAmount': '1000.00',
        'adjustmentAmount': '700.00',
        'instrument': {'kind': 'debit_card', 'name': '', 'lastFour': '4821'},
        'renameSource': false,
        'bankBalance': null,
      });
      final p = ConsolidationPreview.fromJson(previewJson);
      expect((p.sourceName, p.targetName, p.movements, p.blocked, p.previewHash.length), ('كارت البنك القديم', 'حساب البنك', 2, false, 64));
      expect((p.transfersWithTarget, p.other, p.targetAfter), (Money.parse('2000'), Money.parse('-300'), Money.parse('14700')));
      expect(p.settings.map((s) => settingLine(s)), ['عملية متكررة: اشتراك شهري', 'جدول الراتب']);
      final m = WalletConsolidation.fromJson(mergeJson);
      expect((m.sourceWalletId, m.targetWalletId, m.undone), (2, 1, false));
      expect(mergedInto([m], 2)?.id, 1);
      expect(mergedHere([m], 1).map((c) => c.id), [1]);
      final undone = WalletConsolidation.fromJson({...mergeJson, 'undoneAt': '2026-12-02T10:00:00Z'});
      expect(mergedInto([undone], 2), isNull);
      expect(mergedHere([undone], 1), isEmpty);
    });

    test('the adjustment is a movement of its own class (never income or expense); a merge transfer carries its link', () {
      final k = MovementKind.fromApi('consolidation_adjustment_out');
      expect((k.effect, k.movementClass), (-1, MovementClass.adjustment));
      final t = Transfer.fromJson({
        'id': 40, 'date': '2026-12-01', 'amount': '1000.00', 'fromWalletId': 2, 'toWalletId': 1, 'fromWalletName': 'كارت البنك القديم', 'toWalletName': 'حساب البنك', //
        'feeAmount': '0.00', 'applyFee': false, 'createdAt': '2026-12-01T10:00:00Z', 'updatedAt': '2026-12-01T10:00:00Z', 'consolidationId': 1,
      });
      expect(t.consolidationId, 1);
    });
  });

  group('screens', () {
    Future<void> host(WidgetTester tester, Widget child, {AppRepositories? repos, Locale locale = const Locale('ar'), bool page = false}) async {
      tester.view.physicalSize = const Size(390 * 3, 900 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(SettingsScope(
        settings: AppSettings(),
        child: Repos(
          repositories: repos ?? demoRepos(transactionsLatency: Duration.zero),
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: locale,
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: page ? child : Scaffold(body: SingleChildScrollView(child: child)),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> steps(WidgetTester tester, [int n = 6]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    final merge = WalletConsolidation.fromJson(mergeJson);
    Widget card(Wallet w, List<WalletConsolidation> list) => ConsolidationsCard(wallet: w, consolidations: list, onMerge: () {}, onUndo: (_) {});

    testWidgets('an account lists what was merged into it, with undo; an old wallet says where it went; a mergeable wallet offers the merge', (tester) async {
      await host(tester, card(bank, [merge]));
      expect(find.text('محافظ مدمجة في «حساب البنك»'), findsOneWidget);
      expect(find.text('كارت البنك القديم'), findsOneWidget);
      expect(find.text('تراجع'), findsOneWidget);
      await host(tester, card(wallet(2, 'كارت البنك القديم', status: 'archived'), [merge]));
      expect(find.textContaining('تم دمجها في «حساب البنك»'), findsOneWidget);
      expect(find.text('تراجع عن الدمج'), findsOneWidget);
      expect(find.text('دمج في حساب'), findsNothing);
      await host(tester, card(oldCard, const []));
      expect(find.text('دمج في حساب'), findsOneWidget);
      await host(tester, card(visa, const []));
      expect(find.text('دمج المحافظ'), findsNothing);
      await host(tester, card(archived, const []));
      expect(find.text('دمج المحافظ'), findsNothing);
    });

    testWidgets('the preview: both sides, where the balance came from, duplicates, what moves, what stays, what never changes', (tester) async {
      await host(tester, ConsolidationPreviewView(preview: ConsolidationPreview.fromJson(previewJson), currency: 'EGP'));
      expect(find.text('المحفظة القديمة: «كارت البنك القديم»'), findsOneWidget);
      expect(find.text('صافي التحويلات مع «حساب البنك»'), findsOneWidget);
      expect(find.text('عمليات ممكن تكون متكررة (للعلم فقط)'), findsOneWidget);
      expect(find.text('• عملية متكررة: اشتراك شهري'), findsOneWidget);
      expect(find.textContaining('قاعدة رسوم التحويل'), findsOneWidget);
      expect(find.text('كل عمليات المحفظة القديمة تبقى عليها كما هي، ولا تنتقل'), findsOneWidget);
      final blocked = ConsolidationPreview.fromJson({
        ...previewJson,
        'blockers': [
          {'code': 'negative_balance', 'message': 'رصيد «كارت» أقل من صفر'},
        ],
      });
      await host(tester, ConsolidationPreviewView(preview: blocked, currency: 'EGP'));
      expect(find.text('رصيد «كارت» أقل من صفر'), findsOneWidget);
    });

    testWidgets('the steps: the main account, the preview, the balance answer, then a confirmation carrying the preview’s hash', (tester) async {
      final fake = _FakeConsolidations(ConsolidationPreview.fromJson(previewJson), WalletConsolidation.fromJson(mergeJson));
      final d = demoRepos(transactionsLatency: Duration.zero);
      final repos = AppRepositories(
        auth: d.auth, dashboard: d.dashboard, transactions: d.transactions, onboarding: d.onboarding, notifications: d.notifications, //
        wallets: _Wallets(all), writes: d.writes, search: d.search, settlements: d.settlements, cards: d.cards, installments: d.installments,
        associations: d.associations, recurring: d.recurring, instruments: d.instruments, consolidations: fake,
      );
      await host(tester, ConsolidationWizardScreen(source: oldCard, today: DateTime(2026, 12, 8)), repos: repos, page: true);
      await steps(tester);
      // Only the account of the same currency is offered.
      expect(find.text('حساب البنك'), findsOneWidget);
      expect(find.text('دولار'), findsNothing);
      await tester.tap(find.text('حساب البنك'));
      await steps(tester, 2);
      await tester.tap(find.text('التالي'));
      await steps(tester);
      expect(fake.previews.last.targetWalletId, 1);
      expect(find.text('الطرفان'), findsOneWidget);
      await tester.tap(find.text('التالي'));
      await steps(tester);
      await tester.tap(find.text('نفس الفلوس متسجلة مرتين'));
      await steps(tester);
      expect((fake.previews.last.transferAmount, fake.previews.last.adjustmentAmount), ('0.00', '1700.00'));
      await tester.tap(find.text('التالي'));
      await steps(tester);
      await tester.tap(find.text('تأكيد الدمج'));
      await steps(tester, 8);
      expect(fake.confirmed, hasLength(1));
      expect((fake.confirmed.single.$1.adjustmentAmount, fake.confirmed.single.$2), ('1700.00', 'a' * 64));
    });

    testWidgets('English: the new texts in English, the account’s own names as written', (tester) async {
      await tester.runAsync(() => loadServerEnglish(rootBundle));
      await host(tester, card(bank, [merge]), locale: const Locale('en'));
      expect(find.text('Merging wallets'), findsOneWidget);
      expect(find.text('Wallets merged into “حساب البنك”'), findsOneWidget);
      await host(tester, ConsolidationPreviewView(preview: ConsolidationPreview.fromJson(previewJson), currency: 'EGP'), locale: const Locale('en'));
      expect(find.text('Both sides'), findsOneWidget);
      expect(find.text('Possible duplicates (for information only)'), findsOneWidget);
      expect(find.text('• Recurring record: اشتراك شهري'), findsOneWidget);
      expect(find.text("What won't change"), findsOneWidget);
    });
  });
}

class _FakeConsolidations implements ConsolidationsRepository {
  _FakeConsolidations(this.result, this.merged);

  final ConsolidationPreview result;
  final WalletConsolidation merged;
  final previews = <ConsolidationRequest>[];
  final confirmed = <(ConsolidationRequest, String)>[];

  @override
  Future<List<WalletConsolidation>> list() async => const [];

  @override
  Future<ConsolidationPreview> preview(ConsolidationRequest request) async {
    previews.add(request);
    return result;
  }

  @override
  Future<WalletConsolidation> confirm(ConsolidationRequest request, {required String previewHash, required String requestId}) async {
    confirmed.add((request, previewHash));
    return merged;
  }

  @override
  Future<ConsolidationUndo> undo(int id) async => throw UnimplementedError();
}

class _Wallets implements WalletsRepository {
  _Wallets(this.items);

  final List<Wallet> items;

  @override
  Future<List<Wallet>> list() async => items;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
