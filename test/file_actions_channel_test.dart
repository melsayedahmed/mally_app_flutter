import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/api/api_client.dart' show DownloadedFile;
import 'package:mally/core/files/file_actions.dart';

/// What the app sends on `mally/files` and how it reads the answers — the contract Android's
/// MainActivity and the iPhone's MallyFilesPlugin both answer (argument names, result shapes, errors).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('mally/files');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  void answer(Object? Function(MethodCall call) reply) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return reply(call);
    });
  }

  setUp(calls.clear);
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('stash, share, open, save: the names and arguments both phones read', () async {
    answer((c) => switch (c.method) {
          'stash' => 'report.pdf',
          'open' => true,
          'saveToDownloads' => 'Files/مالي/report.pdf',
          _ => true,
        });
    final files = FileActions.instance;
    final bytes = Uint8List.fromList([1, 2, 3]);
    expect(await files.stash(DownloadedFile(name: 'report.pdf', mimeType: 'application/pdf', bytes: bytes)), 'report.pdf');
    await files.share('report.pdf', 'application/pdf', title: 'مشاركة الملف');
    expect(await files.open('report.pdf', 'application/pdf'), isTrue);
    expect(await files.saveToDownloads('report.pdf', 'application/pdf'), 'Files/مالي/report.pdf');
    expect(await files.openUrl('https://mally-finance.com'), isTrue);
    await files.shareText('جرّب «مالي»', title: 'دعوة الأصدقاء');

    expect([for (final c in calls) c.method], ['stash', 'share', 'open', 'saveToDownloads', 'openUrl', 'shareText']);
    expect(calls[0].arguments, {'name': 'report.pdf', 'bytes': bytes});
    expect(calls[1].arguments, {'name': 'report.pdf', 'mime': 'application/pdf', 'title': 'مشاركة الملف'});
    expect(calls[2].arguments, {'name': 'report.pdf', 'mime': 'application/pdf'});
    expect(calls[3].arguments, {'name': 'report.pdf', 'mime': 'application/pdf'});
    expect(calls[4].arguments, {'url': 'https://mally-finance.com'});
    expect(calls[5].arguments, {'text': 'جرّب «مالي»', 'title': 'دعوة الأصدقاء'});
  });

  test('pick: the types and the image limits go out; a choice comes back as a file, a cancel as null', () async {
    final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF]);
    var cancel = false;
    answer((c) => cancel ? null : {'name': 'me.jpg', 'mime': 'image/jpeg', 'bytes': bytes});
    final f = await FileActions.instance.pick(types: const ['image/png', 'image/jpeg', 'image/webp'], maxSide: 512, maxBytes: 240 * 1024);
    expect(calls.single.arguments, {
      'types': ['image/png', 'image/jpeg', 'image/webp'],
      'maxSide': 512,
      'maxBytes': 240 * 1024,
    });
    expect([f!.name, f.mimeType, f.bytes], ['me.jpg', 'image/jpeg', bytes]);

    cancel = true;
    expect(await FileActions.instance.pick(types: const ['text/csv']), isNull);
    expect(calls.last.arguments, {'types': ['text/csv'], 'maxSide': null, 'maxBytes': null});
  });

  test("the phone's error is shown as it is; a phone without the code says it is not available", () async {
    answer((c) => throw PlatformException(code: 'FILES', message: 'الملف لم يعد موجوداً على الموبايل — جهّزه من جديد'));
    await expectLater(
      FileActions.instance.share('gone.pdf', 'application/pdf', title: 'x'),
      throwsA(isA<FileActionFailure>().having((e) => e.message, 'message', 'الملف لم يعد موجوداً على الموبايل — جهّزه من جديد')),
    );
    messenger.setMockMethodCallHandler(channel, null);
    await expectLater(
      FileActions.instance.openUrl('https://mally-finance.com'),
      throwsA(isA<FileActionFailure>().having((e) => e.message, 'message', 'غير متاح على هذا الجهاز')),
    );
  });
}
