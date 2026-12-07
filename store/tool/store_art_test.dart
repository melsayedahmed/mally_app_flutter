// Google Play graphics, drawn by the app itself on its invented demo data:
//   flutter test store/tool/store_art_test.dart
// writes store/graphics/feature-graphic-{ar,en}.png (1024×500) and
// store/graphics/screenshots/{ar,en}/0N-*.png (1080×1920): each screen in a phone frame with a
// caption and a «بيانات توضيحية / Sample data» label (demo data is never presented as real).
// Not part of `flutter test test` (it lives outside test/).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/i18n/strings.dart' show loadServerEnglish;
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

const _green = Color(0xFF0D7F6A);
const _greenDark = Color(0xFF06463B);

Future<void> main() async {
  setUpAll(() async {
    final cairo = FontLoader('Cairo');
    for (final w in [400, 500, 600, 700, 800]) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
    }
    await cairo.load();
    final lucide = FontLoader('packages/lucide_icons_flutter/Lucide')..addFont(rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'));
    await lucide.load();
    // Material's own icons, and a stand-in for the phone's monospace (the masked card number) — tests have neither.
    final material = FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await material.load();
    final mono = FontLoader('monospace')..addFont(rootBundle.load('assets/fonts/Cairo-600.ttf'));
    await mono.load();
  });

  Future<Uint8List> capture(WidgetTester tester, GlobalKey key, double pixelRatio) async {
    final bytes = await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: pixelRatio);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    return bytes!;
  }

  void save(String path, Uint8List bytes) {
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.pumpAndSettle();
  }

  /// One screen of the demo app, by default at 360×720 dp (1080×2160 px).
  Future<Uint8List> shoot(
    WidgetTester tester, {
    required bool english,
    required Brightness brightness,
    Future<void> Function()? go,
    Size size = const Size(1080, 2160),
    double ratio = 3,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = ratio;
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: MallyApp(repositories: AppRepositories.demo())));
    await tester.pumpAndSettle();
    if (english) {
      await tester.ensureVisible(find.text('English'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
    }
    await tester.enterText(find.byType(TextField).at(0), 'demo@mally.app');
    await tester.enterText(find.byType(TextField).at(1), 'secret123');
    await tester.tap(find.byType(PrimaryButton));
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    if (go != null) {
      await go();
      await settle(tester);
    }
    // Let images and entrances finish.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    return capture(tester, key, ratio);
  }

  Future<void> tab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
  }

  Future<void> moreEntry(WidgetTester tester, String more, String label) async {
    await tester.tap(find.text(more).last);
    await settle(tester);
    for (var i = 0; i < 160 && find.text(label).hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -80));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).hitTestable().last);
  }

  /// The store frame: brand background, caption, the screen in a rounded phone, the sample-data label.
  Future<Uint8List> frame(WidgetTester tester, {required Uint8List screen, required String caption, required bool english}) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    final image = MemoryImage(screen);
    await tester.pumpWidget(Directionality(
      textDirection: english ? TextDirection.ltr : TextDirection.rtl,
      child: RepaintBoundary(
        key: key,
        child: Container(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_green, _greenDark])),
          child: Column(children: [
            const SizedBox(height: 34),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(caption, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontFamily: 'Cairo', fontSize: 25, height: 1.35, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: const Color(0xFF0B1512), borderRadius: BorderRadius.circular(34), boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 30, offset: Offset(0, 14))]),
                  child: ClipRRect(borderRadius: BorderRadius.circular(28), child: AspectRatio(aspectRatio: 1 / 2, child: Image(image: image, fit: BoxFit.cover))),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 10, 0, 14),
              child: Text(english ? 'Sample data' : 'بيانات توضيحية', style: const TextStyle(fontFamily: 'Cairo', fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xCCFFFFFF))),
            ),
          ]),
        ),
      ),
    ));
    await tester.runAsync(() => precacheImage(image, tester.element(find.byKey(key))));
    await tester.pumpAndSettle();
    return capture(tester, key, 3);
  }

  testWidgets('store screenshots', (tester) async {
    await tester.runAsync(() => loadServerEnglish(rootBundle));
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    for (final english in [false, true]) {
      final lang = english ? 'en' : 'ar';
      final more = english ? 'More' : 'المزيد';
      final shots = <(String, String, Brightness, Future<void> Function()?)>[
        ('01-home', english ? 'All your money in one place' : 'كل أموالك في مكان واحد', Brightness.light, null),
        ('02-transactions', english ? 'Income and expenses, every day' : 'دخلك ومصروفاتك يوم بيوم', Brightness.light, () => tab(tester, english ? 'Transactions' : 'العمليات')),
        ('03-wallets', english ? 'Cash, banks and e-wallets together' : 'الكاش والبنوك والمحافظ الإلكترونية معاً', Brightness.light, () => tab(tester, english ? 'Wallets' : 'المحافظ')),
        ('04-cards', english ? 'Credit cards: owed, available, due' : 'بطاقاتك: المستحق والمتاح والسداد', Brightness.light, () => moreEntry(tester, more, english ? 'Credit cards' : 'بطاقات الائتمان')),
        ('05-associations', english ? 'Savings circles and installments' : 'الجمعيات والأقساط بالجنيه', Brightness.light, () => moreEntry(tester, more, english ? 'Associations' : 'الجمعيات')),
        ('06-dark', english ? 'Light or dark, Arabic or English' : 'فاتح أو داكن، عربي أو إنجليزي', Brightness.dark, null),
      ];
      for (final (name, caption, brightness, go) in shots) {
        final screen = await shoot(tester, english: english, brightness: brightness, go: go);
        save('store/graphics/screenshots/$lang/$name.png', await frame(tester, screen: screen, caption: caption, english: english));
      }
    }
  });

  // The website's landing page shows this app's home screen in its phone frame, at the guide's phone size
  // (390×844 dp, 780×1688 px), in dark mode like the desktop picture beside it.
  testWidgets('website phone picture', (tester) async {
    await tester.runAsync(() => loadServerEnglish(rootBundle));
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    for (final english in [false, true]) {
      final screen = await shoot(tester, english: english, brightness: Brightness.dark, size: const Size(780, 1688), ratio: 2);
      save('store/graphics/web/${english ? 'en' : 'ar'}-home.png', screen);
    }
  });

  testWidgets('feature graphic', (tester) async {
    addTearDown(tester.view.reset);
    for (final english in [false, true]) {
      tester.view.physicalSize = const Size(1024, 500);
      tester.view.devicePixelRatio = 1;
      final key = GlobalKey();
      final icon = MemoryImage(File('store/graphics/icon-512.png').readAsBytesSync());
      await tester.pumpWidget(Directionality(
        textDirection: english ? TextDirection.ltr : TextDirection.rtl,
        child: RepaintBoundary(
          key: key,
          child: Container(
            decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_green, _greenDark])),
            padding: const EdgeInsets.symmetric(horizontal: 72),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(44), child: Image(image: icon, width: 200, height: 200)),
              const SizedBox(width: 48),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(english ? 'Mally' : 'مالي', style: const TextStyle(fontFamily: 'Cairo', fontSize: 84, height: 1.1, fontWeight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 8),
                  Text(
                    english ? 'Your personal finances — in Arabic and English' : 'إدارة أموالك الشخصية — بالعربي',
                    style: const TextStyle(fontFamily: 'Cairo', fontSize: 30, height: 1.4, fontWeight: FontWeight.w700, color: Color(0xE6FFFFFF)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    english ? 'Wallets · Budgets · Cards · Savings circles · Investments' : 'المحافظ · الميزانية · البطاقات · الجمعيات · الاستثمار',
                    style: const TextStyle(fontFamily: 'Cairo', fontSize: 21, height: 1.4, fontWeight: FontWeight.w600, color: Color(0xB3FFFFFF)),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ));
      await tester.runAsync(() => precacheImage(icon, tester.element(find.byKey(key))));
      await tester.pumpAndSettle();
      save('store/graphics/feature-graphic-${english ? 'en' : 'ar'}.png', await capture(tester, key, 1));
    }
  });
}
