import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/server_repo.dart';
import '../../data/smart/smart_repositories.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/glass.dart';
import '../account/plan_screen.dart';
import '../parity/parity_kit.dart';
import '../planning/common.dart';
import '../wealth/kit.dart';

/// «المساعد الذكي» (web AiAssistantPage): questions about your money,
/// answered from a summary of your figures sent to the AI provider — only
/// after you agree (what is sent, and what never is). An operation it
/// prepares (an expense, a transfer…) is shown first and recorded only when
/// you confirm it (unless you turned on direct execution for low-risk ones).
class AiScreen extends StatefulWidget {
  const AiScreen({super.key, this.conversationId});

  final int? conversationId;

  @override
  State<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends State<AiScreen> {
  AiStatus? _status;
  WriteFailure? _error;
  late int? _conversation = widget.conversationId;
  final _messages = <AiMessage>[];
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;
  String? _pendingQuestion;

  /// Questions answered since the status was read.
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  AiRepository get _repo => Repos.of(context).parity.ai;

  Future<void> _load() async {
    try {
      final s = await _repo.status();
      final msgs = _conversation == null || !s.consented ? const <AiMessage>[] : await _repo.conversation(_conversation!);
      if (!mounted) return;
      setState(() {
        _status = s;
        _error = null;
        _messages
          ..clear()
          ..addAll(msgs);
      });
      _toEnd();
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  Future<void> _send([String? text]) async {
    final q = (text ?? _input.text).trim();
    if (q.length < 2 || _sending) return;
    setState(() => (_sending = true, _pendingQuestion = q));
    _input.clear();
    _toEnd();
    try {
      final r = await _repo.ask(q, conversationId: _conversation, requestId: ApiClient.requestId());
      if (!mounted) return;
      setState(() {
        _conversation = r.conversationId;
        _messages.addAll([r.question, r.answer]);
        _pendingQuestion = null;
        _sending = false;
        _asked++;
      });
      _toEnd();
    } on WriteFailure catch (e) {
      if (!mounted) return;
      setState(() => (_sending = false, _pendingQuestion = null));
      _input.text = q;
      showProblem(context, context.t(e.message));
    }
  }

  Future<void> _actionDecision(Json action, bool confirm) async {
    final id = action.intOr('id');
    final repos = Repos.of(context);
    try {
      final updated = confirm ? await _repo.confirmAction(id) : await _repo.cancelAction(id);
      repos.changed();
      if (!mounted) return;
      setState(() {
        for (var i = 0; i < _messages.length; i++) {
          final m = _messages[i];
          final a = m.meta?['action'] as Json?;
          if (a != null && a.intOr('id') == id) _messages[i] = AiMessage(id: m.id, role: m.role, content: m.content, at: m.at, meta: {'type': 'action', 'action': updated});
        }
      });
      showDone(context, context.t(confirm ? (updated.objOr('result').text('message', 'تم التنفيذ')) : 'تم إلغاء العملية'));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = _status;
    return PlanningScaffold(
      title: context.t('المساعد الذكي'),
      actions: [
        if (s?.consented ?? false) ...[
          IconButton(tooltip: context.t('المحادثات'), icon: const Icon(LucideIcons.history), onPressed: () => pushPage(context, const AiConversationsScreen())),
          if (!s!.requiresPro)
            IconButton(
              tooltip: context.t('محادثة جديدة'),
              icon: const Icon(LucideIcons.squarePen),
              onPressed: () => setState(() {
                _conversation = null;
                _messages.clear();
              }),
            ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'numbers') return pushPage(context, const AiSnapshotScreen());
              if (v == 'settings') {
                await pushPage(context, AiSettingsScreen(status: s));
                _load();
              }
            },
            itemBuilder: (_) => [PopupMenuItem(value: 'numbers', child: Text(context.t('الأرقام التي يعتمد عليها المساعد'))), PopupMenuItem(value: 'settings', child: Text(context.t('إعدادات المساعد')))],
          ),
        ],
      ],
      body: _error != null
          ? ListView(padding: const EdgeInsets.all(16), children: [EmptyCard(icon: LucideIcons.cloudOff, title: context.t('تعذر تحميل البيانات'), text: context.t(_error!.message), action: PrimaryButton(label: context.t('إعادة المحاولة'), onPressed: _load))])
          : s == null
              ? const Center(child: CircularProgressIndicator())
              : !s.available
                  ? ListView(padding: const EdgeInsets.all(16), children: [EmptyCard(icon: LucideIcons.botOff, title: context.t('المساعد غير متاح حالياً'), text: context.t('لم يُفعَّل مزود الذكاء الاصطناعي على الخادم.'))])
                  : s.requiresPro
                  ? ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                      _ProOnly(hasHistory: s.consented),
                      // An earlier conversation, opened from the list: read only.
                      for (final m in _messages) _Bubble(m: m),
                    ])
                  : !s.consented
                      ? _Consent(status: s, onAccepted: _load)
                      : Column(children: [
                          Expanded(
                            child: ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
                              if (_messages.isEmpty && _pendingQuestion == null) ...[
                                InfoCard(text: context.t('اسأل عن فلوسك: المصروفات والميزانية والديون والمواعيد القادمة. يمكنك أيضاً أن تطلب تسجيل مصروف أو تحويل، ويُعرض عليك قبل التنفيذ.'), icon: LucideIcons.sparkles, tone: p.brandText),
                                const SizedBox(height: 12),
                                Wrap(spacing: 8, runSpacing: 8, children: [for (final q in aiSuggestedPrompts) ActionChip(label: Text(context.t(q)), onPressed: () => _send(context.t(q)))]),
                              ],
                              for (final m in _messages) _Bubble(m: m, onAction: _actionDecision, onOption: (o) => _send(o)),
                              if (_pendingQuestion != null) ...[
                                _Bubble(m: AiMessage(id: 0, role: 'user', content: _pendingQuestion!, at: DateTime.now(), meta: null)),
                                Padding(padding: const EdgeInsets.all(8), child: Row(children: [const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)), const SizedBox(width: 8), Text(context.t('جارٍ التفكير…'), style: TextStyle(color: p.textMuted))])),
                              ],
                            ]),
                          ),
                          SafeArea(
                            top: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                Text(context.t('أسئلة اليوم: {0} من {1}', [s.questionsToday + _asked, s.perDay]), style: TextStyle(fontSize: 11, color: p.textFaint)),
                                Row(children: [
                                  Expanded(child: MallyTextField(label: context.t('اكتب سؤالك'), controller: _input, maxLines: 3, maxLength: s.maxChars, textInputAction: TextInputAction.send, onSubmitted: (_) => _send())),
                                  const SizedBox(width: 8),
                                  IconButton.filled(tooltip: context.t('إرسال'), onPressed: _sending ? null : () => _send(), icon: const Icon(LucideIcons.sendHorizontal)),
                                ]),
                                Text(context.t('الإجابات للمساعدة والتوعية فقط وليست استشارة مالية مرخّصة.'), style: TextStyle(fontSize: 10.5, color: p.textFaint)),
                              ]),
                            ),
                          ),
                        ]),
    );
  }
}

