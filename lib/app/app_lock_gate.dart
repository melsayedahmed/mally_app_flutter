import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n/strings.dart';
import '../core/security/app_lock.dart';
import '../core/theme/palette.dart';
import '../core/theme/tokens.dart';
import '../ui/widgets/form_controls.dart';

/// Covers every screen while [AppLock] is locked: the screens underneath stay
/// as they were (a form being filled keeps its text) but can't be seen, read aloud or touched.
class AppLockGate extends StatelessWidget {
  const AppLockGate({super.key, required this.lock, required this.onSignOut, required this.child});

  final AppLock lock;

  /// Signing out from the lock screen (the lock is turned off first).
  final Future<void> Function() onSignOut;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: lock.locked,
      child: child,
      builder: (context, covered, child) {
        final stack = Stack(
          children: [
            ExcludeSemantics(excluding: covered, child: IgnorePointer(ignoring: covered, child: child)),
            if (covered)
              Positioned.fill(child: LockScreen(lock: lock, onSignOut: onSignOut)),
          ],
        );
        return AppLockScope(lock: lock, child: stack);
      },
    );
  }
}

/// The app's [AppLock], reachable from every screen (the settings switch).
class AppLockScope extends InheritedWidget {
  const AppLockScope({super.key, required this.lock, required super.child});

  final AppLock lock;

  /// The lock of the app this screen is in ([AppLock.instance] outside one).
  static AppLock of(BuildContext context) => context.getInheritedWidgetOfExactType<AppLockScope>()?.lock ?? AppLock.instance;

  @override
  bool updateShouldNotify(AppLockScope oldWidget) => !identical(lock, oldWidget.lock);
}

/// «مالي مقفول»: asks for the fingerprint as soon as it shows, and again on «افتح».
class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.lock, required this.onSignOut});

  final AppLock lock;
  final Future<void> Function() onSignOut;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  bool _busy = false;
  bool _confirmSignOut = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() async {
    if (_busy || !mounted) return;
    setState(() => _busy = true);
    await widget.lock.unlock(title: context.t('افتح مالي'), subtitle: context.t('استخدم البصمة أو قفل الشاشة'));
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _signOut() async {
    if (!_confirmSignOut) {
      setState(() => _confirmSignOut = true);
      return;
    }
    await widget.onSignOut();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.isDark ? const Color(0xFF0D1013) : Colors.white,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
          child: Column(
            children: [
              const Spacer(flex: 3),
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(color: MallyColors.brand600.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: const Icon(LucideIcons.fingerprintPattern, size: 42, color: MallyColors.brand600),
              ),
              const SizedBox(height: 22),
              Semantics(header: true, child: Text(context.t('مالي مقفول'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.textStrong))),
              const SizedBox(height: 8),
              Text(context.t('افتحه بالبصمة أو بقفل شاشة الموبايل.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.5, color: p.textMuted)),
              const Spacer(flex: 4),
              PrimaryButton(label: context.t('افتح بالبصمة'), icon: LucideIcons.fingerprintPattern, phase: _busy ? ButtonPhase.loading : ButtonPhase.idle, onPressed: _busy ? null : _unlock),
              const SizedBox(height: 10),
              TextButton(
                onPressed: _busy ? null : _signOut,
                child: Text(
                  context.t(_confirmSignOut ? 'اضغط تاني لتسجيل الخروج (هتحتاج كلمة المرور)' : 'تسجيل الخروج'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700, color: _confirmSignOut ? p.expense : p.textMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
