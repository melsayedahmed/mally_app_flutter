import 'package:mally_widgets/mally_widgets.dart';

import '../../core/push/app_push.dart';
import '../sms/bank_sms_service.dart';
import '../../core/api/api_client.dart';
import '../../core/api/cookie_store.dart';

/// The account: signing in (with the second step of two-factor accounts),
/// signing up, a forgotten password, signing out, and who is signed in now.
/// Screens talk to this interface only; [ApiAuthRepository] is the server,
/// [DemoAuthRepository] the offline demo.
abstract interface class AuthRepository {
  /// True while no server is involved: the UI must say so.
  bool get isDemo;

  /// Who is signed in on this phone (`GET /api/auth/session`), or null.
  Future<AuthSession?> restore();

  /// `POST /api/auth/login`. Throws [AuthFailure].
  Future<SignInResult> signIn({required String email, required String password});

  /// `POST /api/auth/mfa`: the code from the authenticator app, or a recovery code.
  Future<AuthSession> completeMfa({required String challenge, String? code, String? recoveryCode});

  /// `POST /api/auth/register`.
  Future<AuthSession> register({required String email, required String phone, required String password, required String confirmPassword, required String language});

  /// `POST /api/auth/forgot-password`: the same answer whether or not the email has an account.
  Future<void> forgotPassword(String email);

  /// `POST /api/auth/logout`; the session cookie is dropped on the phone either way.
  Future<void> signOut();
}

/// The signed-in account (the parts of AccountProfile the app uses).
class AuthSession {
  const AuthSession({
    required this.email,
    required this.isDemo,
    this.userId = 0,
    this.displayName,
    this.fullName,
    this.onboardingCompleted = true,
    this.onboardingStep = 6,
    this.currencyCode = 'EGP',
    this.language = 'ar',
    this.emailVerified = true,
  });

  factory AuthSession.fromJson(Map<String, dynamic> user) {
    final onboarding = user['onboarding'] as Map<String, dynamic>? ?? const {};
    return AuthSession(
      email: user['email'] as String,
      isDemo: false,
      userId: user['id'] as int? ?? 0,
      displayName: user['displayName'] as String?,
      fullName: user['fullName'] as String?,
      onboardingCompleted: onboarding['completed'] as bool? ?? true,
      onboardingStep: onboarding['step'] as int? ?? 1,
      currencyCode: user['currencyCode'] as String? ?? 'EGP',
      language: user['language'] as String? ?? 'ar',
      emailVerified: user['emailVerified'] as bool? ?? false,
    );
  }

  final String email;
  final bool isDemo;
  final int userId;
  final String? displayName;
  final String? fullName;
  final bool onboardingCompleted;
  final int onboardingStep;

  /// The account's ledger currency: every total is in it.
  final String currencyCode;
  final String language;
  final bool emailVerified;

  /// How to greet: the chosen name, else the email's name.
  String get greetingName => displayName ?? fullName?.split(' ').first ?? email.split('@').first;
}

sealed class SignInResult {
  const SignInResult();
}

class SignedIn extends SignInResult {
  const SignedIn(this.session);

  final AuthSession session;
}

/// The password was right; the account needs its second factor before a session exists.
class MfaRequired extends SignInResult {
  const MfaRequired(this.challenge);

  final String challenge;
}

class AuthFailure implements Exception {
  const AuthFailure({this.message, this.fieldErrors = const {}, this.code});

  factory AuthFailure.fromApi(ApiException e) => AuthFailure(message: e.fields.isEmpty || e.isNetwork ? e.message : null, fieldErrors: e.fields, code: e.code);

  /// Form-level message (an Arabic key for `context.t`).
  final String? message;

  /// Field → Arabic message key, as the API's `error.fields`.
  final Map<String, String> fieldErrors;
  final String? code;
}

// ---------------------------------------------------------------- validation (the web's shared schemas, for instant feedback; the server decides)

const _required = 'هذا الحقل مطلوب';
const _emailBad = 'أدخل بريداً إلكترونياً صحيحاً';