/// The assistant is for Pro: what it does, and the way to the plan.
class _ProOnly extends StatelessWidget {
  const _ProOnly({required this.hasHistory});

  final bool hasHistory;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      key: const ValueKey('ai-pro-only'),
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassSurface(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(LucideIcons.crown, size: 20, color: p.warning),
            const SizedBox(width: 8),
            Expanded(child: Text(context.t('المساعد الذكي — لمشتركي Pro'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong))),
          ]),
          const SizedBox(height: 8),
          Text(
            context.t(hasHistory
                ? 'محادثاتك السابقة محفوظة: يمكنك قراءتها أو حذفها. اشترك في Pro لتسأل من جديد.'
                : 'اسأل عن أموالك بكلماتك واحصل على إجابة من أرقامك، أو اطلب منه تجهيز عملية لتراجعها وتؤكدها. متاح لمشتركي Pro وفي التجربة المجانية.'),
            style: TextStyle(fontSize: 13.5, height: 1.7, color: p.textMuted),
          ),
          const SizedBox(height: 14),
          PrimaryButton(label: context.t('الترقية إلى Pro'), icon: LucideIcons.crown, height: 46, onPressed: () => pushPage(context, const PlanScreen())),
        ]),
      ),
    );
  }
}

class _Consent extends StatefulWidget {
  const _Consent({required this.status, required this.onAccepted});

