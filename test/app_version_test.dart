import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/features/more/more_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// The last line of «المزيد»: the version and build number the app was built with.
void main() {
  testWidgets('«الإصدار 1.0.0 (8)»', (tester) async {
    PackageInfo.setMockInitialValues(appName: 'Mally', packageName: 'app.mali.mally', version: '1.0.0', buildNumber: '8', buildSignature: '');
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const Scaffold(body: AppVersionLine()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('الإصدار 1.0.0 (8)'), findsOneWidget);
  });
}
