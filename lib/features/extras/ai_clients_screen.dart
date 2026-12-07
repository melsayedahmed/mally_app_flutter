import 'dart:convert';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/server_repo.dart';
import '../../data/wallets/wallets_repository.dart' show WriteFailure;
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/surfaces.dart';
import '../account/plan_screen.dart';
import '../parity/parity_kit.dart' show copyText, sinceLabel;
import '../planning/common.dart';
import '../wealth/kit.dart' show runAction;
import 'extras_kit.dart';

// «عملاء الذكاء الاصطناعي (MCP)» (web Settings → عملاء الذكاء الاصطناعي): the MCP server's
// address, how to connect each client, personal access tokens, and every connected client —
// read only or allowed to prepare entries the user confirms. Pro only.

const _clients = [('claude', 'Claude'), ('chatgpt', 'ChatGPT'), ('claude-code', 'Claude Code'), ('cursor', 'Cursor'), ('vscode', 'VS Code'), ('other', 'عميل آخر')];

const _steps = {
  'claude': [
    'في Claude (الويب أو تطبيق سطح المكتب): الإعدادات ← الموصلات (Connectors) ← «إضافة موصل مخصص».',
    'الصق عنوان الخادم أعلاه، ثم «اتصال».',
    'تُفتح صفحة الموافقة في «مالي»: راجع ما يطلبه Claude، واختر السماح بتجهيز العمليات أو لا، ثم «السماح».',
  ],
  'chatgpt': [
    'في ChatGPT (الويب أو تطبيق سطح المكتب): الإعدادات ← التطبيقات والموصلات (Apps & Connectors) ← الإعدادات المتقدمة، وفعّل «وضع المطوّر» (Developer mode).',
    'ارجع إلى التطبيقات والموصلات واختر «إنشاء» (Create): اكتب الاسم «مالي»، والصق عنوان الخادم أعلاه، واختر المصادقة OAuth، ثم «إنشاء».',
    'تُفتح صفحة الموافقة في «مالي»: راجع ما يطلبه ChatGPT، واختر السماح بتجهيز العمليات أو لا، ثم «السماح».',
    'في المحادثة: من زر «+» اختر «مالي» لتفعيله. يتطلب وضع المطوّر اشتراكاً مدفوعاً في ChatGPT.',
  ],
  'claude-code': [
    'في الطرفية: claude mcp add --transport http mally ثم عنوان الخادم.',
    'اكتب /mcp داخل Claude Code واختر «مالي» لتسجيل الدخول والموافقة — أو أنشئ رمز وصول بالأسفل واستخدم الأمر الجاهز معه.',
  ],
  'cursor': ['أنشئ رمز وصول بالأسفل.', 'في Cursor: Settings ← MCP ← Add new MCP server، والصق الإعداد الجاهز الذي يظهر مع الرمز في ملف mcp.json.'],
  'vscode': ['أنشئ رمز وصول بالأسفل.', 'في VS Code: الأمر «MCP: Add Server» ← HTTP، أو الصق الإعداد الجاهز في .vscode/mcp.json.'],
  'other': ['أي عميل يدعم MCP عبر Streamable HTTP: أضف عنوان الخادم.', 'إن دعم OAuth فسيفتح صفحة الموافقة بنفسه؛ وإلا أرسل رمز وصول في الترويسة Authorization: Bearer.'],
};

/// The configuration a client needs with a token (web configFor).
String _configFor(String client, String endpoint, String token) {
  final header = 'Bearer $token';
  const pretty = JsonEncoder.withIndent('  ');
  if (client == 'claude-code') return 'claude mcp add --transport http mally $endpoint --header "Authorization: $header"';
  if (client == 'cursor') {
    return pretty.convert({
      'mcpServers': {
        'mally': {'url': endpoint, 'headers': {'Authorization': header}},
      },
    });
  }
  if (client == 'vscode') {
    return pretty.convert({
      'servers': {
        'mally': {'type': 'http', 'url': endpoint, 'headers': {'Authorization': header}},
      },
    });
  }
  return pretty.convert({'url': endpoint, 'headers': {'Authorization': header}});
}

