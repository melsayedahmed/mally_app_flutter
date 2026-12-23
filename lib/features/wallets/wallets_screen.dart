import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/motion/motion.dart';
import '../../core/period/period.dart';
import '../../core/theme/palette.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/motion/entrance.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/shell/bottom_nav.dart';
import '../../ui/shell/mobile_header.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/surfaces.dart';
import '../transactions/tx_form_screen.dart';
import '../transfers/transfers_screen.dart';
import '../cards/cards_screen.dart' show openCard;
import '../../data/more/more_repositories.dart' show WalletTrend;
import '../../data/server_repo.dart';
import '../../ui/widgets/choices.dart' show ToggleRow;
import '../../ui/widgets/form_controls.dart';
import '../../data/wallets/payment_instruments.dart';
import 'wallet_card.dart';
import 'wallet_detail_screen.dart';
import 'wallet_form_screen.dart';

IconData walletIcon(WalletType t) => switch (t) {
      WalletType.cash => LucideIcons.banknote,
      WalletType.bank => LucideIcons.landmark,
      WalletType.eWallet => LucideIcons.smartphone,
      WalletType.card => LucideIcons.creditCard,
      WalletType.other => LucideIcons.wallet,
    };

/// Σ per currency, the account's currency first (never across currencies). Exact.
List<(String, Money)> totalsByCurrency(Iterable<(String, Money)> items, {String first = 'EGP'}) {
  final sums = <String, Money>{};
  for (final (c, m) in items) {
    sums[c] = (sums[c] ?? Money.zero) + m;
  }
  final keys = sums.keys.toList()..sort((a, b) => a == first ? -1 : (b == first ? 1 : a.compareTo(b)));
  return [for (final k in keys) (k, sums[k]!)];
}

/// «المحافظ» (web MobileWalletList): your money per currency — never added
/// across currencies; credit cards are owed, not owned, so they stay out of the
/// total and their debt shows apart. Then each wallet with its balance;
/// archived ones on request.
class WalletsScreen extends StatefulWidget {
  const WalletsScreen({super.key, required this.period, this.changes});

  final SelectedPeriod period;
  final Listenable? changes;

  @override
  State<WalletsScreen> createState() => _WalletsScreenState();
}

class _WalletsScreenState extends State<WalletsScreen> {
  List<Wallet>? _wallets;
  String? _error;
  bool _showArchived = false;
  int _request = 0;
  // The web's extras: the 30-day trends, the saved order (mode + custom ids) and a reorder draft.
  Map<int, WalletTrend> _trends = const {};
  bool _trendsLoading = true;

