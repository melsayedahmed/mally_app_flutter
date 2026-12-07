import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';

// Shared pieces of the screens that were web-only (categories, tags, exchange
// rates, AI clients, savings clouds, corporate actions…).

/// Opens a full-screen form and confirms what it saved.
Future<void> openExtraForm(BuildContext context, Widget form) async {
  ScaffoldMessenger.of(context).hideCurrentSnackBar(); // never over the form's save button
  final done = await Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => form));
  if (done != null && context.mounted) showDone(context, done);
}

/// The save state of a form: its button phase, field errors from the server, and whether anything was typed.
mixin FormSaving<T extends StatefulWidget> on State<T> {
  ButtonPhase phase = ButtonPhase.idle;
  Map<String, String> errors = const {};
  String? formError;
  bool dirty = false;

  void touch() => setState(() {
        dirty = true;
        errors = const {};
        formError = null;
      });

  /// A field's error, translated.
  String? err(String key) => errors[key] == null ? null : context.t(errors[key]!);

  /// The form's own message, translated.
  String? get formMessage => formError == null ? null : context.t(formError!);

  /// Checks [local] errors first, then runs [call]; on success refreshes every screen and closes with [done].
  Future<void> submit(Future<void> Function() call, String done, {Map<String, String> local = const {}}) async {
    if (phase != ButtonPhase.idle) return;
    if (local.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => errors = local);
    }
    setState(() => phase = ButtonPhase.loading);
    final repos = Repos.of(context);
    final message = context.t(done);
    try {
      await call();
      repos.changed();
      if (!mounted) return;
      setState(() => phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (mounted) Navigator.of(context).pop(message);
    } on WriteFailure catch (e) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        phase = ButtonPhase.idle;
        errors = e.fields;
        formError = e.fields.isEmpty ? e.message : null;
      });
    }
  }
}

/// An amount typed in a form: '' when empty, else the normalized figure ("1200.5" → "1200.50").
String amountText(String typed) {
  final t = typed.trim().replaceAll(',', '');
  if (t.isEmpty) return '';
  try {
    return Money.parse(t).toFixed2();
  } catch (_) {
    return t;
  }
}

extension on Money {
  String toFixed2() {
    final s = toString();
    final i = s.indexOf('.');
    if (i < 0) return '$s.00';
    final decimals = s.substring(i + 1);
    return decimals.length >= 2 ? s : '$s${'0' * (2 - decimals.length)}';
  }
}

/// A server date ("2026-12-07") as a local day; null when absent or malformed.
DateTime? dayOf(Object? v) {
  if (v is! String || v.length < 10) return null;
  return DateTime.tryParse(v.substring(0, 10));
}

/// A "#0f766e" colour.
Color hexColor(String? hex, {Color fallback = const Color(0xFF64748B)}) {
  final h = (hex ?? '').replaceFirst('#', '');
  if (h.length != 6) return fallback;
  final v = int.tryParse(h, radix: 16);
  return v == null ? fallback : Color(0xFF000000 | v);
}
