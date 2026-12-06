/// Route names mirror the web app's paths so deep links can map one to one.
abstract final class AppRoutes {
  static const start = '/';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const mfa = '/login/mfa';
  static const onboarding = '/onboarding';
  static const dashboard = '/app';
}
