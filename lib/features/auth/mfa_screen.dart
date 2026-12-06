import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../data/auth/auth_repository.dart';
import '../../ui/widgets/form_controls.dart';
import 'widgets/auth_layout.dart';

/// Two-factor sign-in, step two (web MfaSignIn): the 6-digit code from the
/// authenticator app, or one of the recovery codes. The challenge from step
/// one expires after a few minutes; the server says so and sign-in starts over.
class MfaScreen extends StatefulWidget {
  const MfaScreen({super.key, required this.challenge});

  final String challenge;

  @override
  State<MfaScreen> createState() => _MfaScreenState();
}

class _MfaScreenState extends State<MfaScreen> {
  final _code = TextEditingController();
  bool _recovery = false;
  String? _error;
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;
  int _rejections = 0;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _reject(String? field, String? message) {
    HapticFeedback.mediumImpact();
    setState(() {
      _error = field;
      _formError = message;
      _phase = ButtonPhase.idle;
      _rejections++;
    });
  }

  Future<void> _submit() async {
    if (_phase != ButtonPhase.idle) return;
    final input = _code.text;
    final errors = _recovery ? validateMfa(recoveryCode: input) : validateMfa(code: input);
    if (errors.isNotEmpty) return _reject(errors.values.first, null);
    FocusScope.of(context).unfocus();
    setState(() {
      _phase = ButtonPhase.loading;
      _formError = null;
    });
    try {
      final session = await Repos.of(context).auth.completeMfa(challenge: widget.challenge, code: _recovery ? null : input, recoveryCode: _recovery ? input : null);
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(context.motion(const Duration(milliseconds: 380)));
      if (mounted) openSignedIn(context, session);
    } on AuthFailure catch (failure) {
      if (mounted) _reject(failure.fieldErrors.values.firstOrNull, failure.fieldErrors.isEmpty ? failure.message : null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      onBack: () => Navigator.of(context).maybePop(),
      title: context.t('التحقق بخطوتين'),
      subtitle: context.t(_recovery ? 'أدخل أحد رموز الاسترداد التي حفظتها عند تفعيل التحقق بخطوتين.' : 'أدخل الرمز المكوّن من 6 أرقام من تطبيق المصادقة.'),
      shake: _rejections,
      form: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_formError != null) ...[FormAlert(message: context.t(_formError!)), const SizedBox(height: 16)],
          MallyTextField(
            key: ValueKey(_recovery),
            label: context.t(_recovery ? 'رمز الاسترداد' : 'رمز التحقق'),
            controller: _code,
            icon: _recovery ? LucideIcons.keyRound : LucideIcons.shieldCheck,
            ltr: true,
            hint: _recovery ? 'XXXXX-XXXXX' : '123456',
            keyboardType: _recovery ? TextInputType.text : TextInputType.number,
            autofillHints: _recovery ? null : const [AutofillHints.oneTimeCode],
            textInputAction: TextInputAction.done,
            error: _error == null ? null : context.t(_error!),
            onChanged: (_) {
              if (_error != null || _formError != null) {
                setState(() {
                  _error = null;
                  _formError = null;
                });
              }
            },
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 20),
          PrimaryButton(label: context.t('تحقق ودخول'), phase: _phase, onPressed: _submit),
          const SizedBox(height: 6),
          Center(
            child: TextLink(
              label: context.t(_recovery ? 'استخدم رمز التطبيق' : 'استخدم رمز استرداد'),
              onTap: () => setState(() {
                _recovery = !_recovery;
                _code.clear();
                _error = null;
              }),
            ),
          ),
        ],
      ),
    );
  }
}
