import '../../core/api/api_client.dart';
import '../../core/api/json.dart';

/// The first-run wizard's state, kept by the server (`/api/onboarding`) so it
/// resumes on any device: 1 welcome · 2 profile · 3 tracking · 4 starting
/// position · 5 notifications · 6 done.
class OnboardingState {
  const OnboardingState({required this.step, required this.completed, this.fullName, this.displayName, this.country = 'EG', this.tracking = const [], this.initialPositionSaved = false, this.initialPositionSkipped = false});

  factory OnboardingState.fromJson(Json j) {
    final profile = j['profile'] as Json? ?? const {};
    return OnboardingState(
      step: j['step'] as int? ?? 1,
      completed: j['completed'] as bool? ?? false,
      fullName: profile.str('fullName'),
      displayName: profile.str('displayName'),
      country: profile.str('country') ?? 'EG',
      tracking: [for (final t in (j['tracking'] as List? ?? const [])) t as String],
      initialPositionSaved: j['initialPositionSaved'] as bool? ?? false,
      initialPositionSkipped: j['initialPositionSkipped'] as bool? ?? false,
    );
  }

  final int step;
  final bool completed;
  final String? fullName;
  final String? displayName;
  final String country;

  /// cash · income_expenses · gold · certificates · investments · associations
  final List<String> tracking;
  final bool initialPositionSaved;
  final bool initialPositionSkipped;
}

/// A refused step: field → Arabic message (the server's `fields`), or a form message.
class OnboardingFailure implements Exception {
  const OnboardingFailure({this.message, this.fields = const {}});

  final String? message;
  final Map<String, String> fields;
}

abstract interface class OnboardingRepository {
  Future<OnboardingState> load();

  /// `PUT /api/onboarding`: the step reached and what was chosen so far.
  Future<OnboardingState> save({required int step, String? fullName, String? displayName, String? country, List<String>? tracking, bool? initialPositionSkipped});

  /// `POST /api/onboarding/initial-position`: starting balances, recorded once (cash, bank, gold).
  Future<OnboardingState> saveInitialPosition({String? cash, String? bank, String? goldGrams, String? goldValue});

  Future<OnboardingState> complete();
}

class ApiOnboardingRepository implements OnboardingRepository {
  ApiOnboardingRepository(this._api);

  final ApiClient _api;

  Future<OnboardingState> _call(Future<dynamic> Function() call) async {
    try {
      final data = await call() as Json;
      return OnboardingState.fromJson(data['state'] is Json ? data.obj('state') : data);
    } on ApiException catch (e) {
      throw OnboardingFailure(message: e.fields.isEmpty || e.isNetwork ? e.message : null, fields: e.fields);
    }
  }

  @override
  Future<OnboardingState> load() => _call(() => _api.get('/onboarding'));

  @override
  Future<OnboardingState> save({required int step, String? fullName, String? displayName, String? country, List<String>? tracking, bool? initialPositionSkipped}) => _call(() => _api.put('/onboarding', {
        'step': step,
        if (fullName != null || displayName != null || country != null) 'profile': {'fullName': fullName ?? '', 'displayName': displayName ?? '', 'country': country ?? 'EG'},
        'tracking': ?tracking,
        'initialPositionSkipped': ?initialPositionSkipped,
      }));

  @override
  Future<OnboardingState> saveInitialPosition({String? cash, String? bank, String? goldGrams, String? goldValue}) =>
      _call(() => _api.post('/onboarding/initial-position', {'cash': cash ?? '', 'bank': bank ?? '', 'goldGrams': goldGrams ?? '', 'goldValue': goldValue ?? ''}));

  @override
  Future<OnboardingState> complete() => _call(() => _api.post('/onboarding/complete'));
}

/// DEMO: the wizard in memory.
class DemoOnboardingRepository implements OnboardingRepository {
  OnboardingState _state = const OnboardingState(step: 1, completed: false);

  @override
  Future<OnboardingState> load() async => _state;

  @override
  Future<OnboardingState> save({required int step, String? fullName, String? displayName, String? country, List<String>? tracking, bool? initialPositionSkipped}) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return _state = OnboardingState(
      step: step,
      completed: false,
      fullName: fullName ?? _state.fullName,
      displayName: displayName ?? _state.displayName,
      country: country ?? _state.country,
      tracking: tracking ?? _state.tracking,
      initialPositionSaved: _state.initialPositionSaved,
      initialPositionSkipped: initialPositionSkipped ?? _state.initialPositionSkipped,
    );
  }

  @override
  Future<OnboardingState> saveInitialPosition({String? cash, String? bank, String? goldGrams, String? goldValue}) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return _state = OnboardingState(step: _state.step, completed: false, fullName: _state.fullName, displayName: _state.displayName, country: _state.country, tracking: _state.tracking, initialPositionSaved: true);
  }

  @override
  Future<OnboardingState> complete() async => _state = OnboardingState(step: 6, completed: true, fullName: _state.fullName, displayName: _state.displayName, country: _state.country, tracking: _state.tracking);
}
