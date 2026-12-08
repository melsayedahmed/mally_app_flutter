import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// One bank message as the phone keeps it (only from the senders asked for).
typedef PhoneSms = ({int id, String sender, String body, DateTime date});

/// Bank messages on Android («قراءة رسائل البنك»). Only the direct-download build may read SMS; the Google Play
/// build and the iPhone never can, and [supported] is false there. Nothing is sent or kept by this package.
class MallySms {
  MallySms._();

  static const _channel = MethodChannel('app.mali/sms');

  /// This build may read SMS (Android, direct-download build).
  static Future<bool> supported() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('supported') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  /// The user allowed reading SMS.
  static Future<bool> granted() async => Platform.isAndroid && (await _channel.invokeMethod<bool>('granted') ?? false);

  /// Asks the phone's permission (shows the system prompt once); true when allowed.
  static Future<bool> request() async => Platform.isAndroid && (await _channel.invokeMethod<bool>('request') ?? false);

  /// Messages received after [since] from senders matching [senders] (a sender's name, letters and digits only,
  /// case ignored), oldest first, at most [limit]. Every other message is never read.
  static Future<List<PhoneSms>> inbox({required DateTime since, required List<String> senders, int limit = 200}) async {
    if (!Platform.isAndroid) return const [];
    final rows = await _channel.invokeListMethod<Map<Object?, Object?>>('inbox', {'since': since.millisecondsSinceEpoch, 'senders': senders, 'limit': limit}) ?? const [];
    return [
      for (final r in rows)
        (
          id: (r['id'] as num).toInt(),
          sender: r['sender'] as String? ?? '',
          body: r['body'] as String? ?? '',
          date: DateTime.fromMillisecondsSinceEpoch((r['date'] as num).toInt()),
        ),
    ];
  }
}