  final AiStatus status;
  final VoidCallback onAccepted;

  @override
  State<_Consent> createState() => _ConsentState();
}

class _ConsentState extends State<_Consent> {
  ButtonPhase _phase = ButtonPhase.idle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget list(String title, List<String> items, IconData icon, Color color) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PageHeading(context.t(title)),
          GlassSurface(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final i in items) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, size: 16, color: color), const SizedBox(width: 8), Expanded(child: Text(context.t(i), style: TextStyle(fontSize: 13, height: 1.5, color: p.text)))])),
            ]),
          ),
        ]);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
      Text(context.t('المساعد يحتاج موافقتك لاستخدام أرقامك'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.textStrong)),
      const SizedBox(height: 6),
      Text(context.t('للإجابة على أسئلتك، يُرسَل ملخص لأرقامك إلى مزود الذكاء الاصطناعي ({0}) مع كل سؤال:', [widget.status.model ?? 'AI']), style: TextStyle(fontSize: 13, height: 1.6, color: p.textMuted)),
      list('ما يُرسَل', const ['إجماليات الدخل والمصروفات لآخر 12 شهراً', 'أسماء تصنيفاتك ومصادر دخلك ومحافظك وبطاقاتك وأرصدتها', 'الميزانية والمعاملات المتكررة، والمتبقي من كل دين وسلفة وموعده (بلا أسماء)', 'سؤالك وآخر رسائل المحادثة (ومنها أوامر العمليات التي تكتبها)'], LucideIcons.send, p.warning),
      list('ما لا يُرسَل أبداً', const ['بريدك الإلكتروني ورقم موبايلك وكلمة المرور', 'الملاحظات والأوصاف وتفاصيل معاملاتك الفردية', 'أسماء الأشخاص في ديونك وسلفك', 'أي بيانات لمستخدمين آخرين'], LucideIcons.shieldCheck, p.income),
      const SizedBox(height: 10),
      if (widget.status.freeTier) ...[
        Notice(key: const ValueKey('ai-free-tier'), text: context.t('يعمل المساعد حالياً على الباقة المجانية من المزود: قد يستخدم المزود سؤالك والإجابة وملخص أرقامك لتحسين منتجاته، وقد يقرؤها موظفون لديه. لا تكتب في أسئلتك ما لا تريد مشاركته.'), tone: Tone.warn, icon: LucideIcons.triangleAlert),
        const SizedBox(height: 10),
      ],
      Text(context.t('الإجابات للمساعدة والتوعية فقط وليست استشارة مالية مرخّصة. يمكنك إيقاف المشاركة في أي وقت.'), style: TextStyle(fontSize: 12, height: 1.5, color: p.textFaint)),
      const SizedBox(height: 16),
      PrimaryButton(
        label: context.t('أوافق وأبدأ'),
        phase: _phase,
        onPressed: () async {
          setState(() => _phase = ButtonPhase.loading);
          final repo = Repos.of(context).parity.ai;
          try {
            await repo.consent();
            widget.onAccepted();
          } on WriteFailure catch (e) {
            if (!mounted) return;
            setState(() => _phase = ButtonPhase.idle);
            showProblem(this.context, this.context.t(e.message));
          }
        },
      ),
    ]);
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.m, this.onAction, this.onOption});

  final AiMessage m;
  final Future<void> Function(Json action, bool confirm)? onAction;
  final ValueChanged<String>? onOption;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final meta = m.meta;
    final action = meta?['type'] == 'action' ? meta!['action'] as Json? : null;
    final options = meta?['type'] == 'clarify' ? (meta!['options'] as List? ?? const []).map((e) => '$e').toList() : const <String>[];
    return Align(
      alignment: m.mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.85),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: m.mine ? p.brandSoft : (p.isDark ? const Color(0x14FFFFFF) : Colors.white), borderRadius: BorderRadius.circular(16), border: m.mine ? null : Border.all(color: p.divider)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SelectableText(m.content, style: TextStyle(fontSize: 13.5, height: 1.6, color: p.text)),
          if (options.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final o in options) ActionChip(label: Text(o), onPressed: onOption == null ? null : () => onOption!(o))]),
          ],
          if (action != null) ...[const SizedBox(height: 8), _ActionCard(action: action, onDecision: onAction)],
        ]),
      ),
    );
  }
}

