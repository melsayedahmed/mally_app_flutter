import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/features/extras/about_screen.dart';
import 'package:mally/features/extras/privacy_screen.dart';
import 'package:material_ui/material_ui.dart';

/// «عن المنصة» (the web's Settings → عن المنصة): who made Mally, its links, and the privacy policy.
void main() {
  testWidgets('the creator, the figures, the links and the privacy policy', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(SettingsScope(
      settings: AppSettings(),
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const AboutScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('عن المنصة'), findsOneWidget);
    expect(find.text('مهاب محمد'), findsOneWidget);
    expect(find.text('50+'), findsOneWidget);
    expect(find.text('زيارة معرض أعمالي'), findsOneWidget);
    expect(find.text('LinkedIn'), findsOneWidget);
    expect(find.text('GitHub'), findsOneWidget);
    await tester.dragUntilVisible(find.text('اقرأ سياسة الخصوصية'), find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اقرأ سياسة الخصوصية'));
    await tester.pumpAndSettle();
    expect(find.byType(PrivacyPolicyScreen), findsOneWidget);
  });
}
