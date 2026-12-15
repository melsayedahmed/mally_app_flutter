import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n/strings.dart';
import '../core/motion/motion.dart';
import '../core/theme/palette.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/security/app_lock.dart';
import '../core/settings/app_settings.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/tokens.dart';
import '../data/auth/auth_repository.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/mfa_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/auth/start_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import 'app_lock_gate.dart';
import 'app_shell.dart';
import 'modules.dart';
import 'repositories.dart';
import '../core/api/api_client.dart';
import 'routes.dart';

/// The app: Arabic RTL first (English LTR available), the phone's light/dark,
/// Cairo everywhere. Data comes through [AppRepositories] — the server or the
/// demo, never mixed — reachable from any screen with [Repos.of].
class MallyApp extends StatefulWidget {
  const MallyApp({super.key, required this.repositories, this.lock});

  final AppRepositories repositories;

  /// «قفل التطبيق» (tests pass their own; the app uses [AppLock.instance]).
  final AppLock? lock;

  @override
  State<MallyApp> createState() => _MallyAppState();
}

class _MallyAppState extends State<MallyApp> {
  final _settings = AppSettings();
  final _navigator = GlobalKey<NavigatorState>();
  late final AppLock _lock = widget.lock ?? AppLock.instance;
  late final _lockObserver = AppLockObserver(_lock);
  static final _light = AppTheme.light();
  static final _dark = AppTheme.dark();

  @override
  void initState() {
    super.initState();
    registerModules();
    widget.repositories.api?.sessionExpired.addListener(_onSessionExpired);
    WidgetsBinding.instance.addObserver(_lockObserver);
    _lock.load();
  }

  @override
  void dispose() {
    widget.repositories.api?.sessionExpired.removeListener(_onSessionExpired);
    WidgetsBinding.instance.removeObserver(_lockObserver);
    _settings.dispose();
    super.dispose();
  }

  /// The server no longer knows the session (expired, revoked from another device): back to sign-in, saying why.
  void _onSessionExpired() {
    _navigator.currentState?.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false, arguments: const LoginNotice('انتهت جلستك. سجّل الدخول مرة أخرى.'));
  }

  /// Signing out from the lock screen: the lock goes off with the session (the next sign-in needs the password).
  Future<void> _signOutFromLock() async {
    await _lock.turnOff();
    try {
      await widget.repositories.auth.signOut();
    } catch (_) {
      // Signed out on this phone even when the server can't be reached.
    }
    _navigator.currentState?.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  Route<void> _route(RouteSettings route) {
    Widget page;
    switch (route.name) {
      case AppRoutes.start:
        page = const StartScreen();
      case AppRoutes.dashboard:
        page = AppShell(session: route.arguments as AuthSession?);
      case AppRoutes.onboarding:
        page = OnboardingScreen(session: route.arguments as AuthSession?);
      case AppRoutes.register:
        page = const RegisterScreen();
      case AppRoutes.forgotPassword:
        page = ForgotPasswordScreen(email: route.arguments as String?);
      case AppRoutes.mfa:
        page = MfaScreen(challenge: route.arguments! as String);
      default:
        page = LoginScreen(notice: route.arguments is LoginNotice ? route.arguments! as LoginNotice : null);
    }
    return MaterialPageRoute<void>(settings: route, builder: (_) => page);
  }

  @override
  Widget build(BuildContext context) {
    return Repos(
      repositories: widget.repositories,
      child: SettingsScope(
        settings: _settings,
        // Only language and theme rebuild the app; privacy repaints amounts alone.
        child: ListenableBuilder(
          listenable: _settings.appearance,
          builder: (context, _) => MaterialApp(
            title: 'Mally',
            navigatorKey: _navigator,
            debugShowCheckedModeBanner: false,
            locale: _settings.locale.value,
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: _light,
            darkTheme: _dark,
            themeMode: _settings.themeMode.value,
            themeAnimationDuration: Motion.slow,
            themeAnimationCurve: Motion.easeOutSoft,
            // System bars follow the theme: transparent status bar, its icons light on dark and dark on light.
            builder: (context, child) {
              final dark = Theme.of(context).brightness == Brightness.dark;
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
                  statusBarColor: Colors.transparent,
                  systemNavigationBarColor: dark ? const Color(0xFF0D1013) : Colors.white,
                  systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
                  systemNavigationBarDividerColor: dark ? MallyColors.slate900 : MallyColors.slate200,
                ),
                child: AppLockGate(
                  lock: _lock,
                  onSignOut: _signOutFromLock,
                  child: OfflineFrame(api: widget.repositories.api, changes: widget.repositories.changes, child: child!),
                ),
              );
            },
            initialRoute: AppRoutes.start,
            onGenerateRoute: _route,
          ),
        ),
      ),
    );
  }
}

/// The app's repositories, reachable from any widget without subscribing (they never change).
class Repos extends InheritedWidget {
  const Repos({super.key, required this.repositories, required super.child});

  final AppRepositories repositories;

  static AppRepositories of(BuildContext context) => context.getInheritedWidgetOfExactType<Repos>()!.repositories;

  @override
  bool updateShouldNotify(Repos oldWidget) => !identical(repositories, oldWidget.repositories);
}

/// Why the sign-in screen is shown (e.g. the session expired).
class LoginNotice {
  const LoginNotice(this.message);

  /// Arabic key for `context.t`.
  final String message;
}

/// Where a signed-in account goes: the first-run wizard until it is complete, else the app.
void openSignedIn(BuildContext context, AuthSession session) {
  Navigator.of(context).pushNamedAndRemoveUntil(session.onboardingCompleted ? AppRoutes.dashboard : AppRoutes.onboarding, (_) => false, arguments: session);
}

/// Every screen, with a strip on top while the server cannot be reached and saved copies are shown:
/// when they were saved, that they are read-only, and a retry (screens reload; online again clears the strip).
class OfflineFrame extends StatelessWidget {
  const OfflineFrame({super.key, required this.api, required this.changes, required this.child});

  final ApiClient? api;
  final ValueNotifier<int> changes;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final since = api?.offlineSince;
    if (since == null) return child;
    return ValueListenableBuilder<DateTime?>(
      valueListenable: since,
      child: child,
      builder: (context, at, child) {
        if (at == null) return child!;
        final p = context.palette;
        final top = MediaQuery.paddingOf(context).top;
        final time = '${context.shortDate(at)} ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
        return Column(
          children: [
            Material(
              color: p.isDark ? const Color(0xFF3B2F12) : const Color(0xFFFEF3C7),
              child: Padding(
                padding: EdgeInsets.fromLTRB(14, top + 6, 6, 6),
                child: Row(
                  children: [
                    Icon(LucideIcons.cloudOff, size: 16, color: p.isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.t('غير متصل — بيانات محفوظة من {0}، للقراءة فقط', [time]),
                        style: TextStyle(fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w700, color: p.isDark ? const Color(0xFFFDE68A) : const Color(0xFF78350F)),
                      ),
                    ),
                    TextButton(onPressed: () => changes.value++, child: Text(context.t('إعادة المحاولة'))),
                  ],
                ),
              ),
            ),
            Expanded(
              child: MediaQuery.removePadding(context: context, removeTop: true, child: child!),
            ),
          ],
        );
      },
    );
  }
}
