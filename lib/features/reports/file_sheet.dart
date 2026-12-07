import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/files/file_actions.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/feedback.dart';

/// "20.5 KB"
String fileSize(int bytes) => bytes < 1024 ? '$bytes B' : (bytes < 1024 * 1024 ? '${(bytes / 1024).toStringAsFixed(1)} KB' : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB');

IconData fileIcon(String mime) => mime.contains('pdf')
    ? LucideIcons.fileText
    : mime.contains('zip')
        ? LucideIcons.fileArchive
        : LucideIcons.fileSpreadsheet;

/// Generates a file on the server ([download]) and offers what to do with it:
/// share (WhatsApp, mail, Drive…), open, or save to Downloads. A refusal
/// (a plan's export limit, a validation error) shows the server's reason.
Future<void> generateAndOffer(BuildContext context, Future<DownloadedFile> Function() download) async {
  final DownloadedFile file;
  try {
    file = await download();
  } on WriteFailure catch (e) {
    if (context.mounted) showProblem(context, context.t(e.message));
    return;
  }
  final String name;
  try {
    name = await FileActions.instance.stash(file);
  } on FileActionFailure catch (e) {
    if (context.mounted) showProblem(context, context.t('تعذر حفظ الملف على الجهاز: {0}', [e.message]));
    return;
  }
  if (!context.mounted) return;
  await showFileReady(context, file, name);
}

Future<void> showFileReady(BuildContext context, DownloadedFile file, String name) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: context.palette.isDark ? const Color(0xFF12161B) : Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheet) {
        final p = sheet.palette;
        Future<void> act(Future<void> Function() call) async {
          try {
            await call();
          } on FileActionFailure catch (e) {
            if (sheet.mounted) showProblem(sheet, sheet.t('تعذر تنفيذ العملية: {0}', [e.message]));
          }
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.paddingOf(sheet).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(width: 48, height: 48, decoration: BoxDecoration(color: p.incomeSoft, borderRadius: BorderRadius.circular(14)), child: Icon(fileIcon(file.mimeType), color: p.income)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(sheet.t('الملف جاهز'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.textStrong)),
                  Text('$name · ${fileSize(file.bytes.length)}', textDirection: TextDirection.ltr, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.textMuted)),
                ]),
              ),
            ]),
            const SizedBox(height: 18),
            SheetButton(
              label: sheet.t('مشاركة'),
              icon: LucideIcons.share2,
              color: p.brandText,
              onTap: () => act(() => FileActions.instance.share(name, file.mimeType, title: sheet.t('مشاركة الملف'))),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: SheetButton(
                  label: sheet.t('فتح'),
                  icon: LucideIcons.externalLink,
                  onTap: () => act(() async {
                    final opened = await FileActions.instance.open(name, file.mimeType);
                    if (!opened && sheet.mounted) showProblem(sheet, sheet.t('لا يوجد تطبيق على الموبايل يفتح هذا النوع من الملفات — شاركه أو احفظه'));
                  }),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SheetButton(
                  // The iPhone has no Downloads: it keeps the copy in Files › On My iPhone › مالي.
                  label: sheet.t(defaultTargetPlatform == TargetPlatform.iOS ? 'حفظ في الملفات' : 'حفظ في التنزيلات'),
                  icon: LucideIcons.download,
                  onTap: () => act(() async {
                    final where = await FileActions.instance.saveToDownloads(name, file.mimeType);
                    if (sheet.mounted) showDone(sheet, sheet.t('تم الحفظ في {0}', [where]));
                  }),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            Text(sheet.t('الملفات تُنشأ على الخادم من بياناتك أنت فقط، ولا تحتوي على كلمات مرور أو بيانات دخول. ملفات CSV بترميز UTF-8 لتظهر العربية صحيحة في Excel.'), style: TextStyle(fontSize: 11.5, height: 1.5, color: p.textFaint)),
          ]),
        );
      },
    );
