import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/repositories.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/cards/cards_repository.dart';
import '../../data/sms/bank_sms_parser.dart';
import '../../data/sms/bank_sms_service.dart';
import '../../data/wallets/payment_instruments.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../transactions/tx_form_screen.dart';

/// «رسائل البنك» (P2): the switch, what it does and never does, and the records suggested from bank messages — each
/// recorded only when the user saves it («تسجيل» opens the add form filled in) or dropped («تجاهل»).

/// «الحساب اللي آخره 4321 تبع أنهي محفظة؟» — asked once per account or card number a message names that no payment
/// method has yet. The answer is kept as a payment method on that wallet (on the server: every phone knows it after),
/// so the next messages about it find their wallet, and a move between two known accounts becomes one transfer.
/// «مش حسابي» never asks about it again; «بعدين» asks next time. Returns the payment methods as they are now.
/// The payment methods a message is matched against, with the credit cards' own last four ([withCreditCards]).
Future<List<PaymentInstrument>> smsInstruments(AppRepositories repos) async {
  final list = await repos.instruments.list();
  try {
    return withCreditCards(list, (await repos.cards.overview()).cards);
  } catch (_) {
    return list;
  }
}

Future<List<PaymentInstrument>> linkUnknownEndings(BuildContext context, SmsTransaction s, List<PaymentInstrument> instruments) async {
  final sms = BankSms.instance;
  final unknown = unknownEndings(s, instruments, sms.ignoredFours);
  if (unknown.isEmpty || !context.mounted) return instruments;
  final repos = Repos.of(context);
  List<Wallet> wallets;
  try {
    wallets = [for (final w in await repos.wallets.list()) if (takesInstruments(w)) w];
  } on WriteFailure {
    return instruments;
  }
  // Credit cards too: their number is kept on the card itself (its «آخر 4 أرقام»).
  var cards = <CreditCard>[];
  try {
    cards = [for (final c in (await repos.cards.overview()).cards) if (c.status != 'archived') c];
  } catch (_) {
    // Without them only the wallets are offered.
  }
  if (wallets.isEmpty && cards.isEmpty) return instruments;
  var changed = false;
  for (final e in unknown) {
    if (!context.mounted) break;
    final answer = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _WhichWalletSheet(four: e.four, account: e.account, wallets: wallets, cards: e.account ? const [] : cards),
    );
    if (answer == 'ignore') {
      await sms.ignoreFour(e.four);
    } else if (answer is _CardPick) {
      try {
        final c = await repos.cards.get(answer.cardId);
        await repos.cards.update(c.id, cardDraftOf(c, lastFour: e.four), keep: c.raw);
        changed = true;
      } on WriteFailure catch (err) {
        if (context.mounted) showProblem(context, context.t(err.message));
      }
    } else if (answer is int) {
      try {
        await repos.instruments.create(InstrumentInput(
          walletId: answer,
          kind: e.account ? InstrumentKind.bankingApp : InstrumentKind.debitCard,
          name: e.account ? 'حساب •••• ${e.four}' : 'كارت •••• ${e.four}',
          lastFour: e.four,
        ));
        changed = true;
      } on WriteFailure catch (err) {
        if (context.mounted) showProblem(context, context.t(err.message));
      }
    }
  }
  if (!changed) return instruments;
  repos.changed();
  try {
    return await smsInstruments(repos);
  } on WriteFailure {
    return instruments;
  }
}

/// A credit card chosen in [_WhichWalletSheet] (a wallet is its id).
class _CardPick {
  const _CardPick(this.cardId);

  final int cardId;
}

class _WhichWalletSheet extends StatefulWidget {
  const _WhichWalletSheet({required this.four, required this.account, required this.wallets, this.cards = const []});

  final String four;
  final bool account;
  final List<Wallet> wallets;

  /// Credit cards (a card number only): choosing one keeps the number on the card.
  final List<CreditCard> cards;

  @override
  State<_WhichWalletSheet> createState() => _WhichWalletSheetState();
}

class _WhichWalletSheetState extends State<_WhichWalletSheet> {
  int? _walletId;
  int? _cardId;

