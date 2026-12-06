import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../push/app_push.dart';

/// What a crash report carries instead of the error itself: its type only.
///
/// An error's message can hold the user's data (a server message with an
/// amount, a name in a parse error, a wallet in an assertion). Crashlytics
/// gets the error's type and the stack — where in the code it happened — never
/// the message, so nothing of the user's money or records leaves the phone.
class ReportedError {
  ReportedError(Object error) : type = error.runtimeType.toString();

  final String type;

  @override
  String toString() => type;
}

/// Crash reporting (Firebase Crashlytics), release builds only: uncaught
/// Flutter and Dart errors as [ReportedError]s, plus Android's own crashes
/// (which carry no app data). Off without Firebase settings, in debug and
/// profile builds, and in the demo.
class CrashReports {
  CrashReports._();

  static bool get available => AppPush.available;

  /// Called at launch, after Firebase is set up for notifications.
  static Future<void> setUp() async {
    if (!available) return;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: AppPush.options);
      final crashlytics = FirebaseCrashlytics.instance;
      await crashlytics.setCrashlyticsCollectionEnabled(kReleaseMode);
      if (!kReleaseMode) return;
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        previous?.call(details);
        crashlytics.recordError(ReportedError(details.exception), details.stack, fatal: true, printDetails: false);
      };
      PlatformDispatcher.instance.onError = (error, stack) {
        crashlytics.recordError(ReportedError(error), stack, fatal: true, printDetails: false);
        return true;
      };
    } catch (e) {
      debugPrint('CrashReports: not started ($e)');
    }
  }
}
