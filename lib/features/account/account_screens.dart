import 'dart:typed_data';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/routes.dart';
import '../../core/files/file_actions.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/account/account_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../parity/parity_kit.dart';
import '../planning/common.dart';
import '../wealth/kit.dart';
import 'mfa_screens.dart';
import 'plan_screen.dart';

/// «الحساب والأمان» (web Settings → الحساب): who you are (name, phone, email,
/// picture), how you sign in (password, two-step verification) and where
/// you are signed in. Every change is the server's own endpoint; the password
/// is asked again where the web asks it.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.account;
    return PlanningScaffold(
      title: context.t('الحساب والأمان'),
      body: ServerView<AccountProfile>(
        load: repo.profile,
        builder: (context, a, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
          _Header(a: a),
          MenuSection(title: context.t('بيانات الحساب'), rows: [
            NavRow(icon: LucideIcons.userRound, label: context.t('الاسم'), value: a.fullName ?? context.t('لم يُضف بعد'), hint: a.displayName == null ? null : context.t('اسم العرض: {0}', [a.displayName!]), onTap: () => openForm(context, NameFormScreen(profile: a))),
            NavRow(icon: LucideIcons.smartphone, label: context.t('رقم الموبايل'), value: a.phone ?? context.t('لم يُضف بعد'), onTap: () => openForm(context, PhoneFormScreen(current: a.phone))),
            NavRow(
              icon: LucideIcons.mail,
              label: context.t('البريد الإلكتروني'),
              hint: a.email,
              value: context.t(a.emailVerified ? 'مؤكَّد' : 'غير مؤكَّد'),
              onTap: a.emailVerified ? null : () => runAction(context, repo.sendEmailVerification, 'أرسلنا رابط التأكيد إلى بريدك'),
            ),
            if (a.createdAt != null) NavRow(icon: LucideIcons.calendar, label: context.t('تاريخ إنشاء الحساب'), value: context.longDate(a.createdAt!)),
          ]),
          MenuSection(title: context.t('الأمان'), rows: [
            NavRow(icon: LucideIcons.keyRound, label: context.t('تغيير كلمة المرور'), hint: a.passwordChangedAt == null ? null : context.t('آخر تغيير لكلمة المرور: {0}', [context.longDate(a.passwordChangedAt!)]), onTap: () => openForm(context, const PasswordFormScreen())),
            NavRow(icon: LucideIcons.shieldCheck, label: context.t('التحقق بخطوتين'), hint: context.t('رمز من تطبيق المصادقة على هاتفك مع كلمة المرور عند كل تسجيل دخول'), onTap: () => pushPage(context, const MfaScreen())),
            NavRow(icon: LucideIcons.monitorSmartphone, label: context.t('الأجهزة المسجّلة'), hint: context.t('كل جهاز دخلت منه إلى حسابك ولم تسجّل خروجه'), onTap: () => pushPage(context, const SessionsScreen())),
          ]),
          MenuSection(title: context.t('منطقة الخطر'), rows: [
            NavRow(icon: LucideIcons.trash2, label: context.t('حذف الحساب نهائياً'), hint: context.t('حذف نهائي للحساب وكل بياناته المالية — لا يمكن التراجع عنه'), danger: true, onTap: () => openForm(context, const DeleteAccountScreen())),
          ]),
          MenuSection(title: context.t('الاشتراك'), rows: [
            NavRow(icon: LucideIcons.crown, label: context.t('الاشتراك والخطة'), hint: context.t('خطتك وحدودها وطلبات الاشتراك'), onTap: () => pushPage(context, const PlanScreen())),
          ]),
          const SizedBox(height: 10),
          FootNote(context.t('بياناتك المالية خاصة بهذا الحساب وحده')),
        ]),
      ),
    );
  }
}

/// The picture (or the initial), the name and email; change or remove the picture.
class _Header extends StatefulWidget {
  const _Header({required this.a});

  final AccountProfile a;

  @override
  State<_Header> createState() => _HeaderState();
}

class _HeaderState extends State<_Header> {
  Uint8List? _photo;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(_Header old) {
    super.didUpdateWidget(old);
    if (old.a.avatarVersion != widget.a.avatarVersion) _load();
  }

  Future<void> _load() async {
    if (widget.a.avatarVersion == null) {
      if (mounted) setState(() => _photo = null);
      return;
    }
    final bytes = await Repos.of(context).parity.account.avatar();
    if (mounted) setState(() => _photo = bytes);
  }