class AiClientsScreen extends StatelessWidget {
  const AiClientsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    return PlanningScaffold(
      title: context.t('عملاء الذكاء الاصطناعي (MCP)'),
      body: ServerView<Json>(
        load: repo.mcp,
        builder: (context, status, _) {
          final p = context.palette;
          final pro = status.flag('pro');
          final endpoint = status.text('endpoint');
          final connections = [for (final c in (status['connections'] as List? ?? const [])) c as Json];
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(context.t('اربط حسابك بـ Claude وغيره من عملاء MCP ليقرأ أرقامك ويساعدك في تسجيل عملياتك — بأمان وبموافقتك.'), style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted)),
            const SizedBox(height: 12),
            if (!pro)
              GlassSurface(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Icon(LucideIcons.crown, size: 18, color: p.warning),
                    const SizedBox(width: 8),
                    Expanded(child: Text(context.t('خادم MCP ميزة لمشتركي Pro.'), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong))),
                  ]),
                  const SizedBox(height: 8),
                  Text(context.t('مجاني: المساعد الذكي داخل التطبيق.'), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
                  Text(context.t('Pro: ربط حسابك بـ Claude و ChatGPT و Cursor و VS Code وغيرها — قراءة محافظك وعملياتك وتقاريرك وميزانياتك واستثماراتك، وتجهيز عمليات تؤكدها أنت.'), style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted)),
                  const SizedBox(height: 10),
                  PrimaryButton(
                    label: context.t('الترقية إلى Pro'),
                    icon: LucideIcons.crown,
                    height: 46,
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PlanScreen())),
                  ),
                  if (connections.isNotEmpty) ...[const SizedBox(height: 8), Text(context.t('اتصالاتك السابقة متوقفة حتى تجدد اشتراك Pro.'), style: TextStyle(fontSize: 12, color: p.warning))],
                ]),
              )
            else ...[
              GlassSurface(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(context.t('عنوان خادم MCP'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textStrong)),
                  const SizedBox(height: 8),
                  _CopyField(value: endpoint),
                  const SizedBox(height: 10),
                  Text(
                    context.t('كل اتصال يصل إلى حسابك أنت فقط. القراءة متاحة دائماً؛ وتجهيز العمليات اختياري لكل اتصال، ولا يُحفظ شيء قبل تأكيدك. يمكنك قطع أي اتصال في أي وقت، وتغيير كلمة المرور يقطعها كلها.'),
                    style: TextStyle(fontSize: 12, height: 1.6, color: p.textMuted),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              _SetupSteps(endpoint: endpoint),
            ],
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.t('العملاء المتصلون'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
                  Text(context.t('الاتصالات بتسجيل الدخول ورموز الوصول. لا تُعرض الرموز بعد إنشائها.'), style: TextStyle(fontSize: 12, color: p.textMuted)),
                ]),
              ),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (pro)
                OutlinedButton.icon(
                  icon: const Icon(LucideIcons.keyRound, size: 16),
                  label: Text(context.t('رمز وصول جديد')),
                  onPressed: () => showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => _CreateToken(endpoint: endpoint)),
                ),
              if (connections.isNotEmpty)
                OutlinedButton.icon(
                  icon: Icon(LucideIcons.unplug, size: 16, color: p.expense),
                  label: Text(context.t('قطع الكل'), style: TextStyle(color: p.expense)),
                  onPressed: () async {
                    if (!await confirmAction(context, title: context.t('قطع اتصال كل العملاء؟'), message: context.t('يتوقف كل عميل ذكاء اصطناعي متصل بحسابك عن الوصول فوراً.'), confirmLabel: context.t('قطع الكل'))) return;
                    if (context.mounted) await runAction(context, repo.revokeAllMcp, 'تم قطع كل الاتصالات');
                  },
                ),
            ]),
            const SizedBox(height: 10),
            if (connections.isEmpty)
              GlassSurface(padding: const EdgeInsets.all(16), child: Text(context.t('لا يوجد عميل متصل بحسابك.'), textAlign: TextAlign.center, style: TextStyle(color: p.textMuted)))
            else
              for (final c in connections) Padding(padding: const EdgeInsets.only(bottom: 10), child: _Connection(connection: c, pro: pro)),
          ]);
        },
      ),
    );
  }
}

