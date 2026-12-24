import 'dart:convert';
import 'dart:typed_data';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../server_repo.dart';

// Account & security (web Settings → «الحساب»): profile, picture, password,
// two-step verification, the devices signed in, and the plan.

class AccountProfile {
  const AccountProfile({required this.id, required this.email, required this.phone, required this.fullName, required this.displayName, required this.createdAt, required this.passwordChangedAt, required this.emailVerified, required this.avatarVersion, required this.role});
  factory AccountProfile.fromJson(Json j) => AccountProfile(
        id: j.intOr('id'),
        email: j.text('email'),
        phone: j.str('phone'),
        fullName: j.str('fullName'),
        displayName: j.str('displayName'),
        createdAt: j.timeOrNull('createdAt'),
        passwordChangedAt: j.timeOrNull('passwordChangedAt'),
        emailVerified: j.flag('emailVerified'),
        avatarVersion: j['avatarVersion']?.toString(),
        role: j.text('role', 'user'),
      );
  final int id;
  final String email;
  final String? phone;
  final String? fullName;
  final String? displayName;
  final DateTime? createdAt;
  final DateTime? passwordChangedAt;
  final bool emailVerified;
  final String? avatarVersion;
  final String role;

  String get name => (displayName?.isNotEmpty ?? false) ? displayName! : ((fullName?.isNotEmpty ?? false) ? fullName! : email);
}

class SignedInSession {
  const SignedInSession({required this.id, required this.device, required this.location, required this.createdAt, required this.lastSeenAt, required this.current});
  factory SignedInSession.fromJson(Json j) => SignedInSession(id: j.intOr('id'), device: j.str('device'), location: j.str('location'), createdAt: j.time('createdAt'), lastSeenAt: j.time('lastSeenAt'), current: j.flag('current'));
  final int id;
  final String? device;
  final String? location;
  final DateTime createdAt;
  final DateTime lastSeenAt;
  final bool current;
}

class LinkedDevice {
  const LinkedDevice({required this.id, required this.name, required this.platform, required this.createdAt, required this.lastUsedAt});
  factory LinkedDevice.fromJson(Json j) => LinkedDevice(id: j.intOr('id'), name: j.text('name'), platform: j.text('platform'), createdAt: j.timeOrNull('createdAt'), lastUsedAt: j.timeOrNull('lastUsedAt'));
  final int id;
  final String name;
  final String platform;
  final DateTime? createdAt;
  final DateTime? lastUsedAt;
}

class MfaStatus {
  const MfaStatus({required this.enabled, required this.enabledAt, required this.recoveryCodesLeft, required this.required});
  factory MfaStatus.fromJson(Json j) => MfaStatus(enabled: j.flag('enabled'), enabledAt: j.timeOrNull('enabledAt'), recoveryCodesLeft: j.intOr('recoveryCodesLeft'), required: j.flag('required'));
  final bool enabled;
  final DateTime? enabledAt;
  final int recoveryCodesLeft;
  final bool required;
}

// ---------------------------------------------------------------- plan

const planLimitLabels = {
  'wallets': 'المحافظ',
  'transactionsPerMonth': 'العمليات في الشهر',
  'activeBudgets': 'الميزانيات النشطة',
  'associations': 'الجمعيات',
  'creditCards': 'بطاقات الائتمان',
  'metalRecords': 'سجلات الذهب والفضة',
  'aiPerDay': 'أسئلة المساعد في اليوم',
  'exportsPerMonth': 'التصدير في الشهر',
};
const paymentMethodLabels = {'instapay': 'إنستاباي', 'vodafone_cash': 'فودافون كاش', 'fawry': 'فوري', 'bank_transfer': 'تحويل بنكي'};
const billingPeriodLabels = {'monthly': 'شهري', 'annual': 'سنوي'};
const paymentStatusLabels = {'pending': 'قيد المراجعة', 'approved': 'تمت الموافقة', 'rejected': 'مرفوض', 'cancelled': 'ملغي'};

