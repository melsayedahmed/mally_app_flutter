import 'package:material_ui/material_ui.dart';

/// Device preferences: Arabic (RTL) first, the phone's own light/dark setting,
/// amounts shown. Each preference is its own [ValueNotifier], so a change
/// rebuilds only what shows it — toggling privacy repaints the amounts, not
/// the app. Kept in memory for now; persistence comes with the storage layer.
class AppSettings {
  final locale = ValueNotifier<Locale>(const Locale('ar'));
  final themeMode = ValueNotifier<ThemeMode>(ThemeMode.system);
  final amountsHidden = ValueNotifier<bool>(false);

  /// What the MaterialApp itself depends on.
  late final Listenable appearance = Listenable.merge([locale, themeMode]);

  void toggleLanguage() => locale.value = locale.value.languageCode == 'en' ? const Locale('ar') : const Locale('en');

  /// Switches away from what is showing now (which, under [ThemeMode.system], the phone decided).
  void toggleTheme(Brightness showing) => themeMode.value = showing == Brightness.dark ? ThemeMode.light : ThemeMode.dark;

  void toggleAmounts() => amountsHidden.value = !amountsHidden.value;

  void dispose() {
    locale.dispose();
    themeMode.dispose();
    amountsHidden.dispose();
  }
}

/// Makes [AppSettings] reachable from any widget without subscribing to it:
/// widgets listen to the one notifier they show (ValueListenableBuilder).
class SettingsScope extends InheritedWidget {
  const SettingsScope({super.key, required this.settings, required super.child});

  final AppSettings settings;

  static AppSettings of(BuildContext context) => context.getInheritedWidgetOfExactType<SettingsScope>()!.settings;

  @override
  bool updateShouldNotify(SettingsScope oldWidget) => !identical(settings, oldWidget.settings);
}