  /// The chosen card's own number, when it has another one (it is replaced).
  String? get _replacing {
    final four = widget.cards.where((c) => c.id == _cardId).firstOrNull?.lastFour ?? '';
    return four.isEmpty || four == widget.four ? null : four;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
            context.t(widget.account ? 'الحساب اللي آخره {0} تبع أنهي محفظة؟' : 'الكارت اللي آخره {0} تبع أنهي محفظة؟', [widget.four]),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong),
          ),
          const SizedBox(height: 4),
          Text(context.t('هنسألك مرة واحدة بس: بعد كده أي رسالة عنه هتتسجل على المحفظة دي لوحدها.'), style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textMuted)),
          const SizedBox(height: 12),
          if (widget.wallets.isNotEmpty)
            ChoiceGroup(label: context.t('المحفظة'), children: [
              for (final w in widget.wallets)
                ChoicePill(label: w.name, dot: Color(w.color), selected: _walletId == w.id, onTap: () => setState(() {
                    _walletId = w.id;
                    _cardId = null;
                  })),
            ]),
          if (widget.cards.isNotEmpty) ...[
            const SizedBox(height: 10),
            ChoiceGroup(label: context.t('بطاقات الائتمان'), children: [
              for (final c in widget.cards)
                ChoicePill(
                  label: (c.lastFour ?? '').isEmpty ? c.name : '${c.name} •••• ${c.lastFour}',
                  icon: LucideIcons.creditCard,
                  selected: _cardId == c.id,
                  onTap: () => setState(() {
                    _walletId = null;
                    _cardId = c.id;
                  }),
                ),
            ]),
          ],
          if (_replacing case final old?) ...[
            const SizedBox(height: 8),
            Text(context.t('آخر 4 أرقام المحفوظة للبطاقة ({0}) هتتغير لـ {1}.', [old, widget.four]), style: TextStyle(fontSize: 12, color: p.warning)),
          ],
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _walletId == null && _cardId == null ? null : () => Navigator.of(context).pop<Object>(_cardId != null ? _CardPick(_cardId!) : _walletId),
            icon: const Icon(LucideIcons.check, size: 18),
            label: Text(context.t('حفظ')),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: TextButton(onPressed: () => Navigator.of(context).pop('later'), child: Text(context.t('بعدين')))),
            Expanded(child: TextButton(onPressed: () => Navigator.of(context).pop('ignore'), child: Text(context.t('مش حسابي')))),
          ]),
        ]),
      ),
    );
  }
}

/// Opens a suggestion in the add form; resolved once it is saved. A number the message names that no payment method
/// has yet is asked about first ([linkUnknownEndings]). A move between two of the user's own accounts
/// ([transferForSms]) opens as one transfer between their wallets, and its other bank's message goes with it.
/// Returns the payment methods as they are now (one may have been added).
Future<List<PaymentInstrument>> recordSuggestion(BuildContext context, SmsTransaction s, List<PaymentInstrument> instruments) async {
  instruments = await linkUnknownEndings(context, s, instruments);
  if (!context.mounted) return instruments;
  final move = transferForSms(s, instruments);
  final i = instrumentForSms(s, instruments);
  final saved = await Navigator.of(context).push<String>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => move != null
        ? TxFormScreen(
            kind: FormKind.transfer,
            prefill: TxPrefill(amount: s.amount, date: s.date, walletId: move.from.walletId, instrumentId: instrumentIdForRecord(move.from), toWalletId: move.to.walletId, toInstrumentId: instrumentIdForRecord(move.to)),
          )
        : TxFormScreen(
            kind: s.direction == SmsDirection.debit ? FormKind.expense : FormKind.income,
            prefill: TxPrefill(amount: s.amount, date: s.date, walletId: i?.walletId, instrumentId: instrumentIdForRecord(i), description: s.merchant, currency: s.currency),
          ),
  ));
  if (saved == null) return instruments;
  await BankSms.instance.resolve(s, asTransfer: move != null);
  if (context.mounted) showDone(context, context.t(saved));
  return instruments;
}

class BankSmsScreen extends StatefulWidget {
  const BankSmsScreen({super.key});

  @override
  State<BankSmsScreen> createState() => _BankSmsScreenState();
}

