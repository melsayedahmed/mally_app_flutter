import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/files/file_actions.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/server_repo.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../parity/parity_kit.dart';
import '../planning/budget_screen.dart' show plainAmount;
import '../planning/common.dart';
import '../wealth/kit.dart';

export 'journey_screen.dart' show ProgressScreen, ChallengeCard, AchievementCard;

const _referralStatusLabels = {'awaiting_email': 'بانتظار تأكيد البريد', 'registered': 'تسجيل ناجح', 'paid': 'اشترك في Pro'};

class SavingsGoalsFormScreen extends StatefulWidget {
  const SavingsGoalsFormScreen({super.key, required this.goals});

  final Json goals;

  @override
  State<SavingsGoalsFormScreen> createState() => _SavingsGoalsFormScreenState();
}

class _SavingsGoalsFormScreenState extends State<SavingsGoalsFormScreen> with FormStateKit {
  late final _monthly = TextEditingController(text: widget.goals['monthlySavingsTarget'] == null ? '' : plainAmount(Money.parse('${widget.goals['monthlySavingsTarget']}')));
  late final _emergency = TextEditingController(text: widget.goals['emergencyFundTarget'] == null ? '' : plainAmount(Money.parse('${widget.goals['emergencyFundTarget']}')));

  @override
  void dispose() {
    _monthly.dispose();
    _emergency.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('أهداف الادخار'),
        saveLabel: context.t('حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({
            if (_monthly.text.trim().isNotEmpty && !amountOk(_monthly.text)) 'monthlySavingsTarget': 'أدخل مبلغاً صحيحاً',
            if (_emergency.text.trim().isNotEmpty && !amountOk(_emergency.text)) 'emergencyFundTarget': 'أدخل مبلغاً صحيحاً',
          })) {
            return;
          }
          submit(() => Repos.of(context).parity.progress.setGoals(monthly: _monthly.text.trim().isEmpty ? null : _monthly.text.trim(), emergency: _emergency.text.trim().isEmpty ? null : _emergency.text.trim()), 'تم الحفظ');
        },
        children: [
          MoneyField(label: context.t('الهدف الشهري للادخار (اختياري)'), controller: _monthly, error: err('monthlySavingsTarget'), onChanged: (_) => touch()),
          FormSection(child: MoneyField(label: context.t('صندوق الطوارئ (اختياري)'), controller: _emergency, error: err('emergencyFundTarget'), onChanged: (_) => touch())),
          FormSection(child: Notice(text: context.t('يُقاس الادخار من محافظ الادخار التي تحددها في إعدادات المحفظة.'))),
        ],
      );
}

// ---------------------------------------------------------------- referrals

/// «ادعُ أصدقاءك» (web ReferralsPage): your invite code and link, how many
/// registered and subscribed, the rewards (Pro months) and the ranking.
class ReferralsScreen extends StatelessWidget {
  const ReferralsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.referrals;
    return PlanningScaffold(
      title: context.t('دعوة الأصدقاء'),
      body: ServerView<Json>(
        load: repo.overview,
        builder: (context, r, _) {
          final p = context.palette;
          final link = r.text('link');
          final reg = r.objOr('registrationProgress');
          final ladder = r.objOr('paidLadder');
          final next = ladder['next'] as Json?;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            HeroSurface(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(context.t('كود الدعوة'), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
                SelectableText(r.text('code'), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 2, color: p.textStrong)),
                const SizedBox(height: 6),
                Text(link, textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.textFaint)),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(onPressed: () => copyText(context, link), icon: const Icon(LucideIcons.copy, size: 16), label: Text(context.t('نسخ الرابط')))),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PrimaryButton(
                      label: context.t('مشاركة'),
                      icon: LucideIcons.share2,
                      height: 44,
                      onPressed: () async {
                        try {
                          await FileActions.instance.shareText(context.t('جرّب «مالي» لتنظيم فلوسك: {0}', [link]), title: context.t('دعوة الأصدقاء'));
                        } on FileActionFailure catch (e) {
                          if (context.mounted) showProblem(context, context.t(e.message));
                        }
                      },
                    ),
                  ),
                ]),
              ]),
            ),
            const SizedBox(height: 10),
            StatGrid(children: [
              StatTile(label: context.t('سجّلوا'), child: Text(context.count(r.intOr('registrations')))),
              StatTile(label: context.t('اشتركوا'), child: Text(context.count(r.intOr('paid')))),
              StatTile(label: context.t('بانتظار تأكيد البريد'), child: Text(context.count(r.intOr('awaitingEmail')))),
              StatTile(label: context.t('شهور مكافأة'), child: Text(context.count(r.intOr('rewardMonths')))),
            ]),
            PageHeading(context.t('المكافآت')),
            FigureCard(children: [
              FigureRow(label: context.t('كل {0} تسجيلات مؤكدة = شهر Pro', [reg.intOr('per', 5)]), hint: context.t('التقدم الحالي {0} من {1}', [reg.intOr('current'), reg.intOr('per', 5)]), value: Text(context.t('{0} شهر', [reg.intOr('earned')]))),
              if (next != null) FigureRow(label: context.t('عند {0} مشتركين: {1} شهر', [next.intOr('threshold'), next.intOr('months')]), hint: context.t('باقي {0}', [next.intOr('remaining')]), value: const SizedBox()),
              if (r['proUntil'] != null) FigureRow(label: context.t('Pro حتى'), value: Text(context.longDate(parseDay(r.text('proUntil'))))),
            ]),
            if (r.list('referrals').isNotEmpty) ...[
              PageHeading(context.t('من دعوتهم')),
              FigureCard(children: [for (final x in r.list('referrals')) FigureRow(label: context.t('صديق #{0}', [x.intOr('n')]), hint: context.t(_referralStatusLabels[x.text('status')] ?? x.text('status')), value: Text(context.longDate(x.time('joinedAt'))))]),
            ],
            const SizedBox(height: 14),
            GlassSurface(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: ToggleRow(icon: LucideIcons.eyeOff, title: context.t('إخفائي من ترتيب الداعين'), value: r.flag('leaderboardHidden'), onChanged: (v) => runAction(context, () => repo.setHidden(v), 'تم الحفظ')),
            ),
            FootNote(context.t('تُحتسب الدعوة بعد أن يؤكد صديقك بريده الإلكتروني.')),
          ]);
        },
      ),
    );
  }
}