String? _email(String email) {
  final e = email.trim();
  if (e.isEmpty) return _required;
  if (e.length > 254 || !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(e)) return _emailBad;
  return null;
}

/// `loginSchema`: a valid email, a non-empty password.
Map<String, String> validateSignIn({required String email, required String password}) => {
      'email': ?_email(email),
      if (password.isEmpty) 'password': _required,
    };

/// `normalizePhone`: Egyptian local numbers, "00" or "+" international prefixes → E.164, else null.
String? normalizePhone(String input) {
  final digits = input.replaceAll(RegExp('[\\s\\-().‎‏]'), '');
  String e164;
  if (RegExp(r'^01[0125][0-9]{8}$').hasMatch(digits)) {
    e164 = '+20${digits.substring(1)}';
  } else if (RegExp(r'^00[1-9][0-9]{7,14}$').hasMatch(digits)) {
    e164 = '+${digits.substring(2)}';
  } else if (RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(digits)) {
    e164 = digits;
  } else {
    return null;
  }
  if (e164.startsWith('+20') && !RegExp(r'^\+201[0125][0-9]{8}$').hasMatch(e164)) return null;
  return e164;
}

/// `newPasswordField`: 8–128 characters, at least one letter and one digit.
String? newPasswordError(String p) {
  if (p.isEmpty) return _required;
  if (p.length < 8) return 'كلمة المرور يجب ألا تقل عن 8 أحرف';
  if (p.length > 128) return 'كلمة المرور يجب ألا تزيد عن 128 حرفاً';
  if (!RegExp(r'\p{L}', unicode: true).hasMatch(p) || !RegExp(r'\p{N}', unicode: true).hasMatch(p)) return 'كلمة المرور يجب أن تحتوي على حرف واحد ورقم واحد على الأقل';
  return null;
}

/// `registerSchema`.
Map<String, String> validateRegister({required String email, required String phone, required String password, required String confirmPassword}) => {
      'email': ?_email(email),
      if (phone.trim().isEmpty) 'phone': _required else if (normalizePhone(phone) == null) 'phone': 'أدخل رقم موبايل صحيحاً، مثل 01012345678 أو ‎+201012345678',
      'password': ?newPasswordError(password),
      if (confirmPassword.isEmpty) 'confirmPassword': _required else if (confirmPassword != password) 'confirmPassword': 'كلمتا المرور غير متطابقتين',
    };

/// `forgotPasswordSchema`.
Map<String, String> validateForgot(String email) => {'email': ?_email(email)};

/// The second factor: 6 digits from the app, or a 10-character recovery code — exactly one.
Map<String, String> validateMfa({String code = '', String recoveryCode = ''}) {
  final c = code.replaceAll(RegExp(r'[\s-]'), '');
  final r = recoveryCode.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
  if (c.isNotEmpty && !RegExp(r'^[0-9]{6}$').hasMatch(c)) return {'code': 'أدخل الرمز المكوّن من 6 أرقام من تطبيق المصادقة'};
  if (r.isNotEmpty && !RegExp(r'^[A-Z2-7]{10}$').hasMatch(r)) return {'recoveryCode': 'رمز الاسترداد غير صالح'};
  if (c.isEmpty && r.isEmpty) return {'code': 'أدخل رمز التطبيق أو رمز استرداد'};
  return {};
}

