import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/period/period.dart';
import '../../core/theme/palette.dart';
import '../../data/more/more_repositories.dart';
import '../../data/transactions/transaction_writes.dart' show Transfer;
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/surfaces.dart';
import '../planning/common.dart';
import '../transactions/tx_form_screen.dart';
import '../transactions/widgets/transfer_sheet.dart';
import '../wealth/kit.dart';
import '../../data/wallets/payment_instruments.dart';

/// «التحويلات بين المحافظ» (web TransfersPage): every movement between your
/// own wallets, month by month, by wallet. A transfer is neither income nor
/// an expense — it changes no total, only where the money is (the source
/// wallet goes down by the amount and its fee, the destination up). New
/// transfers use the same form as «+» → تحويل; tapping one opens its details
/// (edit, delete) — one implementation, no duplicate.
class TransfersScreen extends StatefulWidget {
  const TransfersScreen({super.key, this.walletId});

  final int? walletId;

  @override
  State<TransfersScreen> createState() => _TransfersScreenState();
}

class _TransfersScreenState extends State<TransfersScreen> {
  MonthPeriod _month = MonthPeriod.of(DateTime.now());
  late int? _wallet = widget.walletId;
  List<Wallet>? _wallets;

  /// Transfers made with this payment instrument on either side (P1·S7); its choices follow the chosen wallet.
  int? _instrument;
  List<PaymentInstrument> _instruments = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final repos = Repos.of(context);
      try {
        final w = await repos.wallets.list();
        if (mounted) setState(() => _wallets = w);
      } on WriteFailure {
        if (mounted) setState(() => _wallets = const []);
      }
      try {
        final list = await repos.instruments.list();
        if (mounted) setState(() => _instruments = list);
      } catch (_) {
        // Without them the list is only not filtered by instrument.
      }
    });
  }

  /// A wallet drops a chosen instrument of another wallet.
  void _chooseWallet(int? id) => setState(() {
        _wallet = id;
        final i = _instruments.where((x) => x.id == _instrument).firstOrNull;
        if (id != null && i != null && i.walletId != id) _instrument = null;
      });

  Future<void> _new() async {
    final message = await openTxForm(context, kind: FormKind.transfer, walletId: _wallet);
    if (message != null && mounted) Repos.of(context).changed();
  }

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.transfers;
    final p = context.palette;
    final now = MonthPeriod.of(DateTime.now());
    return PlanningScaffold(
      title: context.t('التحويلات بين المحافظ'),
      actions: [IconButton(tooltip: context.t('تحويل جديد'), icon: const Icon(LucideIcons.plus), onPressed: _new)],
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: PeriodStepper(label: context.monthLabel(_month.year, _month.month), canNext: _month.isBefore(now), onStep: (d) => setState(() => _month = _month.shift(d))),
        ),
        if ((_wallets ?? const []).length > 1)
          SizedBox(
            height: 48,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), children: [
              ChoicePill(label: context.t('كل المحافظ'), selected: _wallet == null, onTap: () => _chooseWallet(null)),
              for (final w in _wallets!) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: ChoicePill(label: w.name, icon: LucideIcons.wallet, selected: _wallet == w.id, onTap: () => _chooseWallet(w.id))),
            ]),
          ),
        if (instrumentFilterOptions(_instruments, walletId: _wallet).isNotEmpty)
          SizedBox(
            height: 48,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), children: [
              ChoicePill(label: context.t('كل وسائل الدفع'), selected: _instrument == null, onTap: () => setState(() => _instrument = null)),
              for (final i in instrumentFilterOptions(_instruments, walletId: _wallet))
                Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: ChoicePill(label: instrumentLabel(i, context.t), icon: LucideIcons.creditCard, selected: _instrument == i.id, onTap: () => setState(() => _instrument = i.id))),
            ]),
          ),
        Expanded(
          child: ServerView<TransfersPage>(
            reloadKey: '${_month.year}-${_month.month}-$_wallet-$_instrument',
            load: () => repo.list(year: _month.year, month: _month.month, walletId: _wallet, instrumentId: _instrument, pageSize: 100),
            builder: (context, page, _) {
              if (page.items.isEmpty) {
                return ListView(padding: const EdgeInsets.all(16), children: [
                  EmptyCard(
                    icon: LucideIcons.arrowLeftRight,
                    title: context.t('لا توجد تحويلات في هذا الشهر'),
                    text: context.t('التحويل ينقل المال بين محافظك — لا يُحسب دخلاً ولا مصروفاً.'),
                    action: PrimaryButton(label: context.t('تحويل جديد'), icon: LucideIcons.plus, onPressed: _new),
                  ),
                ]);
              }
              final byDay = <DateTime, List<Transfer>>{};
              for (final t in page.items) {
                byDay.putIfAbsent(t.date, () => []).add(t);
              }
              return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
                GlassSurface(
                  padding: const EdgeInsets.all(14),
                  child: Column(children: [
                    KeyValue(context.t('عدد التحويلات'), Text(context.count(page.total))),
                    for (final t in page.totals) KeyValue(context.t('إجمالي المحوَّل'), SignedMoney(t.amount, currency: t.currency)),
                  ]),
                ),
                if (page.hasMore) Padding(padding: const EdgeInsets.only(top: 8), child: FootNote(context.t('تظهر أحدث {0} تحويلات من {1}.', [page.items.length, page.total]))),
                for (final e in byDay.entries) ...[
                  Padding(padding: const EdgeInsets.fromLTRB(4, 16, 4, 6), child: Text(context.dayHeading(e.key, DateTime.now()), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.textMuted))),
                  GlassSurface(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(children: [for (final t in e.value) _TransferRow(t: t)]),
                  ),
                ],
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

class _TransferRow extends StatelessWidget {
  const _TransferRow({required this.t});

  final Transfer t;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: () => showTransferDetails(context, t.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          IconTile(icon: LucideIcons.arrowLeftRight, background: neutralFlowSoft(p), foreground: neutralFlow(p), size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${t.fromWalletName}  ${Directionality.of(context) == TextDirection.rtl ? '←' : '→'}  ${t.toWalletName}',maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.text)),
              if (t.fromInstrumentName != null || t.toInstrumentName != null)
                Text(
                  [if (t.fromInstrumentName != null) '${t.fromWalletName}: ${t.fromInstrumentName}', if (t.toInstrumentName != null) '${t.toWalletName}: ${t.toInstrumentName}'].map((s) => context.t('عبر {0}', [s])).join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: p.textMuted),
                ),
              if ((t.notes ?? '').isNotEmpty) Text(t.notes!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.textFaint)),
              if (t.feeAmount.isPositive) Text(context.t('رسوم {0}', [moneyLabel(context, t.feeAmount, currency: t.fromCurrency)]), style: TextStyle(fontSize: 11.5, color: p.warning)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            SignedMoney(t.amount, currency: t.fromCurrency, style: const TextStyle(fontWeight: FontWeight.w800)),
            if (t.isConversion && t.toAmount != null) Text(moneyLabel(context, t.toAmount!, currency: t.toCurrency), style: TextStyle(fontSize: 11.5, color: p.textMuted)),
          ]),
        ]),
      ),
    );
  }
}
