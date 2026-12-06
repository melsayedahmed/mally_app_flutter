import '../core/api/api_client.dart';
import '../core/api/json.dart';
import 'planning/planning_repository.dart' show serverOnly;
import 'wallets/wallets_repository.dart';

/// The base of the repositories added for web parity (account, transfers,
/// freelance, AI, imports, the advanced investment pages…): every figure is
/// the server's; the app reads it and sends what the user enters. Without a
/// server (the demo build) each call fails with [serverOnly] and the screen
/// says so — nothing is invented. Every failure arrives as [WriteFailure].
class ServerRepo {
  const ServerRepo(this.api);

  final ApiClient? api;

  ApiClient get _client => api ?? (throw serverOnly);

  /// GET [path] → `data`.
  Future<dynamic> fetch(String path, {Map<String, Object?>? query}) => guardWrite(() => _client.get(path, query: query));

  Future<Json> fetchObj(String path, {Map<String, Object?>? query}) async => (await fetch(path, query: query)) as Json;

  Future<List<Json>> fetchList(String path, {Map<String, Object?>? query}) async => [for (final e in (await fetch(path, query: query)) as List) e as Json];

  Future<dynamic> post(String path, [Object? body]) => guardWrite(() => _client.post(path, body ?? const {}));

  Future<dynamic> put(String path, Object body) => guardWrite(() => _client.put(path, body));

  Future<dynamic> patch(String path, Object body) => guardWrite(() => _client.patch(path, body));

  Future<dynamic> delete(String path, [Object? body]) => guardWrite(() => _client.delete(path, body));

  /// A file's bytes to analyze (imports).
  Future<dynamic> upload(String path, List<int> bytes, {Map<String, Object?>? query}) => guardWrite(() => _client.upload(path, bytes, query: query));

  /// A file the server generates (a report, a template, an error list).
  Future<DownloadedFile> download(String path, {Map<String, Object?>? query}) => guardWrite(() => _client.download(path, query: query));
}

/// Reading loosely typed answers.
extension JsonMore on Json {
  int intOr(String key, [int fallback = 0]) => (this[key] as num?)?.toInt() ?? fallback;

  int? intOrNull(String key) => (this[key] as num?)?.toInt();

  bool flag(String key) => this[key] == true;

  String text(String key, [String fallback = '']) => this[key]?.toString() ?? fallback;

  Json objOr(String key) => (this[key] as Json?) ?? const {};

  List<String> strings(String key) => [for (final e in (this[key] as List? ?? const [])) '$e'];
}