/// A prepared operation: what it records and what changes (before → after); confirm or cancel.
class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.action, this.onDecision});

  final Json action;
  final Future<void> Function(Json action, bool confirm)? onDecision;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final preview = action.objOr('preview');
    final status = action.text('status');
    return GlassSurface(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(LucideIcons.clipboardCheck, size: 17, color: p.brandText),
          const SizedBox(width: 6),
          Expanded(child: Text(context.t(preview.text('title', aiActionLabels[action.text('tool')] ?? '')), style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong))),
          ToneBadge(
            label: context.t(switch (status) { 'executed' => 'تم التنفيذ', 'cancelled' => 'ملغاة', 'failed' => 'فشلت', 'expired' => 'انتهت صلاحيتها', _ => 'بانتظار تأكيدك' }),
            tone: switch (status) { 'executed' => Tone.good, 'failed' => Tone.bad, 'pending' => Tone.warn, _ => Tone.neutral },
          ),
        ]),
        const SizedBox(height: 6),
        for (final r in preview.list('rows')) KeyValue(context.t(r.text('label')), Text(r.text('value'))),
        if (preview['fee'] != null) KeyValue(context.t('الرسوم'), Text(preview.text('fee'))),
        if (preview['total'] != null) KeyValue(context.t('الإجمالي'), Text(preview.text('total'))),
        for (final i in preview.list('impacts')) KeyValue(context.t(i.text('label')), Text('${i.text('before')} ← ${i.text('after')}', textDirection: TextDirection.ltr)),
        for (final w in preview.strings('warnings')) Text('• ${context.t(w)}', style: TextStyle(fontSize: 12, color: p.warning)),
        if (action['error'] != null) Text(context.t(action.text('error')), style: TextStyle(fontSize: 12, color: p.expense)),
        if (status == 'pending' && onDecision != null) ...[
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => onDecision!(action, false), child: Text(context.t('إلغاء')))),
            const SizedBox(width: 8),
            Expanded(child: FilledButton(onPressed: () => onDecision!(action, true), child: Text(context.t('تأكيد وتسجيل')))),
          ]),
        ],
      ]),
    );
  }
}

