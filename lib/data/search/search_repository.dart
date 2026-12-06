import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';

/// The record types global search finds (SEARCH_TYPES), with their group labels.
const searchTypeLabels = <String, String>{
  'income': 'الدخل',
  'expense': 'المصروفات',
  'transfer': 'التحويلات',
  'wallet': 'المحافظ',
  'certificate': 'الشهادات البنكية',
  'installment': 'خطط التقسيط',
  'association': 'الجمعيات',
  'loan': 'السلف',
  'debt': 'الديون',
  'gold': 'الذهب والفضة',
  'card': 'بطاقات الائتمان',
  'recurring': 'المعاملات المتكررة',
  'asset': 'الأصول',
  'portfolio': 'المحافظ الاستثمارية',
  'freelance': 'الفريلانس',
};

/// One hit (SearchResult): the server searched only this account's rows.
class SearchHit {
  const SearchHit({required this.type, required this.id, required this.title, required this.subtitle, required this.amount, required this.currency, required this.date, required this.url});

  factory SearchHit.fromJson(Json j) => SearchHit(
        type: j['type'] as String,
        id: j['id'] as int,
        title: j['title'] as String,
        subtitle: j.str('subtitle'),
        amount: j.moneyOrNull('amount'),
        currency: j.str('currency'),
        date: j.dayOrNull('date'),
        url: j['url'] as String,
      );

  final String type;
  final int id;
  final String title;
  final String? subtitle;
  final Money? amount;
  final String? currency;
  final DateTime? date;

  /// Where the web opens it — the app maps it to its own screen.
  final String url;
}

/// The shortest query the server accepts (SEARCH_MIN_LENGTH).
const searchMinLength = 2;

abstract interface class SearchRepository {
  /// `GET /api/search?q&types`. Throws [ApiException]-based failures as [SearchFailure].
  Future<List<SearchHit>> search(String query, {List<String>? types});
}

class SearchFailure implements Exception {
  const SearchFailure(this.message);

  final String message;
}

class ApiSearchRepository implements SearchRepository {
  ApiSearchRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<SearchHit>> search(String query, {List<String>? types}) async {
    try {
      final j = await _api.get('/search', query: {'q': query.trim(), if (types != null && types.isNotEmpty) 'types': types.join(',')}) as Json;
      return [for (final r in j.list('results')) SearchHit.fromJson(r)];
    } on ApiException catch (e) {
      throw SearchFailure(e.fields['q'] ?? e.message);
    }
  }
}

/// DEMO: searches a few invented records by name, loosely (as the server folds Arabic letters).
class DemoSearchRepository implements SearchRepository {
  static final _records = [
    SearchHit(type: 'wallet', id: 1, title: 'كاش', subtitle: null, amount: null, currency: 'EGP', date: null, url: '/wallets'),
    SearchHit(type: 'wallet', id: 2, title: 'البنك', subtitle: null, amount: null, currency: 'EGP', date: null, url: '/wallets'),
    SearchHit(type: 'wallet', id: 3, title: 'إنستاباي', subtitle: null, amount: null, currency: 'EGP', date: null, url: '/wallets'),
    SearchHit(type: 'association', id: 1, title: 'جمعية العيلة', subtitle: 'القسط 4', amount: Money.parse('2000.00'), currency: 'EGP', date: null, url: '/associations'),
    SearchHit(type: 'loan', id: 1, title: 'سلفة لأحمد', subtitle: 'لم تُرد', amount: Money.parse('500.00'), currency: 'EGP', date: null, url: '/loans'),
  ];

  static String _fold(String s) => s.toLowerCase().replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ى', 'ي').replaceAll('ة', 'ه');

  @override
  Future<List<SearchHit>> search(String query, {List<String>? types}) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final q = _fold(query.trim());
    if (q.length < searchMinLength) throw const SearchFailure('اكتب حرفين على الأقل للبحث');
    return _records.where((r) => _fold('${r.title} ${r.subtitle ?? ''}').contains(q) && (types == null || types.isEmpty || types.contains(r.type))).toList();
  }
}
