import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/routes.dart';
import '../../core/i18n/strings.dart';
import '../../data/auth/auth_repository.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/states.dart';
import 'widgets/auth_layout.dart';

/// The first screen: is someone signed in on this phone? (`GET /api/auth/session`
/// with the saved session.) Yes → the app (or the first-run wizard); no → sign-in.
/// The server unreachable → say so, with a retry — never a silent sign-out.
class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _restore());
  }

  Future<void> _restore() async {
    setState(() => _error = null);
    try {
      final session = await Repos.of(context).auth.restore();
      if (!mounted) return;
      if (session == null) {
        Navigator.of(context).pushReplacementNamed(AppRoutes.login);
      } else {
        openSignedIn(context, session);
      }
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message ?? 'حدث خطأ غير متوقع');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AmbientBackground(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BrandMark(),
                  const SizedBox(height: 28),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    child: _error == null
                        ? SizedBox.square(key: const ValueKey('wait'), dimension: 26, child: Semantics(label: context.t('جارٍ التحميل'), child: const CircularProgressIndicator(strokeWidth: 2.6)))
                        : StateMessage(
                            key: const ValueKey('error'),
                            icon: LucideIcons.cloudOff,
                            tone: StateTone.error,
                            title: context.t('تعذر الاتصال بالخادم'),
                            description: context.t(_error!),
                            actionLabel: context.t('إعادة المحاولة'),
                            onAction: _restore,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