class _CopyField extends StatelessWidget {
  const _CopyField({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 4),
      decoration: BoxDecoration(color: p.neutralSoft, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Expanded(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SelectableText(value, style: TextStyle(fontFamily: 'monospace', fontSize: 12.5, height: 1.5, color: p.textStrong)),
          ),
        ),
        IconButton(tooltip: context.t('نسخ'), icon: Icon(LucideIcons.copy, size: 17, color: p.brandText), onPressed: () => copyText(context, value)),
      ]),
    );
  }
}

class _SetupSteps extends StatefulWidget {
  const _SetupSteps({required this.endpoint});

  final String endpoint;

  @override
  State<_SetupSteps> createState() => _SetupStepsState();
}

class _SetupStepsState extends State<_SetupSteps> {
  String _client = 'claude';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final steps = _steps[_client]!;
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(context.t('طريقة الربط'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textStrong)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (k, l) in _clients) ChoicePill(label: context.t(l), selected: _client == k, onTap: () => setState(() => _client = k)),
        ]),
        const SizedBox(height: 12),
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${i + 1}. ', style: TextStyle(fontWeight: FontWeight.w800, color: p.brandText)),
              Expanded(child: Text(context.t(steps[i]), style: TextStyle(fontSize: 13, height: 1.6, color: p.text))),
            ]),
          ),
        if (_client == 'claude-code') ...[const SizedBox(height: 6), _CopyField(value: 'claude mcp add --transport http mally ${widget.endpoint}')],
      ]),
    );
  }
}

class _Connection extends StatelessWidget {
  const _Connection({required this.connection, required this.pro});

  final Json connection;
  final bool pro;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = connection;
    final repo = Repos.of(context).parity.extras;
    final lastUsed = c['lastUsedAt'] == null ? null : DateTime.tryParse(c.text('lastUsedAt'))?.toLocal();
    final expires = dayOf(c['expiresAt']);
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconTile(icon: c.text('kind') == 'token' ? LucideIcons.keyRound : LucideIcons.bot, background: p.brandSoft, foreground: p.brandText, size: 36, iconSize: 17),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.text('name'), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong)),
              Text(
                [
                  context.t(c.text('kind') == 'token' ? 'رمز وصول' : 'تسجيل دخول (OAuth)'),
                  lastUsed == null ? context.t('لم يُستخدم بعد') : context.t('آخر استخدام {0}', [sinceLabel(context, lastUsed)]),
                  if (expires != null) context.t('ينتهي {0}', [context.longDate(expires)]),
                ].join(' · '),
                style: TextStyle(fontSize: 12, color: p.textMuted),
              ),
            ]),
          ),
          DotBadge(
            label: context.t(c.flag('canWrite') ? 'قراءة وتجهيز عمليات' : 'قراءة فقط'),
            background: c.flag('canWrite') ? p.brandSoft : p.neutralSoft,
            foreground: c.flag('canWrite') ? p.brandText : p.textMuted,
          ),
        ]),
        const SizedBox(height: 6),
        ToggleRow(
          title: context.t('السماح بتجهيز العمليات'),
          value: c.flag('canWrite'),
          onChanged: pro ? (v) => runAction(context, () => repo.setMcpWrite(c.intOr('id'), v), 'تم الحفظ') : (_) {},
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            icon: Icon(LucideIcons.unplug, size: 16, color: p.expense),
            label: Text(context.t('قطع الاتصال'), style: TextStyle(color: p.expense)),
            onPressed: () async {
              if (!await confirmAction(context, title: context.t('قطع اتصال «{0}»؟', [c.text('name')]), message: context.t('يتوقف هذا العميل عن الوصول إلى حسابك فوراً. يمكنك ربطه من جديد لاحقاً.'), confirmLabel: context.t('قطع الاتصال'))) return;
              if (context.mounted) await runAction(context, () => repo.revokeMcpConnection(c.intOr('id')), 'تم قطع الاتصال');
            },
          ),
        ),
      ]),
    );
  }
}

