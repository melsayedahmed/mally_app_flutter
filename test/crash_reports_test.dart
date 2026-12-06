import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/api/api_client.dart';
import 'package:mally/core/crash/crash_reports.dart';

/// A crash report never carries an error's message (it can hold the user's
/// amounts or names): only the error's type. Off without Firebase settings.
void main() {
  test('only the type of the error is reported, never its message', () {
    const server = ApiException(status: 422, code: 'BUSINESS_RULE', message: 'الرصيد 12,500.00 ج.م في «محفظة أحمد» لا يكفي');
    final reported = ReportedError(server);
    expect(reported.toString(), 'ApiException');
    expect(reported.toString(), isNot(contains('12,500')));
    expect(ReportedError(StateError('wallet «Cash» has 99.00')).toString(), 'StateError');
    expect(ReportedError(const FormatException('bad amount 1,234.56')).toString(), 'FormatException');
  });

  test('built without Firebase settings: crash reporting is off and setting up does nothing', () async {
    expect(CrashReports.available, isFalse);
    await CrashReports.setUp();
  });
}