class PaymentMethodInfo {
  const PaymentMethodInfo({required this.method, required this.account, required this.instructions, required this.link});
  final String method;
  final String account;
  final String instructions;
  final String? link;
}

class PaymentRequest {
  const PaymentRequest({required this.id, required this.reference, required this.billingPeriod, required this.method, required this.amount, required this.status, required this.createdAt, required this.reason, required this.hasProof});
  factory PaymentRequest.fromJson(Json j) => PaymentRequest(
        id: j.intOr('id'),
        reference: j.text('reference'),
        billingPeriod: j.text('billingPeriod'),
        method: j.text('method'),
        amount: j.money('amount'),
        status: j.text('status'),
        createdAt: j.timeOrNull('createdAt'),
        reason: j.str('rejectionReason'),
        hasProof: j.flag('hasProof'),
      );
  final int id;
  final String reference;
  final String billingPeriod;
  final String method;
  final Money amount;
  final String status;
  final DateTime? createdAt;
  final String? reason;
  final bool hasProof;
}

class BillingOverview {
  const BillingOverview({required this.plan, required this.proUntil, required this.inGrace, required this.onTrial, required this.trialAvailable, required this.trialDays, required this.limits, required this.usage, required this.prices, required this.methods, required this.requests, required this.proFeatures});
  factory BillingOverview.fromJson(Json j) {
    final limits = j.objOr('limits');
    // The assistant is off on the service: the plan promises nothing about it.
    final pro = j['proLimits'] as Json?;
    final assistantOff = pro != null && pro['aiPerDay'] == null;
    final usage = j.objOr('usage');
    final prices = j.objOr('prices');
    return BillingOverview(
      plan: j.text('plan', 'free'),
      proUntil: j.dayOrNull('proUntil'),
      inGrace: j.flag('inGrace'),
      onTrial: j.flag('onTrial'),
      trialAvailable: j.flag('trialAvailable'),
      trialDays: j.intOr('trialDays'),
      limits: {
        for (final e in limits.entries)
          if (!(assistantOff && e.key == 'aiPerDay')) e.key: (e.value as num?)?.toInt(),
      },
      usage: {for (final e in usage.entries) e.key: (e.value as num?)?.toInt() ?? 0},
      prices: {for (final e in prices.entries) if (e.value != null) e.key: Money.parse('${e.value}')},
      methods: [for (final m in j.list('methods')) PaymentMethodInfo(method: m.text('method'), account: m.text('account'), instructions: m.text('instructions'), link: m.str('link'))],
      requests: [for (final r in j.list('requests')) PaymentRequest.fromJson(r)],
      proFeatures: j.strings('proFeatures'),
    );
  }
  final String plan;
  final DateTime? proUntil;
  final bool inGrace;
  final bool onTrial;
  final bool trialAvailable;
  final int trialDays;

  /// null = unlimited; 0 = only on Pro.
  final Map<String, int?> limits;
  final Map<String, int> usage;
  final Map<String, Money> prices;
  final List<PaymentMethodInfo> methods;
  final List<PaymentRequest> requests;
  final List<String> proFeatures;

  bool get isPro => plan == 'pro';
}

class BillingQuote {
  const BillingQuote({required this.listPrice, required this.discount, required this.fee, required this.payable, required this.coupon});
  factory BillingQuote.fromJson(Json j) => BillingQuote(
        listPrice: j.money('listPrice'),
        discount: j.money('discount'),
        fee: j.money('feeAmount'),
        payable: j.money('amount'),
        coupon: j.str('couponCode'),
      );
  final Money listPrice;
  final Money discount;
  final Money fee;
  final Money payable;
  final String? coupon;
}

class AccountRepository extends ServerRepo {
  const AccountRepository(super.api);

  Future<AccountProfile> profile() async => AccountProfile.fromJson(await fetchObj('/account'));

  Future<AccountProfile> updateName({required String? fullName, required String? displayName}) async =>
      AccountProfile.fromJson(await patch('/account/name', {'fullName': fullName ?? '', 'displayName': displayName ?? ''}) as Json);

