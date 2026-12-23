import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/modules.dart';
import 'package:mally/features/more/more_screen.dart';

/// «المزيد» rearranged: five sections of pages (about 25 rows instead of 54) and «الإعدادات» on a page of its own;
/// a page reached from another one (forecast and health in «التحليل», investment intelligence and corporate actions
/// in «الاستثمارات», net liquidity in «صافي الثروة», the transfers on the wallets tab, the guide in «المساعدة») has
/// no row of its own.
void main() {
  setUpAll(registerModules);
  List<String> labels(List<MoreEntry> entries) => [for (final e in entries) e.label];

  test('five sections, each in its order', () {
    expect(labels(obligationEntries), ['بطاقات الائتمان', 'خطط التقسيط', 'السلف والديون', 'الجمعيات', 'المعاملات المتكررة']);
    expect(labels(planningEntries), ['الميزانية الشهرية', 'يوم القبض', 'تخطيط الدخل', 'التقويم المالي', 'المناسبات الكبرى']);
    expect(labels(wealthEntries), ['صافي الثروة', 'الاستثمارات', 'الذهب والفضة', 'الشهادات والودائع', 'سحابات الادخار', 'الأصول والممتلكات', 'الأهداف الاستثمارية', 'الزكاة']);
    expect(labels(analysisEntries), ['التقارير', 'التحليل', 'المساعد الذكي']);
    expect(labels(otherEntries), ['العمل الحر', 'رحلتي المالية', 'دعوة الأصدقاء', 'المساعدة']);
  });

  test('«الإعدادات»: beside the notifications, your data, and the account', () {
    expect(labels(alertEntries), ['التنبيهات الذكية']);
    expect(labels(dataEntries), ['تصنيفاتك ومصادر دخلك', 'وسوم العمليات', 'العملات وأسعار الصرف', 'استيراد البيانات', 'تصدير البيانات', 'سجل النشاط']);
    expect(labels(accountEntries), ['الحساب والأمان', 'الاشتراك والخطة', 'عملاء الذكاء الاصطناعي (MCP)', 'سياسة الخصوصية', 'آخر التحديثات', 'عن المنصة']);
  });

  test('nothing is listed twice; a page reached from another one has no row', () {
    final all = labels([...obligationEntries, ...planningEntries, ...wealthEntries, ...analysisEntries, ...otherEntries, ...alertEntries, ...dataEntries, ...accountEntries]);
    expect(all.toSet().length, all.length);
    for (final inside in ['صافي السيولة', 'توقع التدفق النقدي', 'الصحة المالية', 'الذكاء المالي', 'ذكاء الاستثمار', 'الإجراءات المؤسسية', 'التحويلات بين المحافظ', 'مركز المساعدة', 'دليل الاستخدام', 'اللغة والعملات', 'أسعار الصرف']) {
      expect(all, isNot(contains(inside)), reason: inside);
    }
  });
}
