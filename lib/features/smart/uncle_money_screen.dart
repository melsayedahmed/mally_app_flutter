import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/api_client.dart' show ApiException;
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/smart/smart_repositories.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/states.dart';
import '../planning/common.dart' show PlanningScaffold, FootNote;

const uncleMoneyTones = ['gentle', 'honest', 'ruthless'];
const uncleMoneyToneLabels = {'gentle': 'بلطف', 'honest': 'بصراحة', 'ruthless': 'من غير رحمة'};

/// What a comment can look like (the same fixed examples as the web; the real ones are written from your figures).
const uncleMoneyExamples = {
  'gentle': 'دفعت 350 ج.م الساعة 2 بالليل. مش مشكلة مرة، بس خلّي بالك إن السهر بيغلّي الحاجات. بكرة يوم جديد.',
  'honest': '350 ج.م الساعة 2 بالليل؟ ده مش احتياج، ده سهر. لو كنت استنيت للصبح كنت هتدفعهم؟',
  'ruthless': 'الساعة 2 بالليل والناس نايمة إلا محفظتك. 350 ج.م على حاجة مش لازمة، وآخر الشهر هتشتكي إن المرتب مش مكفّي. اقفل الموبايل ونام.',
};

/// «تعليقات عم فلوس» (web: Settings → الإشعارات → «عم فلوس»): a few minutes after each expense, a short comment on it arrives as a
/// notification, written from that expense and your month by the app's own rules (no AI), in the tone you choose.
class UncleMoneyScreen extends StatefulWidget {
  const UncleMoneyScreen({super.key});

  @override
  State<UncleMoneyScreen> createState() => _UncleMoneyScreenState();
}

class _UncleMoneyScreenState extends State<UncleMoneyScreen> {
  UncleMoney? _s;
  String? _error;
  bool _busy = false;
  String? _preview;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  AiRepository get _repo => Repos.of(context).parity.ai;

  Future<void> _load() async {
    try {
      final s = await _repo.uncleMoney();
      if (mounted) setState(() => (_s = s, _error = null));
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذر تحميل البيانات');
    }
  }

  Future<void> _save({bool? enabled, String? tone}) async {
    setState(() => _busy = true);
    try {
      final s = await _repo.setUncleMoney(enabled: enabled, tone: tone);
      if (mounted) setState(() => _s = s);
    } on ApiException catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    } catch (_) {
      if (mounted) showProblem(context, context.t('تعذر حفظ الإعدادات'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = _s;
    return PlanningScaffold(
      title: context.t('تعليقات عم فلوس'),
      body: s == null
          ? (_error != null ? Padding(padding: const EdgeInsets.all(16), child: GlassSurface(child: StateMessage(icon: LucideIcons.cloudOff, tone: StateTone.error, title: context.t(_error!), actionLabel: context.t('إعادة المحاولة'), onAction: _load))) : const Center(child: CircularProgressIndicator()))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
              Text(context.t('بعد كل مصروف بـ {0} دقايق، عم فلوس بيبص عليه ويبعتلك تعليق صريح.', [s.delayMinutes]), style: TextStyle(fontSize: 14, color: p.textMuted, height: 1.5)),
              const SizedBox(height: 12),
              GlassSurface(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: ToggleRow(
                    title: context.t('تعليقات عم فلوس'),
                    subtitle: s.enabled ? context.t('اتبعت النهارده: {0}', [s.sentToday]) : null,
                    icon: LucideIcons.coins,
                    value: s.enabled,
                    onChanged: _busy ? null : (v) => _save(enabled: v),
                  ),
                ),
              const SizedBox(height: 16),
              Text(context.t('اختار أسلوب الرد'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textMuted)),
              const SizedBox(height: 8),
              Segmented<String>(
                options: [for (final k in uncleMoneyTones) (k, context.t(uncleMoneyToneLabels[k]!))],
                value: _preview ?? s.tone,
                onChanged: (k) {
                  setState(() => _preview = k);
                  if (!_busy) _save(tone: k).then((_) => mounted ? setState(() => _preview = null) : null);
                },
              ),
              const SizedBox(height: 16),
              Text(context.t('مثال'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textMuted)),
              const SizedBox(height: 8),
              _Example(tone: _preview ?? s.tone),
              const SizedBox(height: 12),
              FootNote(context.t('بيتكتب من أرقامك: المبلغ، الوقت، الفئة، اللي اتصرف في الشهر، والميزانية. من غير ذكاء اصطناعي، ومفيش حاجة بتخرج برة السيرفر.')),
              FootNote(context.t('بيوصلك كإشعار على الموبايل والمتصفح لو الإشعارات شغالة، بحد أقصى {0} تعليق في اليوم.', [s.dailyCap])),
              FootNote(context.t('مش بيعلّق على المصروفات القديمة، ولا الاستيراد، ولا رسوم التحويل، ولا لو مسحت المصروف قبل ما يوصل.')),
            ]),
    );
  }
}

/// A comment as it arrives: the app's own look (green to gold), with the tone's example.
class _Example extends StatelessWidget {
  const _Example({required this.tone});

  final String tone;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: Container(
        key: ValueKey(tone),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF064E3B), Color(0xFF065F46), Color(0xFF92400E)]),
        ),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(color: Color(0xFFFBBF24), shape: BoxShape.circle),
              child: const Icon(LucideIcons.coins, color: Color(0xFF78350F), size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(context.t('عم فلوس'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                  const SizedBox(width: 6),
                  Text('· ${context.t(uncleMoneyToneLabels[tone]!)}', style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12)),
                ]),
                const SizedBox(height: 4),
                Text(context.t(uncleMoneyExamples[tone]!), style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.5)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