class _BankSmsScreenState extends State<BankSmsScreen> {
  final _sms = BankSms.instance;
  List<PaymentInstrument> _instruments = const [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _sms.load();
      await _loadInstruments();
    });
  }

  Future<void> _loadInstruments() async {
    try {
      final list = await smsInstruments(Repos.of(context));
      if (mounted) setState(() => _instruments = list);
    } catch (_) {
      // Without them a suggestion opens without a wallet.
    }
  }

  Future<void> _toggle(bool on) async {
    setState(() => _busy = true);
    try {
      if (on) {
        final ok = await _sms.enable();
        if (!ok && mounted) showProblem(context, context.t('الموبايل مانع قراءة الرسائل — اسمح بها لمالي من إعدادات الموبايل ← التطبيقات ← مالي ← الأذونات، ثم شغّلها هنا.'));
      } else {
        await _sms.disable();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scan() async {
    setState(() => _busy = true);
    try {
      final before = _sms.pending.value.length;
      await _sms.scan();
      final added = _sms.pending.value.length - before;
      if (mounted) showDone(context, added > 0 ? context.t('{0} عملية جديدة من رسائل البنك', [added]) : context.t('مفيش رسائل بنك جديدة'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        title: Text(context.t('رسائل البنك'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
      ),
      body: AmbientBackground(
        child: ListenableBuilder(
          listenable: Listenable.merge([_sms.enabled, _sms.pending, _sms.lastScan]),
          builder: (context, _) => ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              // The switch first, then what waits for the user, then how it works.
              GlassSurface(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ToggleRow(
                    icon: LucideIcons.messageSquareText,
                    title: context.t('قراءة رسائل البنك'),
                    subtitle: context.t('اقتراح العمليات من رسائل البنوك والمحافظ'),
                    value: _sms.enabled.value,
                    onChanged: _busy ? null : _toggle,
                  ),
                  if (_sms.enabled.value) ...[
                    const SizedBox(height: 8),
                    Row(children: [
                      OutlinedButton.icon(onPressed: _busy ? null : _scan, icon: const Icon(LucideIcons.refreshCw, size: 16), label: Text(context.t('افحص الرسائل الآن'))),
                      const SizedBox(width: 10),
                      if (_sms.lastScan.value != null) Expanded(child: Text(context.t('آخر فحص: {0}', [context.timestamp(_sms.lastScan.value!)]), style: text.copyWith(fontSize: 11.5))),
                    ]),
                  ],
                ]),
              ),
              if (_sms.enabled.value) ...[
                const SizedBox(height: 14),
                Text(context.t('عمليات مقترحة'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
                const SizedBox(height: 8),
                if (_sms.pending.value.isEmpty)
                  GlassSurface(padding: const EdgeInsets.all(14), child: Text(context.t('مفيش عمليات مستنية. أي رسالة بنك جديدة هتظهر هنا لما تفتح التطبيق.'), style: text))
                else
                  for (final s in visibleSuggestions(_sms.pending.value, _instruments).reversed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SmsSuggestionCard(
                        suggestion: s,
                        instrument: instrumentForSms(s, _instruments),
                        transfer: transferForSms(s, _instruments),
                        onRecord: () async {
                          final now = await recordSuggestion(context, s, _instruments);
                          if (mounted) setState(() => _instruments = now);
                        },
                        onDismiss: () => _sms.resolve(s, asTransfer: transferForSms(s, _instruments) != null),
                      ),
                    ),
              ],
              const SizedBox(height: 14),
              GlassSurface(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(
                    context.t('لما تشغّلها، كل ما تفتح التطبيق بيقرأ رسائل البنوك والمحافظ المعروفة بس (زي الأهلي ومصر وCIB وإنستاباي وفودافون كاش) ويقترح عليك العملية: المبلغ، والكارت ومحفظته من وسائل الدفع، والتاجر. مفيش حاجة بتتسجل غير لما تأكدها بنفسك.'),
                    style: text,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.t('الرسائل بتتقري على موبايلك بس: نصها مش بيتبعت لمالي ولا بيتحفظ، وباقي رسائلك مش بتتقري خالص. لما تقفلها القراءة بتقف والاقتراحات بتتمسح.'),
                    style: text.copyWith(fontWeight: FontWeight.w700, color: p.text),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One suggestion: in or out, the amount, the shop, the card and its wallet, the day; «تسجيل» and «تجاهل». A move
/// between two of the user's own accounts shows as one transfer, from one wallet to the other.
class SmsSuggestionCard extends StatelessWidget {
  const SmsSuggestionCard({super.key, required this.suggestion, required this.instrument, required this.onRecord, required this.onDismiss, this.dismissLabel = 'تجاهل', this.transfer});

  final SmsTransaction suggestion;
  final PaymentInstrument? instrument;
  final ({PaymentInstrument from, PaymentInstrument to})? transfer;
  final VoidCallback onRecord;
  final VoidCallback onDismiss;
  final String dismissLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = suggestion;
    final out = s.direction == SmsDirection.debit;
    final amount = Money.parse(s.amount);
    final move = transfer;
    if (move != null) {
      return GlassSurface(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(LucideIcons.arrowLeftRight, size: 18, color: p.brandText),
            const SizedBox(width: 8),
            Expanded(child: Text(context.t('تحويل بين حساباتك'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong))),
            MoneyText(amount, currency: s.currency, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: p.textStrong)),
          ]),
          const SizedBox(height: 4),
          Text(
            '${context.t('من {0} إلى {1}', [move.from.walletName, move.to.walletName])} · ${context.shortDate(s.date)} · ${s.sender}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: p.textMuted),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(onPressed: onDismiss, child: Text(context.t(dismissLabel))),
            const SizedBox(width: 4),
            FilledButton.icon(onPressed: onRecord, icon: const Icon(LucideIcons.check, size: 16), label: Text(context.t('تسجيل'))),
          ]),
        ]),
      );
    }
    final where = instrument != null
        ? '${instrument!.walletName} · ${instrumentLabel(instrument!, context.t)}'
        : s.lastFour != null
            ? context.t('كارت ينتهي بـ {0} — اختار محفظته', [s.lastFour!])
            : context.t('اختار المحفظة');
    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(out ? LucideIcons.arrowUpRight : LucideIcons.arrowDownLeft, size: 18, color: out ? p.expense : p.income),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              s.merchant ?? context.t(out ? 'مصروف' : 'دخل'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong),
            ),
          ),
          MoneyText(out ? -amount : amount, currency: s.currency, signed: true, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: out ? p.text : p.income)),
        ]),
        const SizedBox(height: 4),
        Text('$where · ${context.shortDate(s.date)} · ${s.sender}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.textMuted)),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(onPressed: onDismiss, child: Text(context.t(dismissLabel))),
          const SizedBox(width: 4),
          FilledButton.icon(onPressed: onRecord, icon: const Icon(LucideIcons.check, size: 16), label: Text(context.t('تسجيل'))),
        ]),
      ]),
    );
  }
}

