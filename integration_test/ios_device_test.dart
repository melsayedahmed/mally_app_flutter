import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mally/core/api/api_client.dart' show DownloadedFile;
import 'package:mally/core/files/file_actions.dart';
import 'package:mally_vault/mally_vault.dart';

/// On an iPhone (or the iOS simulator; the iOS release workflow runs it): the iPhone's own code behind
/// the app — files (packages/mally_files), the sealed offline copy (packages/mally_vault) and the
/// Keychain — through the same calls the screens make. Nothing here needs a network or an account.
///   flutter test integration_test/ios_device_test.dart -d SIMULATOR_ID
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const native = MethodChannel('mally/files');
  final files = FileActions.instance;

  Future<String?> presented() => native.invokeMethod<String>('testPresented');
  Future<void> dismiss() => native.invokeMethod<void>('testDismiss');
  Future<Map<String, String>> paths() async => Map<String, String>.from((await native.invokeMapMethod<String, Object?>('testPaths'))!);

  Future<void> screen(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: Text('مالي')))));
    await tester.pumpAndSettle();
  }

  Future<void> waitFor(WidgetTester tester, String type) async {
    for (var i = 0; i < 40 && await presented() != type; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(await presented(), type);
  }

  /// A real PDF (one empty page).
  Uint8List pdf() {
    const objects = ['<< /Type /Catalog /Pages 2 0 R >>', '<< /Type /Pages /Kids [3 0 R] /Count 1 >>', '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 200] >>'];
    final out = StringBuffer('%PDF-1.4\n');
    final offsets = <int>[];
    for (var i = 0; i < objects.length; i++) {
      offsets.add(out.length);
      out.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
    }
    final xref = out.length;
    out.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
    for (final o in offsets) {
      out.write('${o.toString().padLeft(10, '0')} 00000 n \n');
    }
    out.write('trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n');
    return Uint8List.fromList(out.toString().codeUnits);
  }

  Future<Uint8List> png(int width, int height) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(Rect.fromLTWH(0, 0, width / 2, height.toDouble()), Paint()..color = const Color(0xFF0A8168));
    canvas.drawRect(Rect.fromLTWH(width / 2, 0, width / 2, height.toDouble()), Paint()..color = const Color(0x00000000));
    final image = await recorder.endRecording().toImage(width, height);
    return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  }

  testWidgets('an export: kept (8 newest, names only), saved to Files, opened in Quick Look, shared', (tester) async {
    await screen(tester);
    final dirs = await paths();

    final name = await files.stash(DownloadedFile(name: '../../تقرير الشهر.pdf', mimeType: 'application/pdf', bytes: pdf()));
    expect(name, 'تقرير الشهر.pdf', reason: 'a file name only, never a path out of exports/');
    expect(File('${dirs['exports']}/$name').existsSync(), isTrue);

    for (var i = 0; i < 12; i++) {
      await files.stash(DownloadedFile(name: 'old-$i.csv', mimeType: 'text/csv', bytes: Uint8List.fromList('a,b\n1,$i\n'.codeUnits)));
    }
    expect(Directory(dirs['exports']!).listSync().length, lessThanOrEqualTo(9), reason: 'the folder never grows');
    final kept = await files.stash(DownloadedFile(name: 'تقرير الشهر.pdf', mimeType: 'application/pdf', bytes: pdf()));

    final where = await files.saveToDownloads(kept, 'application/pdf');
    expect(where, endsWith('/تقرير الشهر.pdf'));
    final saved = File('${dirs['saved']}/تقرير الشهر.pdf');
    expect(saved.readAsBytesSync(), pdf(), reason: 'the same bytes, in Files › On My iPhone › مالي');
    await files.saveToDownloads(kept, 'application/pdf');
    expect(saved.existsSync(), isTrue, reason: 'saving again replaces it');

    expect(await files.open(kept, 'application/pdf'), isTrue);
    await waitFor(tester, 'QLPreviewController');
    await dismiss();

    await files.share(kept, 'application/pdf', title: 'مشاركة الملف');
    await waitFor(tester, 'UIActivityViewController');
    await dismiss();

    await expectLater(files.share('not-there.pdf', 'application/pdf', title: 'x'), throwsA(isA<FileActionFailure>()));
  });

  testWidgets('text to share and links', (tester) async {
    await screen(tester);
    await files.shareText('جرّب «مالي»: https://mally-finance.com', title: 'دعوة الأصدقاء');
    await waitFor(tester, 'UIActivityViewController');
    await dismiss();

    expect(await files.openUrl('mally-no-such-app-${DateTime.now().millisecondsSinceEpoch}://x'), isFalse, reason: 'no app for the link');
    expect(await files.openUrl('not a link'), isFalse);
  });

  testWidgets('pickers: Photos for a picture, Files for a document, a choice for either; one at a time', (tester) async {
    await screen(tester);

    final avatar = files.pick(types: const ['image/png', 'image/jpeg', 'image/webp'], maxSide: 512, maxBytes: 240 * 1024);
    await waitFor(tester, 'PHPickerViewController');
    await expectLater(files.pick(types: const ['text/csv']), throwsA(isA<FileActionFailure>()), reason: 'busy: one picker at a time');
    await dismiss();
    expect(await avatar, isNull, reason: 'closed without a choice');

    final thndr = files.pick(types: const ['application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'application/vnd.ms-excel', 'text/csv', 'application/octet-stream']);
    await waitFor(tester, 'UIDocumentPickerViewController');
    await dismiss();
    expect(await thndr, isNull);

    final proof = files.pick(types: const ['image/png', 'image/jpeg', 'image/webp', 'application/pdf'], maxSide: 2000, maxBytes: 2900 * 1024);
    await waitFor(tester, 'UIAlertController');
    await dismiss();
    expect(await proof, isNull);

    final types = (await native.invokeListMethod<String>('testContentTypes', {
      'types': ['text/csv', 'text/comma-separated-values', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'application/pdf', 'application/octet-stream', '*/*'],
    }))!;
    expect(types, ['public.comma-separated-values-text', 'org.openxmlformats.spreadsheetml.sheet', 'com.adobe.pdf', 'public.data', 'public.item']);
  });

  testWidgets('a picked picture is scaled down to JPEG within the size the server takes', (tester) async {
    await screen(tester);
    final source = await png(2000, 1000);
    final jpeg = (await native.invokeMethod<Uint8List>('testShrink', {'bytes': source, 'maxSide': 512, 'maxBytes': 240 * 1024}))!;
    expect(jpeg.sublist(0, 3), [0xFF, 0xD8, 0xFF], reason: 'JPEG');
    expect(jpeg.length, lessThanOrEqualTo(240 * 1024));
    final image = (await (await ui.instantiateImageCodec(jpeg)).getNextFrame()).image;
    expect([image.width, image.height], [512, 256]);
    await expectLater(native.invokeMethod('testShrink', {'bytes': Uint8List.fromList([1, 2, 3]), 'maxSide': 10, 'maxBytes': 10}), throwsA(isA<PlatformException>()));
  });

  testWidgets('the offline copy: sealed with the Keychain key, bound to its name, gone when tampered with', (tester) async {
    await MallyVault.clear();
    final data = Uint8List.fromList(List.generate(5000, (i) => i % 251));
    await MallyVault.write('abc123', data);
    expect(await MallyVault.read('abc123'), data);
    expect(await MallyVault.read('missing0'), isNull);

    final support = Directory('${(await paths())['saved']!}/../Library/Application Support/offline');
    final sealed = File('${support.path}/abc123');
    expect(sealed.existsSync(), isTrue);
    final raw = sealed.readAsBytesSync();
    expect(raw.length, data.length + 1 + 12 + 16, reason: 'version, nonce, ciphertext, tag');
    expect(String.fromCharCodes(raw).contains(String.fromCharCodes(data.sublist(0, 64))), isFalse, reason: 'not readable on disk');

    File('${support.path}/zzz999').writeAsBytesSync(raw);
    expect(await MallyVault.read('zzz999'), isNull, reason: 'a copy under another name does not open');
    raw[raw.length - 1] ^= 0xFF;
    sealed.writeAsBytesSync(raw);
    expect(await MallyVault.read('abc123'), isNull, reason: 'tampered');
    expect(sealed.existsSync(), isFalse, reason: 'and deleted');

    for (var i = 0; i < 6; i++) {
      await MallyVault.write('k$i', data, keep: 3);
    }
    expect(support.listSync().whereType<File>().length, 3, reason: 'only the newest are kept');
    await MallyVault.clear();
    expect(await MallyVault.read('k5'), isNull);
  });

  testWidgets('the session store: the iPhone Keychain', (tester) async {
    const storage = FlutterSecureStorage();
    await storage.write(key: 'mally.test.keychain', value: 'جلسة');
    expect(await storage.read(key: 'mally.test.keychain'), 'جلسة');
    await storage.delete(key: 'mally.test.keychain');
    expect(await storage.read(key: 'mally.test.keychain'), isNull);
  });
}
