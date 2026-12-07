import 'dart:convert';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../ui/widgets/glass.dart';
import '../planning/common.dart' show PlanningScaffold;
import 'extras_kit.dart' show dayOf;

/// «سياسة الخصوصية»: the website's privacy policy, bundled in Arabic and English
/// (assets/privacy.json, generated from packages/shared/src/legal/privacy-policy.ts).
/// It is the general version: the providers the running service uses are named on
/// the website's own page.
class PrivacyPolicyScreen extends StatefulWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  State<PrivacyPolicyScreen> createState() => _PrivacyPolicyScreenState();
}

class _PrivacyPolicyScreenState extends State<PrivacyPolicyScreen> {
  Future<Map<String, dynamic>>? _policy;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _policy ??= DefaultAssetBundle.of(context).loadString('assets/privacy.json').then((s) => jsonDecode(s) as Map<String, dynamic>);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PlanningScaffold(
      title: context.t('سياسة الخصوصية'),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _policy,
        builder: (context, snap) {
          final policy = snap.data;
          if (policy == null) return const Center(child: CircularProgressIndicator());
          final sections = [for (final s in policy[context.isEnglish ? 'en' : 'ar'] as List) s as Map<String, dynamic>];
          final effective = dayOf(policy['effective']);
          final updated = dayOf(policy['updated']);
          return ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              Icon(LucideIcons.shieldCheck, size: 20, color: p.brandText),
              const SizedBox(width: 8),
              Expanded(child: Text(context.t('سياسة الخصوصية'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.textStrong))),
            ]),
            const SizedBox(height: 4),
            if (effective != null && updated != null)
              Text(
                '${context.t('تاريخ السريان: {0}', [context.longDate(effective)])} · ${context.t('آخر تحديث: {0}', [context.longDate(updated)])}',
                style: TextStyle(fontSize: 12, color: p.textMuted),
              ),
            const SizedBox(height: 14),
            for (final s in sections) ...[
              GlassSurface(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Semantics(header: true, child: Text(s['title'] as String, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.textStrong))),
                  for (final b in (s['blocks'] as List).cast<Map<String, dynamic>>()) ...[const SizedBox(height: 8), _Block(block: b)],
                ]),
              ),
              const SizedBox(height: 10),
            ],
          ]);
        },
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.block});

  final Map<String, dynamic> block;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final style = TextStyle(fontSize: 13, height: 1.7, color: p.text);
    switch (block['kind']) {
      case 'list':
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final item in (block['items'] as List).cast<String>())
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(top: 9), child: Container(width: 5, height: 5, decoration: BoxDecoration(color: p.brandText, shape: BoxShape.circle))),
                const SizedBox(width: 8),
                Expanded(child: Text(item, style: style)),
              ]),
            ),
        ]);
      case 'note':
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: p.brandSoft, borderRadius: BorderRadius.circular(12)),
          child: Text(block['text'] as String, style: style.copyWith(fontSize: 12.5)),
        );
      default:
        return Text(block['text'] as String, style: style);
    }
  }
}