/// On the home page while suggestions wait: how many, one tap to them. Nothing when there are none.
class BankSmsBanner extends StatelessWidget {
  const BankSmsBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ValueListenableBuilder<List<SmsTransaction>>(
      valueListenable: BankSms.instance.pending,
      builder: (context, pending, _) {
        if (pending.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Pressable(
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BankSmsScreen())),
            semanticLabel: context.t('{0} عملية من رسائل البنك مستنية تأكيدك', [pending.length]),
            child: GlassSurface(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                Icon(LucideIcons.messageSquareText, size: 20, color: p.brandText),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(context.t('{0} عملية من رسائل البنك مستنية تأكيدك', [pending.length]), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.textStrong)),
                ),
                Icon(Directionality.of(context) == TextDirection.rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight, size: 18, color: p.textFaint),
              ]),
            ),
          ),
        );
      },
    );
  }
}

/// Opening the app with suggestions waiting: one at a time, «تسجيل» (the add form, filled in), «مش عملية» (never again)
/// or «بعدين» (they wait, on the home page and in «رسائل البنك»). True when put off.
Future<bool> confirmBankSmsOnOpen(BuildContext context) async {
  final sms = BankSms.instance;
  List<PaymentInstrument> instruments = const [];
  try {
    instruments = await smsInstruments(Repos.of(context));
  } catch (_) {
    // Without them a suggestion opens without a wallet.
  }
  while (sms.pending.value.isNotEmpty) {
    if (!context.mounted) return false;
    final visible = visibleSuggestions(sms.pending.value, instruments);
    final s = visible.first;
    final left = visible.length;
    final move = transferForSms(s, instruments);
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => _ConfirmSheet(suggestion: s, instrument: instrumentForSms(s, instruments), transfer: move, left: left),
    );
    if (!context.mounted) return false;
    if (choice == 'record') {
      instruments = await recordSuggestion(context, s, instruments);
      if (sms.pending.value.any((p) => p.key == s.key)) return true; // The form was closed without saving.
    } else if (choice == 'dismiss') {
      await sms.resolve(s, asTransfer: move != null);
    } else {
      return true;
    }
  }
  return false;
}