  /// Each wallet's active payment methods (labels), for its card; none when they can't be loaded.
  Map<int, List<String>> _instruments = const {};
  String _mode = 'custom';
  List<int>? _draft;
  bool _savingOrder = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    widget.changes?.addListener(_load);
  }

  @override
  void dispose() {
    widget.changes?.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    if (_wallets == null) setState(() => _error = null);
    try {
      final repos = Repos.of(context);
      final list = await repos.wallets.list();
      if (mounted && request == _request) {
        setState(() {
          _wallets = list;
          _error = null;
        });
      }
      // The trends and the order come after the balances (and never block them; the demo has none).
      try {
        final order = await repos.parity.walletExtras.order();
        if (mounted && request == _request) setState(() => _mode = order.text('mode', 'custom'));
      } catch (_) {}
      try {
        final all = await repos.instruments.list();
        final byWallet = <int, List<String>>{};
        for (final i in all.where((i) => i.isActive)) {
          (byWallet[i.walletId] ??= []).add(instrumentLabel(i));
        }
        if (mounted && request == _request) setState(() => _instruments = byWallet);
      } catch (_) {}
      try {
        final trends = await repos.parity.walletExtras.trends();
        if (mounted && request == _request) setState(() => (_trends = trends, _trendsLoading = false));
      } catch (_) {
        if (mounted && request == _request) setState(() => _trendsLoading = false);
      }
    } on WriteFailure catch (e) {
      if (mounted && request == _request && _wallets == null) setState(() => _error = e.message);
    }
  }

  Future<void> _open(Wallet w) async {
    // A card's ledger opens as the card (its dues, purchases and payments).
    if (w.isCreditCard) {
      final cards = await Repos.of(context).cards.overview();
      final card = cards.cards.where((c) => c.walletId == w.id).firstOrNull;
      if (card != null && mounted) return openCard(context, card.id);
    }
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WalletDetailScreen(wallet: w, period: widget.period)));
  }

  /// The web's sortWallets: archived last, then the mode, ties keep the custom order (the API's).
  List<Wallet> _sorted(List<Wallet> list) {
    final pos = {for (var i = 0; i < list.length; i++) list[i].id: i};
    int byMode(Wallet a, Wallet b) => switch (_mode) {
          'name' => a.name.compareTo(b.name),
          'balance_desc' => b.balance.compareTo(a.balance),
          'balance_asc' => a.balance.compareTo(b.balance),
          _ => 0,
        };
    return [...list]..sort((a, b) {
        final arch = (a.status == 'archived' ? 1 : 0).compareTo(b.status == 'archived' ? 1 : 0);
        if (arch != 0) return arch;
        final m = byMode(a, b);
        return m != 0 ? m : pos[a.id]!.compareTo(pos[b.id]!);
      });
  }

  Future<void> _setMode(String mode) async {
    setState(() => _mode = mode);
    try {
      await Repos.of(context).parity.walletExtras.saveOrder(mode);
    } catch (_) {}
  }

  Future<void> _saveDraft() async {
    final ids = _draft;
    if (ids == null) return;
    setState(() => _savingOrder = true);
    final repos = Repos.of(context);
    try {
      await repos.parity.walletExtras.saveOrder('custom', ids);
      if (!mounted) return;
      setState(() => (_draft = null, _mode = 'custom'));
      repos.changed();
      showDone(context, context.t('تم حفظ الترتيب'));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    } finally {
      if (mounted) setState(() => _savingOrder = false);
    }
  }

  Future<void> _add() async {
    final message = await openWalletForm(context);
    if (message != null && mounted) showDone(context, context.t(message));
  }

  Future<void> _transfer() async {
    final message = await openTxForm(context, kind: FormKind.transfer);
    if (message != null && mounted) showDone(context, context.t(message));
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final gutter = width < 360 ? 12.0 : 16.0;
    final bottom = MallyBottomNav.height + MediaQuery.paddingOf(context).bottom + 36;
    return AmbientBackground(
      child: RefreshIndicator(
        onRefresh: _load,
        edgeOffset: DashboardHeaderSliver.height + MediaQuery.paddingOf(context).top,
        color: context.palette.brandText,
        child: EntranceScope(
          key: ValueKey(_wallets == null),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              ValueListenableBuilder<MonthPeriod>(
                valueListenable: widget.period,
                builder: (context, p, _) => DashboardHeaderSliver(periodLabel: context.monthLabel(p.year, p.month)),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(gutter, 6, gutter, 0),
                sliver: SliverList.list(children: _content(context)),
              ),
              SliverToBoxAdapter(child: SizedBox(height: bottom)),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context) {
    final p = context.palette;
    final title = Padding(
      padding: const EdgeInsets.only(left: 4, right: 4),
      child: Row(
        children: [
          Expanded(child: Semantics(header: true, child: Text(context.t('المحافظ'), style: TextStyle(fontSize: 26, height: 1.3, fontWeight: FontWeight.w800, color: p.textStrong, letterSpacing: -0.3)))),
          Tooltip(
            message: context.t('إضافة محفظة'),
            child: Pressable(
              onTap: _add,
              scale: 0.9,
              haptic: PressHaptic.selection,
              semanticLabel: context.t('إضافة محفظة'),
              child: Container(width: 44, height: 44, decoration: BoxDecoration(color: p.brandSoft, borderRadius: BorderRadius.circular(14)), child: Icon(LucideIcons.plus, size: 22, color: p.brandText)),
            ),
          ),
        ],
      ),
    );
    final wallets = _wallets;
    if (wallets == null) {
      if (_error != null) {
        return [title, const SizedBox(height: 16), GlassSurface(child: StateMessage(icon: LucideIcons.cloudOff, tone: StateTone.error, title: context.t('تعذر تحميل البيانات'), description: context.t(_error!), actionLabel: context.t('إعادة المحاولة'), onAction: _load))];
      }
      return [title, const SizedBox(height: 14), const Shimmer(child: Column(children: [SkeletonBox(height: 130, radius: 24), SizedBox(height: 16), SkeletonBox(height: 72, radius: 18), SizedBox(height: 10), SkeletonBox(height: 72, radius: 18), SizedBox(height: 10), SkeletonBox(height: 72, radius: 18)]))];
    }
    if (wallets.isEmpty) {
      return [
        title,
        const SizedBox(height: 16),
        GlassSurface(child: StateMessage(icon: LucideIcons.wallet, tone: StateTone.brand, title: context.t('لا توجد محافظ'), description: context.t('أضف محفظتك الأولى: الكاش أو حسابك البنكي أو محفظتك الإلكترونية.'), actionLabel: context.t('إضافة محفظة'), onAction: _add)),
      ];
    }
    final owned = wallets.where((w) => !w.isCreditCard).toList();
    final cards = wallets.where((w) => w.isCreditCard).toList();
    final totals = totalsByCurrency([for (final w in owned) (w.currency, w.balance)]);
    final debts = totalsByCurrency([for (final w in cards) (w.currency, w.balance.isNegative ? -w.balance : Money.zero)]).where((d) => d.$2.isPositive).toList();
    final archived = owned.where((w) => w.status == 'archived').length;
    final shown = _sorted(owned.where((w) => _showArchived || w.status != 'archived').toList());
    return [
      title,
      const SizedBox(height: 12),
      Entrance(
        index: 0,
        child: HeroSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t(totals.length > 1 ? 'إجمالي أموالك في كل المحافظ — لكل عملة وحدها' : 'إجمالي أموالك في كل المحافظ'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.textMuted)),
              const SizedBox(height: 6),
              for (final (currency, sum) in totals)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: AnimatedMoneyText(sum, currency: currency, style: TextStyle(fontSize: totals.length > 1 ? 28 : 34, fontWeight: FontWeight.w800, height: 1.25, color: sum.isNegative ? p.expense : p.textStrong, letterSpacing: -0.6)),
                ),
              if (debts.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Icon(LucideIcons.creditCard, size: 15, color: p.cardDebt),
                  Text(context.t('مديونية البطاقات'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.cardDebt)),
                  for (final (c, d) in debts) MoneyText(d, currency: c, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.cardDebt)),
                ]),
              ],
              const SizedBox(height: 14),
              Pressable(
                onTap: owned.where((w) => w.isActive).length < 2 ? null : _transfer,
                haptic: PressHaptic.light,
                semanticLabel: context.t('تحويل بين المحافظ'),
                child: Container(
                  height: 46,
                  decoration: BoxDecoration(color: p.brandSoft, borderRadius: BorderRadius.circular(15)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [Icon(LucideIcons.arrowLeftRight, size: 18, color: p.brandText), const SizedBox(width: 8), ExcludeSemantics(child: Text(context.t('تحويل بين المحافظ'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.brandText)))],
                  ),
                ),
              ),
              // Every transfer made, by month and wallet (it was a row of «المزيد»).
              Center(
                child: TextButton.icon(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const TransfersScreen())),
                  icon: Icon(LucideIcons.history, size: 16, color: p.textMuted),
                  label: Text(context.t('كل التحويلات'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textMuted)),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),
      Entrance(index: 1, child: _orderBar(context, wallets.length)),
      const SizedBox(height: 10),
      if (_draft != null)
        ..._reorder(context, owned)
      else ...[
        for (final currency in {for (final w in shown) w.currency}) ...[
          if (shown.map((w) => w.currency).toSet().length > 1) Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 6), child: Text(currency, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textMuted))),
          for (final w in shown.where((w) => w.currency == currency))
            Padding(padding: const EdgeInsets.only(bottom: 12), child: Entrance(index: 1, child: WalletCard(wallet: w, trend: _trends[w.id], trendsLoading: _trendsLoading, instruments: _instruments[w.id] ?? const [], onTap: () => _open(w)))),
        ],
        if (cards.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(context.t('البطاقات الائتمانية'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textMuted)),
          Text(context.t('مديونيتها التزام عليك — لا تُحسب ضمن أرصدة المحافظ'), style: TextStyle(fontSize: 12, color: p.textMuted)),
          const SizedBox(height: 8),
          for (final w in cards) Padding(padding: const EdgeInsets.only(bottom: 12), child: WalletCard(wallet: w, trend: _trends[w.id], trendsLoading: _trendsLoading, onTap: () => _open(w))),
        ],
        if (archived > 0)
          ToggleRow(title: context.t('عرض المحافظ المؤرشفة ({0})', [archived]), value: _showArchived, onChanged: (v) => setState(() => _showArchived = v)),
      ],
      const SizedBox(height: 8),
      Text(context.t('الرصيد محسوب من الرصيد الافتتاحي وكل العمليات المسجلة على المحفظة، ولا يُدخل يدوياً.'), style: TextStyle(fontSize: 12, height: 1.6, color: p.textMuted)),
    ];
  }

  static const _sortLabels = {'custom': 'الترتيب المخصص', 'name': 'الاسم من أ إلى ي', 'balance_desc': 'الرصيد من الأعلى للأقل', 'balance_asc': 'الرصيد من الأقل للأعلى'};

  /// «عرض حسب» and «ترتيب المحافظ» (saved with the account, as on the web); while reordering, cancel / save.
  Widget _orderBar(BuildContext context, int count) {
    final p = context.palette;
    if (_draft != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(context.t('استخدم الأسهم لتحريك المحفظة، ثم احفظ الترتيب.'), style: TextStyle(fontSize: 13, color: p.textMuted)),
        if (_mode != 'custom') Text(context.t('سيُحفظ هذا كترتيبك المخصص ويُعرض بدلاً من «{0}».', [context.t(_sortLabels[_mode]!)]), style: TextStyle(fontSize: 12, color: p.textMuted)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: _savingOrder ? null : () => setState(() => _draft = null), child: Text(context.t('إلغاء')))),
          const SizedBox(width: 8),
          Expanded(child: PrimaryButton(label: context.t('حفظ الترتيب'), icon: LucideIcons.check, height: 44, phase: _savingOrder ? ButtonPhase.loading : ButtonPhase.idle, onPressed: _saveDraft)),
        ]),
      ]);
    }
    return Row(children: [
      Text('${context.t('عرض حسب')} ', style: TextStyle(fontSize: 13, color: p.textMuted)),
      Expanded(
        child: PopupMenuButton<String>(
          tooltip: context.t('عرض حسب'),
          onSelected: _setMode,
          itemBuilder: (_) => [for (final e in _sortLabels.entries) CheckedPopupMenuItem(value: e.key, checked: _mode == e.key, child: Text(context.t(e.value)))],
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: p.cardBorder)),
            child: Row(children: [
              Expanded(child: Text(context.t(_sortLabels[_mode] ?? _mode), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text))),
              Icon(LucideIcons.chevronDown, size: 16, color: p.textMuted),
            ]),
          ),
        ),
      ),
      if (count > 1) ...[
        const SizedBox(width: 8),
        TextButton.icon(
          onPressed: () => setState(() => _draft = [for (final w in _sorted(_wallets!.where((w) => !w.isCreditCard).toList())) w.id]),
          icon: const Icon(LucideIcons.arrowUpDown, size: 16),
          label: Text(context.t('ترتيب المحافظ')),
        ),
      ],
    ]);
  }

  List<Widget> _reorder(BuildContext context, List<Wallet> owned) {
    final ids = _draft!;
    final byId = {for (final w in owned) w.id: w};
    void move(int i, int to) => setState(() {
          final next = [...ids];
          final id = next.removeAt(i);
          next.insert(to, id);
          _draft = next;
        });
    return [
      for (var i = 0; i < ids.length; i++)
        if (byId[ids[i]] != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: WalletCard(
              wallet: byId[ids[i]]!,
              trend: _trends[ids[i]],
              trendsLoading: _trendsLoading,
              onTap: () {},
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: context.t('تحريك لأعلى'), icon: const Icon(LucideIcons.chevronUp), onPressed: i == 0 ? null : () => move(i, i - 1)),
                IconButton(tooltip: context.t('تحريك لأسفل'), icon: const Icon(LucideIcons.chevronDown), onPressed: i == ids.length - 1 ? null : () => move(i, i + 1)),
              ]),
            ),
          ),
    ];
  }

}

