import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// The home-screen widgets (Android AppWidget, iPhone WidgetKit): «فاضل كام» with «سجّل مصروف», and «عم فلوس»'s last comment. The app sends the
/// texts to show (already in its language); the phone keeps them for the widgets only, and they are cleared on
/// sign-out. A tap on a widget opens the app with an action: `expense`, `expense?category=12`, `notifications`, `open`.
class MallyWidgets {
  MallyWidgets._();

  static const _channel = MethodChannel('app.mali/widgets');
  static final _actions = StreamController<String>.broadcast();
  static bool _listening = false;

  static bool get supported => Platform.isAndroid || Platform.isIOS;

  static Future<void> _call(String method, [Map<String, Object?>? args]) async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<void>(method, args);
    } on MissingPluginException {
      // Not on this platform or in tests: no widgets.
    }
  }

  /// «فاضل كام»: title, days, caption, amount, hasProgress, progress (0–100), progressLabel, hiddenText, addLabel,
  /// categories [{id, label}] (at most 3), rtl.
  static Future<void> updateSpend(Map<String, Object?> data) => _call('update', {'kind': 'spend', 'data': data});

  /// «عم فلوس»: title, text, time, hiddenText, emptyText, rtl.
  static Future<void> updateUncle(Map<String, Object?> data) => _call('update', {'kind': 'uncle', 'data': data});

  /// Amounts hidden (the app lock is on): «••••» and no comment text.
  static Future<void> setHidden(bool hidden) => _call('setHidden', {'hidden': hidden});

  /// Sign-out: nothing of the account stays on the home screen.
  static Future<void> clear() => _call('clear');

  /// How many of the app's widgets are on the home screen (0: nothing to keep up to date).
  static Future<int> placed() async {
    if (!supported) return 0;
    try {
      return await _channel.invokeMethod<int>('placed') ?? 0;
    } on MissingPluginException {
      return 0;
    }
  }

  /// The action the app was opened with from a widget (once), or null.
  static Future<String?> launchAction() async {
    if (!supported) return null;
    try {
      return await _channel.invokeMethod<String>('launchAction');
    } on MissingPluginException {
      return null;
    }
  }

  /// Taps while the app is running.
  static Stream<String> get actions {
    if (!_listening && supported) {
      _listening = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'action' && call.arguments is String) _actions.add(call.arguments as String);
      });
    }
    return _actions.stream;
  }
}