class _ConfirmSheet extends StatelessWidget {
  const _ConfirmSheet({required this.suggestion, required this.instrument, required this.left, this.transfer});

  final SmsTransaction suggestion;
  final PaymentInstrument? instrument;
  final ({PaymentInstrument from, PaymentInstrument to})? transfer;
  final int left;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final out = suggestion.direction == SmsDirection.debit;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(context.t(transfer != null ? 'أكّد التحويل ده؟' : (out ? 'أكّد المصروف ده؟' : 'أكّد الدخل ده؟')), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
          const SizedBox(height: 4),
          Text(
            left > 1 ? context.t('لقيناه في رسالة من {0} — فيه {1} عمليات مستنية', [suggestion.sender, left]) : context.t('لقيناه في رسالة من {0}', [suggestion.sender]),
            style: TextStyle(fontSize: 12.5, color: p.textMuted),
          ),
          const SizedBox(height: 12),
          SmsSuggestionCard(
            suggestion: suggestion,
            instrument: instrument,
            transfer: transfer,
            onRecord: () => Navigator.of(context).pop('record'),
            onDismiss: () => Navigator.of(context).pop('dismiss'),
            dismissLabel: 'مش عملية',
          ),
          const SizedBox(height: 4),
          TextButton(onPressed: () => Navigator.of(context).pop('later'), child: Text(context.t('بعدين'))),
        ]),
      ),
    );
  }
}

/// While the reading is off: every few days, whether to turn it on. «فعّلها» asks the phone's permission.
Future<void> askToTurnOnBankSms(BuildContext context) async {
  final sms = BankSms.instance;
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheet) {
      final p = sheet.palette;
      final text = TextStyle(fontSize: 13, height: 1.6, color: p.textMuted);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(LucideIcons.messageSquareText, size: 22, color: p.brandText),
              const SizedBox(width: 10),
              Expanded(child: Text(sheet.t('تفعّل قراءة رسائل البنك؟'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong))),
            ]),
            const SizedBox(height: 10),
            Text(sheet.t('أول ما توصلك رسالة من بنك أو محفظة، مالي يبعتلك إشعار ويسألك تأكد العملية — من غير ما تكتبها بإيدك.'), style: text),
            const SizedBox(height: 6),
            Text(sheet.t('الرسائل بتتقري على موبايلك بس: نصها مش بيتبعت لمالي ولا بيتحفظ، وباقي رسائلك مش بتتقري خالص.'), style: text.copyWith(fontWeight: FontWeight.w700, color: p.text)),
            const SizedBox(height: 14),
            FilledButton.icon(onPressed: () => Navigator.of(sheet).pop('on'), icon: const Icon(LucideIcons.check, size: 18), label: Text(sheet.t('فعّلها'))),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: TextButton(onPressed: () => Navigator.of(sheet).pop('later'), child: Text(sheet.t('مش دلوقتي')))),
              Expanded(child: TextButton(onPressed: () => Navigator.of(sheet).pop('never'), child: Text(sheet.t('متسألنيش تاني')))),
            ]),
          ]),
        ),
      );
    },
  );
  await sms.asked(never: choice == 'never');
  if (choice != 'on' || !context.mounted) return;
  final ok = await sms.enable();
  if (!context.mounted) return;
  if (ok) {
    showDone(context, context.t('قراءة رسائل البنك اشتغلت'));
  } else {
    showProblem(context, context.t('الموبايل مانع قراءة الرسائل — اسمح بها لمالي من إعدادات الموبايل ← التطبيقات ← مالي ← الأذونات، ثم شغّلها هنا.'));
  }
}