/// A wallet with its type and balance; a card shows what is owed.
class WalletRow extends StatelessWidget {
  const WalletRow({super.key, required this.wallet, required this.onTap});

  final Wallet wallet;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final w = wallet;
    final color = Color(w.color);
    final owed = w.isCreditCard && w.balance.isNegative;
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      child: AnimatedOpacity(
        opacity: w.isActive ? 1 : 0.6,
        duration: context.motion(Motion.fast),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 70),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                IconTile(icon: walletIcon(w.type), background: color.withValues(alpha: p.isDark ? 0.2 : 0.12), foreground: p.isDark ? Color.lerp(color, Colors.white, 0.35)! : color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(w.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
                      const SizedBox(height: 2),
                      Text(
                        [
                          context.t(w.type.label),
                          if (w.currency != 'EGP') w.currency,
                          if (w.isSavings) context.t('ادخار'),
                          if (w.status == 'archived') context.t('مؤرشفة') else if (w.status == 'inactive') context.t('غير نشطة'),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: p.textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (w.isCreditCard) Text(context.t(owed ? 'المبلغ المستحق' : 'لا يوجد مستحق'), style: TextStyle(fontSize: 10.5, color: p.textMuted)),
                    MoneyText(
                      owed ? -w.balance : w.balance,
                      currency: w.currency,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: owed ? p.cardDebt : (w.balance.isNegative ? p.expense : p.textStrong)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