class AiConversationsScreen extends StatelessWidget {
  const AiConversationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.ai;
    return PlanningScaffold(
      title: context.t('المحادثات'),
      actions: [
        IconButton(
          tooltip: context.t('حذف كل المحادثات'),
          icon: const Icon(LucideIcons.trash2),
          onPressed: () async {
            if (!await confirmAction(context, title: context.t('حذف كل المحادثات'), message: context.t('تُحذف كل محادثاتك مع المساعد نهائياً.'), confirmLabel: context.t('حذف'))) return;
            if (context.mounted) await runAction(context, repo.deleteAll, 'تم الحذف');
          },
        ),
      ],
      body: ServerView<List<AiConversation>>(
        load: repo.conversations,
        builder: (context, list, _) {
          final p = context.palette;
          if (list.isEmpty) return ListView(padding: const EdgeInsets.all(16), children: [EmptyCard(icon: LucideIcons.messagesSquare, title: context.t('لا توجد محادثات بعد'))]);
          return ListView(padding: const EdgeInsets.all(16), children: [
            GlassSurface(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (final c in list)
                  NavRow(
                    icon: LucideIcons.messageSquare,
                    label: c.title,
                    hint: '${context.t('{0} رسالة', [c.messageCount])} · ${sinceLabel(context, c.updatedAt)}',
                    onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => AiScreen(conversationId: c.id))),
                    trailing: IconButton(
                      tooltip: context.t('حذف'),
                      icon: Icon(LucideIcons.trash2, size: 16, color: p.textMuted),
                      onPressed: () => runAction(context, () => repo.deleteConversation(c.id), 'تم الحذف'),
                    ),
                  ),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

/// «الأرقام التي يعتمد عليها المساعد»: the summary computed by the server (no AI).
class AiSnapshotScreen extends StatelessWidget {
  const AiSnapshotScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.ai;
    return PlanningScaffold(
      title: context.t('الأرقام التي يعتمد عليها المساعد'),
      body: ServerView<Json>(
        load: repo.snapshot,
        builder: (context, j, _) {
          final p = context.palette;
          Widget value(Object? v) {
            if (v is Map) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final e in v.entries) if (e.value is! List && e.value is! Map) KeyValue(e.key.toString(), Text('${e.value}'))]);
            if (v is List) return Text(context.t('{0} عنصر', [v.length]));
            return Text('$v');
          }

          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(context.t('محسوبة بدقة من بياناتك على الخادم — بدون ذكاء اصطناعي'), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
            for (final e in j.entries) ...[
              PageHeading(e.key),
              GlassSurface(padding: const EdgeInsets.all(12), child: value(e.value)),
            ],
          ]);
        },
      ),
    );
  }
}

class AiSettingsScreen extends StatefulWidget {
  const AiSettingsScreen({super.key, required this.status});

  final AiStatus status;

  @override
  State<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends State<AiSettingsScreen> {
  late bool _direct = widget.status.directExecution;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.ai;
    final p = context.palette;
    return PlanningScaffold(
      title: context.t('إعدادات المساعد'),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (widget.status.actionsAvailable)
          GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: ToggleRow(
              icon: LucideIcons.zap,
              title: context.t('التنفيذ المباشر للعمليات البسيطة'),
              subtitle: context.t('مصروف أو دخل أو شراء ببطاقة مكتمل البيانات يُسجَّل بدون تأكيد. التحويلات والديون تحتاج تأكيدك دائماً.'),
              value: _direct,
              onChanged: (v) async {
                if (await runAction(context, () => repo.setDirectExecution(v), 'تم الحفظ') && mounted) setState(() => _direct = v);
              },
            ),
          ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          icon: Icon(LucideIcons.shieldOff, size: 17, color: p.expense),
          label: Text(context.t('إيقاف مشاركة بياناتك مع المساعد'), style: TextStyle(color: p.expense)),
          onPressed: () async {
            if (!await confirmAction(context, title: context.t('إيقاف المشاركة'), message: context.t('لن يُرسل أي شيء للمساعد حتى توافق مرة أخرى.'), confirmLabel: context.t('إيقاف'))) return;
            if (context.mounted && await runAction(context, repo.withdrawConsent, 'تم إيقاف مشاركة بياناتك مع المساعد') && context.mounted) Navigator.of(context).pop();
          },
        ),
      ]),
    );
  }
}
