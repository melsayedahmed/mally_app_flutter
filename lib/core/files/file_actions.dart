import 'package:flutter/services.dart';

import '../api/api_client.dart';

/// What the app does with a file the server generated: keep it on the phone
/// (the app's cache), then share it, open it, or save it to Downloads — each
/// only when the user taps it. The phone does the work over the channel
/// `mally/files`: Android in MainActivity, the iPhone in packages/mally_files
/// (share sheet, Quick Look, Files › On My iPhone › مالي, the Photos and Files
/// pickers); tests replace [FileActions.instance].
abstract class FileActions {
  static FileActions instance = const _PlatformFileActions();

  /// Keeps [file] in the app's cache; returns the name to pass to the actions below.
  Future<String> stash(DownloadedFile file);

  /// The share sheet (WhatsApp, Gmail, Drive…).
  Future<void> share(String name, String mimeType, {required String title});

  /// Opens it in an app that shows this kind of file; false when the phone has none.
  Future<bool> open(String name, String mimeType);

  /// A copy in Downloads; returns where (shown to the user).
  Future<String> saveToDownloads(String name, String mimeType);

  /// A file the user chooses (the phone's own picker); null when they cancel.
  /// With [maxSide] and [maxBytes] an image comes back scaled down as JPEG.
  Future<PickedFile?> pick({List<String> types = const ['*/*'], int? maxSide, int? maxBytes});

  /// Opens a link in the phone's app for it; false when none.
  Future<bool> openUrl(String url);

  /// The share sheet with [text].
  Future<void> shareText(String text, {required String title});
}

/// A file the user picked: what it is called, its type and its bytes.
class PickedFile {
  const PickedFile({required this.name, required this.mimeType, required this.bytes});

  final String name;
  final String mimeType;
  final Uint8List bytes;
}

/// A file action that failed on the phone (storage full, no app to share to…).
class FileActionFailure implements Exception {
  const FileActionFailure(this.message);

  final String message;
}

class _PlatformFileActions implements FileActions {
  const _PlatformFileActions();

  static const _channel = MethodChannel('mally/files');

  Future<T> _call<T>(String method, Map<String, Object?> args) async {
    try {
      return (await _channel.invokeMethod<T>(method, args)) as T;
    } on PlatformException catch (e) {
      throw FileActionFailure(e.message ?? e.code);
    } on MissingPluginException {
      throw const FileActionFailure('غير متاح على هذا الجهاز');
    }
  }

  @override
  Future<String> stash(DownloadedFile file) => _call<String>('stash', {'name': file.name, 'bytes': file.bytes});

  @override
  Future<void> share(String name, String mimeType, {required String title}) => _call<bool>('share', {'name': name, 'mime': mimeType, 'title': title});

  @override
  Future<bool> open(String name, String mimeType) => _call<bool>('open', {'name': name, 'mime': mimeType});

  @override
  Future<String> saveToDownloads(String name, String mimeType) => _call<String>('saveToDownloads', {'name': name, 'mime': mimeType});

  @override
  Future<PickedFile?> pick({List<String> types = const ['*/*'], int? maxSide, int? maxBytes}) async {
    final r = await _call<Map<Object?, Object?>?>('pick', {'types': types, 'maxSide': maxSide, 'maxBytes': maxBytes});
    if (r == null) return null;
    return PickedFile(name: r['name'] as String, mimeType: r['mime'] as String, bytes: r['bytes'] as Uint8List);
  }

  @override
  Future<bool> openUrl(String url) => _call<bool>('openUrl', {'url': url});

  @override
  Future<void> shareText(String text, {required String title}) => _call<bool>('shareText', {'text': text, 'title': title});
}
