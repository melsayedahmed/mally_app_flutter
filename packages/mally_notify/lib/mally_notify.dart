import 'package:flutter/services.dart';

/// A notice the user tapped on the phone: its server id and link.
typedef OpenedNotice = ({int id, String? url});

/// Mally's notices on the phone (Android): shown like a messaging app's —
/// banner, sound, lock screen — and the one a tap opened.
class MallyNotify {
  MallyNotify._();

  static const _channel = MethodChannel('app.mali/notify');
  static void Function(OpenedNotice notice)? _onOpened;

  /// Shows one notice. [id] is the server's notification id (a repeat replaces it).
  static Future<bool> show({required int id, required String title, required String body, String? url, required String channelName, required String channelDescription}) async =>
      await _channel.invokeMethod<bool>('show', {'id': id, 'title': title, 'body': body, 'url': url, 'channelName': channelName, 'channelDescription': channelDescription}) ?? false;

  static Future<void> cancelAll() => _channel.invokeMethod<void>('cancelAll');

  /// The phone lets the app show notices.
  static Future<bool> enabled() async => await _channel.invokeMethod<bool>('enabled') ?? false;

  /// The notice whose tap started the app (once), if any.
  static Future<OpenedNotice?> takeLaunch() async {
    final m = await _channel.invokeMapMethod<String, Object?>('takeLaunch');
    return m == null ? null : (id: m['id'] as int, url: m['url'] as String?);
  }

  /// Taps while the app is already running.
  static void onOpened(void Function(OpenedNotice notice)? handler) {
    _onOpened = handler;
    _channel.setMethodCallHandler(
      handler == null
          ? null
          : (call) async {
              if (call.method == 'opened') {
                final m = Map<String, Object?>.from(call.arguments as Map);
                _onOpened?.call((id: m['id'] as int, url: m['url'] as String?));
              }
            },
    );
  }
}