// ---------------------------------------------------------------- the server

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._api, this._cookies);

  final ApiClient _api;
  final CookieStore _cookies;

  @override
  bool get isDemo => false;

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on ApiException catch (e) {
      throw AuthFailure.fromApi(e);
    }
  }

  AuthSession _session(dynamic data) => AuthSession.fromJson((data as Map<String, dynamic>)['user'] as Map<String, dynamic>);

  @override
  Future<AuthSession?> restore() async {
    if (!await _cookies.hasSession) return null;
    final data = await _guard(() => _api.get('/auth/session')) as Map<String, dynamic>;
    return data['authenticated'] == true ? _session(data) : null;
  }

  @override
  Future<SignInResult> signIn({required String email, required String password}) async {
    final errors = validateSignIn(email: email, password: password);
    if (errors.isNotEmpty) throw AuthFailure(fieldErrors: errors);
    final data = await _guard(() => _api.post('/auth/login', {'email': email.trim(), 'password': password})) as Map<String, dynamic>;
    // A new sign-in (perhaps another account): no earlier offline copy or bank-message suggestion is ever shown to it.
    await _api.offline?.clear();
    await BankSms.instance.forget();
    if (data['mfaChallenge'] is String) return MfaRequired(data['mfaChallenge'] as String);
    return SignedIn(_session(data));
  }

  @override
  Future<AuthSession> completeMfa({required String challenge, String? code, String? recoveryCode}) async {
    final errors = validateMfa(code: code ?? '', recoveryCode: recoveryCode ?? '');
    if (errors.isNotEmpty) throw AuthFailure(fieldErrors: errors);
    return _session(await _guard(() => _api.post('/auth/mfa', {
          'challenge': challenge,
          if (code != null && code.trim().isNotEmpty) 'code': code,
          if (recoveryCode != null && recoveryCode.trim().isNotEmpty) 'recoveryCode': recoveryCode,
        })));
  }

  @override
  Future<AuthSession> register({required String email, required String phone, required String password, required String confirmPassword, required String language}) async {
    final errors = validateRegister(email: email, phone: phone, password: password, confirmPassword: confirmPassword);
    if (errors.isNotEmpty) throw AuthFailure(fieldErrors: errors);
    await _api.offline?.clear();
    await BankSms.instance.forget();
    return _session(await _guard(() => _api.post('/auth/register', {'email': email.trim(), 'phone': phone.trim(), 'password': password, 'confirmPassword': confirmPassword, 'language': language})));
  }

  @override
  Future<void> forgotPassword(String email) async {
    final errors = validateForgot(email);
    if (errors.isNotEmpty) throw AuthFailure(fieldErrors: errors);
    await _guard(() => _api.post('/auth/forgot-password', {'email': email.trim()}));
  }

  @override
  Future<void> signOut() async {
    // This phone stops getting this account's notices (while the session still works), and forgets its bank messages.
    await AppPush.stop(_api);
    await BankSms.instance.forget();
    // Nothing of this account stays on the home screen.
    await MallyWidgets.clear();
    try {
      await _api.post('/auth/logout');
    } on ApiException {
      // Signed out on the phone regardless; the server session expires on its own.
    } finally {
      await _cookies.clearSession();
      // Signed out: this account's offline copy goes too.
      await _api.offline?.clear();
    }
  }
}

// ---------------------------------------------------------------- the demo

/// Demo sign-in: validates like the server, waits briefly, and accepts any
/// valid input. It never sends the credentials anywhere.
class DemoAuthRepository implements AuthRepository {
  @override
  bool get isDemo => true;

  @override
  Future<AuthSession?> restore() async => null;

  @override
  Future<SignInResult> signIn({required String email, required String password}) async {
    final errors = validateSignIn(email: email, password: password);
    if (errors.isNotEmpty) throw AuthFailure(fieldErrors: errors);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    return SignedIn(AuthSession(email: email.trim().toLowerCase(), isDemo: true));
  }

  @override
  Future<AuthSession> completeMfa({required String challenge, String? code, String? recoveryCode}) async => throw const AuthFailure(message: 'غير متاح في هذه المرحلة');

  @override
  Future<AuthSession> register({required String email, required String phone, required String password, required String confirmPassword, required String language}) async {
    final errors = validateRegister(email: email, phone: phone, password: password, confirmPassword: confirmPassword);
    if (errors.isNotEmpty) throw AuthFailure(fieldErrors: errors);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    return AuthSession(email: email.trim().toLowerCase(), isDemo: true);
  }

  @override
  Future<void> forgotPassword(String email) async {
    final errors = validateForgot(email);
    if (errors.isNotEmpty) throw AuthFailure(fieldErrors: errors);
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }

  @override
  Future<void> signOut() async {}
}