  Future<AccountProfile> updatePhone({required String phone, required String currentPassword}) async => AccountProfile.fromJson(await patch('/account', {'phone': phone, 'currentPassword': currentPassword}) as Json);

  /// The picture's bytes (null when there is none).
  Future<Uint8List?> avatar() async {
    try {
      return (await download('/account/avatar')).bytes;
    } catch (_) {
      return null;
    }
  }

  Future<AccountProfile> setAvatar(Uint8List jpeg, {String type = 'image/jpeg'}) async => AccountProfile.fromJson(await put('/account/avatar', {'type': type, 'data': base64Encode(jpeg)}) as Json);

  Future<AccountProfile> removeAvatar() async => AccountProfile.fromJson(await delete('/account/avatar') as Json);

  Future<void> changePassword({required String current, required String password, required String confirm}) => post('/account/change-password', {'currentPassword': current, 'password': password, 'confirmPassword': confirm});

  Future<void> sendEmailVerification() => post('/account/email-verification');

  /// Deletes the account and everything in it, permanently (`POST /api/account/delete`). The server's
  /// confirmation word is always the Arabic «حذف حسابي»; the screen asks for it in the app's language.
  Future<void> deleteAccount({required String password}) => post('/account/delete', {'password': password, 'confirmation': 'حذف حسابي'});

  Future<List<SignedInSession>> sessions() async => [for (final s in await fetchList('/account/sessions')) SignedInSession.fromJson(s)];

  /// Returns true when the session ended was this phone's own.
  Future<bool> revokeSession(int id) async => ((await delete('/account/sessions/$id')) as Json?)?['signedOut'] == true;

  Future<int> revokeOtherSessions() async => ((await post('/account/sessions/revoke-others')) as Json?)?.intOr('revoked') ?? 0;

  Future<List<LinkedDevice>> devices() async => [for (final d in await fetchList('/account/devices')) LinkedDevice.fromJson(d)];

  Future<void> unlinkDevice(int id) => delete('/account/devices/$id');

  Future<MfaStatus> mfa() async => MfaStatus.fromJson(await fetchObj('/account/mfa'));

  /// Step 1: the password again → the secret for the authenticator app.
  Future<({String secret, String uri})> mfaSetup(String password) async {
    final j = await post('/account/mfa/setup', {'password': password}) as Json;
    return (secret: j.text('secret'), uri: j.text('otpauthUri'));
  }

  /// Step 2: the first code → the recovery codes (shown once).
  Future<List<String>> mfaEnable(String code) async => ((await post('/account/mfa/enable', {'code': code})) as Json).strings('recoveryCodes');

  Future<void> mfaDisable({required String password, String? code, String? recoveryCode}) => post('/account/mfa/disable', {'password': password, 'code': ?code, 'recoveryCode': ?recoveryCode});

  Future<List<String>> mfaNewRecoveryCodes({required String password, String? code, String? recoveryCode}) async =>
      ((await post('/account/mfa/recovery-codes', {'password': password, 'code': ?code, 'recoveryCode': ?recoveryCode})) as Json).strings('recoveryCodes');

  Future<BillingOverview> billing() async => BillingOverview.fromJson(await fetchObj('/billing'));

  Future<BillingQuote> quote(String period, {String? coupon}) async => BillingQuote.fromJson(await post('/billing/quote', {'billingPeriod': period, 'couponCode': coupon}) as Json);

  Future<void> startTrial() => post('/billing/trial');

  Future<void> submitPayment({required String period, required String method, String? coupon, String? payerReference, ({String type, Uint8List bytes})? proof}) => post('/billing/requests', {
        'billingPeriod': period,
        'method': method,
        'couponCode': coupon,
        'payerReference': payerReference,
        'requestId': ApiClient.requestId(),
        'proof': proof == null ? null : {'type': proof.type, 'data': base64Encode(proof.bytes)},
      });

  Future<void> cancelPayment(int id) => post('/billing/requests/$id/cancel');
}