/// A personal access token: its name, validity and permission; shown once, with the client's ready configuration.
class _CreateToken extends StatefulWidget {
  const _CreateToken({required this.endpoint});

  final String endpoint;

  @override
  State<_CreateToken> createState() => _CreateTokenState();
}

class _CreateTokenState extends State<_CreateToken> {
  final _name = TextEditingController();
  int _days = 90;
  bool _canWrite = false;
  bool _busy = false;
  String? _error;
  String? _token;
  String _client = 'claude-code';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty) return setState(() => _error = context.t('اكتب اسماً للاتصال'));
    setState(() => _busy = true);
    final repos = Repos.of(context);
    try {
      final created = await repos.parity.extras.createMcpToken(name: name, canWrite: _canWrite, days: _days);
      repos.changed();
      if (mounted) setState(() => _token = created.text('token'));
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = context.t(e.fields['name'] ?? e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final token = _token;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(context.t(token == null ? 'رمز وصول جديد' : 'تم إنشاء رمز الوصول'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.textStrong)),
          const SizedBox(height: 4),
          if (token == null) ...[
            Text(context.t('للعملاء التي تقبل ترويسة Authorization (Claude Code و Cursor و VS Code…). Claude و ChatGPT يتصلان بتسجيل الدخول دون رمز.'), style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted)),
            const SizedBox(height: 12),
            MallyTextField(label: context.t('اسم الاتصال'), controller: _name, maxLength: 100, hint: context.t('مثال: Claude Code على اللابتوب'), error: _error, onChanged: (_) => setState(() => _error = null)),
            const SizedBox(height: 12),
            ChoiceGroup(label: context.t('الصلاحية'), children: [
              for (final d in const [30, 90, 180, 365]) ChoicePill(label: context.t('{0} يوماً', [d]), selected: _days == d, onTap: () => setState(() => _days = d)),
            ]),
            const SizedBox(height: 8),
            ToggleRow(
              title: context.t('السماح بتجهيز العمليات'),
              subtitle: context.t('يستطيع العميل تجهيز دخل ومصروف وتحويل وميزانية… لكن لا يُحفظ شيء إلا بعد أن تؤكده أنت في المحادثة، وبنفس قواعد التطبيق. بدونها: قراءة فقط.'),
              value: _canWrite,
              onChanged: (v) => setState(() => _canWrite = v),
            ),
            const SizedBox(height: 12),
            PrimaryButton(label: context.t('إنشاء الرمز'), icon: LucideIcons.keyRound, phase: _busy ? ButtonPhase.loading : ButtonPhase.idle, onPressed: _busy ? null : _create),
          ] else ...[
            Text(context.t('انسخ رمز الوصول الآن'), style: TextStyle(fontSize: 13, color: p.warning, fontWeight: FontWeight.w800)),
            Text(context.t('يظهر الرمز هذه المرة فقط ولا يُحفظ في التطبيق. عامله ككلمة مرور ولا تشاركه.'), style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textMuted)),
            const SizedBox(height: 10),
            Text(context.t('رمز الوصول'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text)),
            const SizedBox(height: 6),
            _CopyField(value: token),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (k, l) in _clients)
                if (k != 'claude' && k != 'chatgpt') ChoicePill(label: context.t(l), selected: _client == k, onTap: () => setState(() => _client = k)),
            ]),
            const SizedBox(height: 10),
            Text(context.t(_client == 'claude-code' ? 'الأمر' : 'الإعداد'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text)),
            const SizedBox(height: 6),
            _CopyField(value: _configFor(_client, widget.endpoint, token)),
            const SizedBox(height: 12),
            PrimaryButton(label: context.t('تم'), height: 46, onPressed: () => Navigator.pop(context)),
          ],
        ]),
      ),
    );
  }
}