  Future<void> _change() async {
    final repos = Repos.of(context);
    final PickedFile? file;
    try {
      // Square-ish, small: the server keeps 256 KB at most (MAX_AVATAR_BYTES).
      file = await FileActions.instance.pick(types: const ['image/png', 'image/jpeg', 'image/webp'], maxSide: 512, maxBytes: 240 * 1024);
    } on FileActionFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
      return;
    }
    if (file == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await repos.parity.account.setAvatar(file.bytes);
      repos.changed();
      if (mounted) showDone(context, context.t('تم حفظ الصورة الشخصية'));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    final repo = Repos.of(context).parity.account;
    if (!await confirmAction(context, title: context.t('حذف الصورة الشخصية'), message: context.t('تعود صورتك إلى الحرف الأول من اسمك.'), confirmLabel: context.t('حذف'))) return;
    if (mounted) await runAction(context, repo.removeAvatar, 'تم حذف الصورة الشخصية');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final a = widget.a;
    return GlassSurface(
      padding: const EdgeInsets.all(16),
      child: Row(children: [
        Semantics(
          label: context.t('الصورة الشخصية'),
          image: true,
          child: Container(
            width: 64,
            height: 64,
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.brandSoft, shape: BoxShape.circle),
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                : _photo != null
                    ? Image.memory(_photo!, width: 64, height: 64, fit: BoxFit.cover, gaplessPlayback: true)
                    : Text(a.name.characters.first.toUpperCase(), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: p.brandText)),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.name, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: p.textStrong)),
            Text(a.email, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12.5, color: p.textMuted)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, children: [
              TextButton.icon(onPressed: _busy ? null : _change, icon: const Icon(LucideIcons.camera, size: 16), label: Text(context.t(a.avatarVersion == null ? 'رفع صورة' : 'تغيير الصورة'))),
              if (a.avatarVersion != null) TextButton(onPressed: _busy ? null : _remove, child: Text(context.t('حذف'), style: TextStyle(color: p.expense))),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class NameFormScreen extends StatefulWidget {
  const NameFormScreen({super.key, required this.profile});

  final AccountProfile profile;

  @override
  State<NameFormScreen> createState() => _NameFormScreenState();
}

class _NameFormScreenState extends State<NameFormScreen> with FormStateKit {
  late final _full = TextEditingController(text: widget.profile.fullName ?? '');
  late final _display = TextEditingController(text: widget.profile.displayName ?? '');

  @override
  void dispose() {
    _full.dispose();
    _display.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('الاسم'),
        saveLabel: context.t('حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () => submit(() => Repos.of(context).parity.account.updateName(fullName: _full.text.trim(), displayName: _display.text.trim()), 'تم تحديث الاسم'),
        children: [
          MallyTextField(label: context.t('الاسم الكامل'), controller: _full, maxLength: 100, error: err('fullName'), onChanged: (_) => touch()),
          FormSection(child: MallyTextField(label: context.t('اسم العرض'), controller: _display, maxLength: 40, error: err('displayName'), hint: context.t('يظهر في التطبيق، وفي لوحة المتصدرين إن اخترت إظهار اسمك.'), onChanged: (_) => touch())),
        ],
      );
}

class PhoneFormScreen extends StatefulWidget {
  const PhoneFormScreen({super.key, required this.current});

  final String? current;

  @override
  State<PhoneFormScreen> createState() => _PhoneFormScreenState();
}

class _PhoneFormScreenState extends State<PhoneFormScreen> with FormStateKit {
  late final _phone = TextEditingController(text: widget.current ?? '');
  final _password = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('رقم الموبايل'),
        saveLabel: context.t('حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (_phone.text.trim().isEmpty) 'phone': 'هذا الحقل مطلوب', if (_password.text.isEmpty) 'currentPassword': 'هذا الحقل مطلوب'})) return;
          submit(() => Repos.of(context).parity.account.updatePhone(phone: _phone.text.trim(), currentPassword: _password.text), 'تم تحديث رقم الموبايل');
        },
        children: [
          MallyTextField(label: context.t('رقم الموبايل الجديد'), controller: _phone, ltr: true, keyboardType: TextInputType.phone, error: err('phone'), onChanged: (_) => touch()),
          FormSection(child: MallyTextField(label: context.t('كلمة المرور الحالية'), controller: _password, password: true, error: err('currentPassword'), hint: context.t('تغيير الرقم يحتاج كلمة المرور الحالية'), onChanged: (_) => touch())),
        ],
      );
}

class PasswordFormScreen extends StatefulWidget {
  const PasswordFormScreen({super.key});

  @override
  State<PasswordFormScreen> createState() => _PasswordFormScreenState();
}

class _PasswordFormScreenState extends State<PasswordFormScreen> with FormStateKit {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('تغيير كلمة المرور'),
        saveLabel: context.t('تغيير كلمة المرور'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({
            if (_current.text.isEmpty) 'currentPassword': 'هذا الحقل مطلوب',
            if (_new.text.isEmpty) 'password': 'هذا الحقل مطلوب',
            if (_confirm.text != _new.text) 'confirmPassword': 'كلمتا المرور غير متطابقتين',
          })) {
            return;
          }
          submit(() => Repos.of(context).parity.account.changePassword(current: _current.text, password: _new.text, confirm: _confirm.text), 'تم تغيير كلمة المرور بنجاح، وتم تسجيل الخروج من الأجهزة الأخرى. ستظل مسجلاً على هذا الجهاز.');
        },
        children: [
          MallyTextField(label: context.t('كلمة المرور الحالية'), controller: _current, password: true, autofillHints: const [AutofillHints.password], error: err('currentPassword'), onChanged: (_) => touch()),
          FormSection(child: MallyTextField(label: context.t('كلمة المرور الجديدة'), controller: _new, password: true, autofillHints: const [AutofillHints.newPassword], error: err('password'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('تأكيد كلمة المرور الجديدة'), controller: _confirm, password: true, error: err('confirmPassword'), onChanged: (_) => touch())),
          FormSection(child: InfoCard(text: context.t('سيتم تسجيل الخروج من كل الأجهزة الأخرى'), icon: LucideIcons.logOut)),
        ],
      );
}

/// «حذف الحساب نهائياً» (web Settings → الحساب → حذف الحساب): the current password and the
/// confirmation word typed out, then a last confirmation; the server deletes the account and all
/// of its data, and the phone forgets the session, the offline copy and the notifications.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> with FormStateKit {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final word = context.t('حذف حسابي');
    if (invalid({
      if (_password.text.isEmpty) 'password': 'هذا الحقل مطلوب',
      if (_confirmation.text.trim() != word) 'confirmation': context.t('اكتب «{0}» للتأكيد', [word]),
    })) {
      return;
    }
    if (!await confirmAction(context, title: context.t('حذف الحساب نهائياً'), message: context.t('هيتحذف حسابك وكل بياناته من الخادم نهائياً. متأكد؟'), confirmLabel: context.t('حذف نهائي'))) return;
    if (!mounted) return;
    final repos = Repos.of(context);
    final navigator = Navigator.of(context);
    setState(() => phase = ButtonPhase.loading);
    try {
      await repos.parity.account.deleteAccount(password: _password.text);
    } on WriteFailure catch (e) {
      if (!mounted) return;
      setState(() {
        phase = ButtonPhase.idle;
        errors = e.fields;
        formError = e.fields.isEmpty ? e.message : null;
      });
      return;
    }
    // The account is gone: this phone forgets it (session, offline copy, notifications).
    await repos.auth.signOut();
    navigator.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false, arguments: const LoginNotice('تم حذف حسابك وكل بياناته نهائياً.'));
  }

