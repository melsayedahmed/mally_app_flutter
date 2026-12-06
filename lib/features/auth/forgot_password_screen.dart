import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../data/auth/auth_repository.dart';
import '../../ui/widgets/form_controls.dart';
import 'widgets/auth_layout.dart';

/// A forgotten password (web ForgotPasswordPage): the server emails a reset
/// link, and answers the same whether or not the email has an account (so
/// nobody can probe for accounts). The link opens Mally's reset page.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.email});

  /// What was typed on sign-in, to start from.
  final String? email;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final _email = TextEditingController(text: widget.email ?? '');
  String? _error;
  String? _formError;
  bool _sent = false;
  ButtonPhase _phase = ButtonPhase.idle;
  int _rejections = 0;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_phase != ButtonPhase.idle) return;
    final errors = validateForgot(_email.text);
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() {
        _error = errors['email'];
        _rejections++;
      });
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _phase = ButtonPhase.loading;
      _formError = null;
    });
    try {
      await Repos.of(context).auth.forgotPassword(_email.text);
      if (mounted) {
        setState(() {
          _phase = ButtonPhase.idle;
          _sent = true;
        });
      }
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _phase = ButtonPhase.idle;
        _error = failure.fieldErrors['email'];
        _formError = failure.message;
        _rejections++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      onBack: () => Navigator.of(context).maybePop(),
      title: context.t('نسيت كلمة المرور؟'),
      subtitle: context.t('أدخل بريدك وسنرسل لك رابطاً لتعيين كلمة مرور جديدة'),
      shake: _rejections,
      form: AnimatedSwitcher(
        duration: context.motion(Motion.medium),
        child: _sent
            ? Column(
                key: const ValueKey('sent'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FormAlert(success: true, message: context.t('إن كان هذا البريد مسجلاً لدينا، فستصلك رسالة بها رابط إعادة التعيين خلال دقائق.')),
                  const SizedBox(height: 16),
                  PrimaryButton(label: context.t('العودة لتسجيل الدخول'), onPressed: () => Navigator.of(context).maybePop()),
                ],
              )
            : Column(
                key: const ValueKey('form'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_formError != null) ...[FormAlert(message: context.t(_formError!)), const SizedBox(height: 16)],
                  MallyTextField(
                    label: context.t('البريد الإلكتروني'),
                    controller: _email,
                    icon: LucideIcons.mail,
                    ltr: true,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.send,
                    autofillHints: const [AutofillHints.email],
                    error: _error == null ? null : context.t(_error!),
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 20),
                  PrimaryButton(label: context.t('إرسال رابط إعادة التعيين'), phase: _phase, onPressed: _submit),
                ],
              ),
      ),
    );
  }
}
