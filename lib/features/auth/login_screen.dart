import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/routes.dart';
import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../data/auth/auth_repository.dart';
import '../../ui/widgets/demo_notice.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/states.dart';
import 'widgets/auth_layout.dart';

/// Sign in, mobile-first (web LoginPage): email and password, then — for a
/// two-factor account — the code screen; an account that hasn't finished the
/// first-run wizard continues there.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.notice});

  /// Why sign-in is shown (the session expired…).
  final LoginNotice? notice;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;
  int _rejections = 0;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _reject(Map<String, String> errors, [String? message]) {
    HapticFeedback.mediumImpact();
    setState(() {
      _errors = errors;
      _formError = message;
      _phase = ButtonPhase.idle;
      _rejections++;
    });
  }

  Future<void> _submit() async {
    if (_phase != ButtonPhase.idle) return;
    final errors = validateSignIn(email: _email.text, password: _password.text);
    if (errors.isNotEmpty) return _reject(errors);
    FocusScope.of(context).unfocus();
    setState(() {
      _phase = ButtonPhase.loading;
      _formError = null;
    });
    try {
      final result = await Repos.of(context).auth.signIn(email: _email.text, password: _password.text);
      if (!mounted) return;
      switch (result) {
        case MfaRequired(:final challenge):
          setState(() => _phase = ButtonPhase.idle);
          TextInput.finishAutofillContext();
          Navigator.of(context).pushNamed(AppRoutes.mfa, arguments: challenge);
        case SignedIn(:final session):
          setState(() => _phase = ButtonPhase.success);
          // Let the check mark land before the app takes over.
          await Future<void>.delayed(context.motion(const Duration(milliseconds: 380)));
          if (!mounted) return;
          // Real accounts may save their password; the demo never offers to.
          TextInput.finishAutofillContext(shouldSave: !session.isDemo);
          openSignedIn(context, session);
      }
    } on AuthFailure catch (failure) {
      if (mounted) _reject(failure.fieldErrors, failure.message);
    }
  }

  void _clearError(String field) {
    if (_errors.containsKey(field) || _formError != null) {
      setState(() {
        _errors = Map.of(_errors)..remove(field);
        _formError = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final auth = Repos.of(context).auth;
    return AuthLayout(
      title: context.t('تسجيل الدخول'),
      subtitle: context.t('أهلاً بعودتك، سجّل الدخول لمتابعة أموالك'),
      shake: _rejections,
      top: auth.isDemo
          ? const DemoNotice(message: 'وضع تجريبي — لا يتصل بالخادم ولا يحفظ شيئاً.', languageSwitch: false)
          : (widget.notice == null ? null : FormAlert(message: context.t(widget.notice!.message))),
      form: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSize(
            duration: context.motion(Motion.medium),
            curve: Motion.easeOutSoft,
            child: _formError == null ? const SizedBox(width: double.infinity) : Padding(padding: const EdgeInsets.only(bottom: 16), child: FormAlert(message: context.t(_formError!))),
          ),
          MallyTextField(
            label: context.t('البريد الإلكتروني'),
            controller: _email,
            icon: LucideIcons.mail,
            ltr: true,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            error: _errors['email'] == null ? null : context.t(_errors['email']!),
            onChanged: (_) => _clearError('email'),
            onSubmitted: (_) => _passwordFocus.requestFocus(),
          ),
          const SizedBox(height: 16),
          MallyTextField(
            label: context.t('كلمة المرور'),
            controller: _password,
            focusNode: _passwordFocus,
            icon: LucideIcons.lock,
            password: true,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            error: _errors['password'] == null ? null : context.t(_errors['password']!),
            onChanged: (_) => _clearError('password'),
            onSubmitted: (_) => _submit(),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextLink(label: context.t('نسيت كلمة المرور؟'), onTap: () => Navigator.of(context).pushNamed(AppRoutes.forgotPassword, arguments: _email.text.trim())),
          ),
          const SizedBox(height: 6),
          PrimaryButton(label: context.t('دخول'), phase: _phase, onPressed: _submit),
        ],
      ),
      below: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(context.t('ليس لديك حساب؟{0}', [' ']), style: TextStyle(fontSize: 14, color: p.textMuted)),
            TextLink(label: context.t('إنشاء حساب جديد'), onTap: () => Navigator.of(context).pushNamed(AppRoutes.register), strong: true),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const LanguagePill(),
            const SizedBox(width: 6),
            TextLink(label: context.t('سياسة الخصوصية'), onTap: () => showLaterPhase(context), muted: true),
          ],
        ),
      ],
    );
  }
}