  @override
  Widget build(BuildContext context) => FormPage(
    title: context.t('حذف الحساب نهائياً'),
    saveLabel: context.t('حذف حسابي نهائياً'),
    danger: true,
    phase: phase,
    dirty: dirty,
    formError: formError == null ? null : context.t(formError!),
    onSave: _delete,
    children: [
      InfoCard(
        icon: LucideIcons.triangleAlert,
        text: context.t(
          'سيتم حذف حسابك وكل ما سجلته: الدخل والمصروفات والمحافظ والتحويلات والقروض والجمعيات والذهب والفضة والشهادات والتقارير والتقدم. ننصحك بتصدير نسخة من بياناتك أولاً من صفحة الاستيراد والتصدير.',
        ),
      ),
      FormSection(
        child: MallyTextField(
          label: context.t('كلمة المرور الحالية'),
          controller: _password,
          password: true,
          autofillHints: const [AutofillHints.password],
          error: err('password'),
          onChanged: (_) => touch(),
        ),
      ),
      FormSection(
        child: MallyTextField(label: context.t('اكتب «{0}» للتأكيد', [context.t('حذف حسابي')]), controller: _confirmation, error: err('confirmation'), onChanged: (_) => touch()),
      ),
    ],
  );
}

/// «الأجهزة المسجّلة»: every session still signed in (this phone first) — end one,
/// or all the others — and the phones linked to the home-screen widget.
class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key});

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  /// The other sessions shown before «عرض الكل» (a long history stays one tap away).
  static const _shown = 10;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.account;
    return PlanningScaffold(
      title: context.t('الأجهزة المسجّلة'),
      body: ServerView<(List<SignedInSession>, List<LinkedDevice>)>(
        load: () async => (await repo.sessions(), await repo.devices()),
        builder: (context, data, _) {
          final (sessions, devices) = data;
          final others = sessions.where((s) => !s.current).toList();
          final p = context.palette;
          String deviceName(SignedInSession s) => s.device ?? context.t('جهاز غير معروف');
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
            MenuSection(
              title: context.t('الجلسات'),
              footer: context.t('كل جهاز دخلت منه إلى حسابك ولم تسجّل خروجه'),
              rows: [
                for (final s in [...sessions.where((s) => s.current), ...(_all ? others : others.take(_shown))])
                  NavRow(
                    icon: s.current ? LucideIcons.smartphone : LucideIcons.monitorSmartphone,
                    label: s.current ? context.t('هذا الجهاز') : deviceName(s),
                    hint: [if (s.location != null) s.location!, context.t('آخر استخدام {0}', [sinceLabel(context, s.lastSeenAt)])].join(' · '),
                    trailing: s.current
                        ? null
                        : TextButton(
                            onPressed: () async {
                              if (!await confirmAction(context, title: context.t('تسجيل الخروج من {0}', [deviceName(s)]), message: context.t('سيحتاج هذا الجهاز إلى تسجيل الدخول مرة أخرى.'), confirmLabel: context.t('خروج'))) return;
                              if (context.mounted) await runAction(context, () => repo.revokeSession(s.id), 'تم تسجيل الخروج من الجهاز');
                            },
                            child: Text(context.t('خروج'), style: TextStyle(color: p.expense)),
                          ),
                  ),
              ],
            ),
            if (!_all && others.length > _shown)
              TextButton(onPressed: () => setState(() => _all = true), child: Text(context.t('عرض الكل ({0})', [others.length]))),
            if (others.isNotEmpty) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(LucideIcons.logOut, size: 17),
                label: Text(context.t('تسجيل الخروج من كل الأجهزة الأخرى')),
                onPressed: () async {
                  if (!await confirmAction(context, title: context.t('تسجيل الخروج من كل الأجهزة الأخرى'), message: context.t('ستظل مسجلاً على هذا الجهاز فقط.'), confirmLabel: context.t('خروج'))) return;
                  if (context.mounted) await runAction(context, repo.revokeOtherSessions, 'سيتم تسجيل الخروج من كل الأجهزة الأخرى');
                },
              ),
            ] else
              Padding(padding: const EdgeInsets.all(8), child: Text(context.t('لا توجد أجهزة أخرى'), textAlign: TextAlign.center, style: TextStyle(color: p.textMuted))),
            MenuSection(
              title: context.t('أجهزة الويدجت المرتبطة'),
              footer: context.t('الهواتف المرتبطة بويدجت الإضافة السريعة على الشاشة الرئيسية.'),
              rows: devices.isEmpty
                  ? [NavRow(icon: LucideIcons.layoutGrid, label: context.t('لا توجد أجهزة مرتبطة'))]
                  : [
                      for (final d in devices)
                        NavRow(
                          icon: LucideIcons.layoutGrid,
                          label: d.name,
                          hint: d.lastUsedAt == null ? null : context.t('آخر استخدام {0}', [sinceLabel(context, d.lastUsedAt!)]),
                          trailing: TextButton(
                            onPressed: () async {
                              if (!await confirmAction(context, title: context.t('إلغاء ربط الجهاز'), message: context.t('يتوقف الويدجت على هذا الجهاز عن الإضافة لحسابك.'), confirmLabel: context.t('إلغاء الربط'))) return;
                              if (context.mounted) await runAction(context, () => repo.unlinkDevice(d.id), 'تم إلغاء ربط الجهاز');
                            },
                            child: Text(context.t('إلغاء الربط'), style: TextStyle(color: p.expense)),
                          ),
                        ),
                    ],
            ),
          ]);
        },
      ),
    );
  }
}

/// After the server ends this phone's own session: back to sign-in.
void backToSignIn(BuildContext context) => Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
