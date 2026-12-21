import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../server_repo.dart';

/// The pages that were on the website only: categories and income sources, transaction
/// tags, language and currency, exchange rates, AI clients (MCP), freelance payments, the
/// gold report, intelligence settings, savings clouds and corporate actions. A thin client
/// of the same API the website calls — no figure is computed here.
class ExtrasRepository extends ServerRepo {
  const ExtrasRepository(super.api);

  // ---------------------------------------------------------------- categories and income sources
  /// `categories` or `income-sources`, every status (active, inactive, archived).
  Future<List<Json>> master(String resource) => fetchList('/$resource', query: {'status': 'all'});

  Future<void> saveMaster(String resource, int? id, Json body) => id == null ? post('/$resource', body) : patch('/$resource/$id', body);

  Future<void> deleteMaster(String resource, int id) => delete('/$resource/$id');

  /// A category's subcategories (each answer is the category with all of them, as listed).
  Future<Json> addSubcategory(int categoryId, {required String name, String? monthlyBudget}) async =>
      await post('/categories/$categoryId/subcategories', {'name': name.trim(), 'monthlyBudget': monthlyBudget}) as Json;

  Future<Json> saveSubcategory(int id, {required String name, String? monthlyBudget}) async => await patch('/subcategories/$id', {'name': name.trim(), 'monthlyBudget': monthlyBudget}) as Json;

  /// Its expenses stay in the category.
  Future<Json> deleteSubcategory(int id) async => await delete('/subcategories/$id') as Json;

  // ---------------------------------------------------------------- transaction tags
  Future<List<Json>> tags() => fetchList('/transaction-tags');

  Future<void> saveTag(int? id, {required String name, required String color}) =>
      id == null ? post('/transaction-tags', {'name': name, 'color': color}) : put('/transaction-tags/$id', {'name': name, 'color': color});

  Future<void> deleteTag(int id) => delete('/transaction-tags/$id');

  Future<void> suggestedTags(String language) => post('/transaction-tags/suggested', {'language': language});

  // ---------------------------------------------------------------- language, currency, exchange rates
  Future<Json> settings() => fetchObj('/settings');

  Future<void> saveSettings(Json patchBody) => patch('/settings', patchBody);

  /// `{account, available: [...], inUse: [...]}`.
  Future<Json> currencies() => fetchObj('/currencies');

  Future<List<Json>> exchangeRates() => fetchList('/exchange-rates');

  Future<void> saveRate(int? id, Json body) => id == null ? post('/exchange-rates', body) : patch('/exchange-rates/$id', body);

  Future<void> deleteRate(int id) => delete('/exchange-rates/$id');

  // ---------------------------------------------------------------- AI clients (MCP)
  /// `{pro, endpoint, connections: [{id, kind, name, canWrite, createdAt, lastUsedAt, expiresAt}]}`.
  Future<Json> mcp() => fetchObj('/account/mcp');

  /// A personal access token, shown once: `{connection, token}`.
  Future<Json> createMcpToken({required String name, required bool canWrite, required int days}) async =>
      (await post('/account/mcp/tokens', {'name': name, 'canWrite': canWrite, 'days': days})) as Json;

  Future<void> setMcpWrite(int id, bool canWrite) => patch('/account/mcp/connections/$id', {'canWrite': canWrite});

  Future<void> revokeMcpConnection(int id) => delete('/account/mcp/connections/$id');

  Future<void> revokeAllMcp() => delete('/account/mcp/connections');

  // ---------------------------------------------------------------- freelance payments
  Future<List<Json>> obligations() => fetchList('/freelance/obligations');

  Future<Json> obligation(int id) => fetchObj('/freelance/obligations/$id');

  // ---------------------------------------------------------------- gold report
  Future<Json> goldReport(Map<String, Object?> filters) => fetchObj('/gold/report', query: filters);

  // ---------------------------------------------------------------- intelligence settings
  Future<Json> commandCenter() => fetchObj('/investments/intelligence');

  Future<Json> notificationPreferences() => fetchObj('/notifications/preferences');

  Future<Json?> aiStatus() async {
    try {
      return await fetchObj('/ai/status');
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------- savings clouds
  Future<Json> clouds() => fetchObj('/investments/clouds');

  Future<Json> cloud(int id) => fetchObj('/investments/clouds/$id');

  Future<void> createCloud(Json body) => post('/investments/clouds', {...body, 'requestId': ApiClient.requestId()});

  Future<void> updateCloud(int id, Json body) => put('/investments/clouds/$id', body);

  Future<void> cloudRate(int id, Json body) => post('/investments/clouds/$id/rate', body);

  Future<void> cloudMove(int id, Json body) => post('/investments/clouds/$id/transactions', {...body, 'requestId': ApiClient.requestId()});

  Future<void> reverseCloudMove(int txId, String reason) => post('/investments/cloud-transactions/$txId/reverse', {'reason': reason});

  Future<void> cloudStatus(int id, String status) => post('/investments/clouds/$id/status', {'status': status});

  Future<void> deleteCloud(int id) => delete('/investments/clouds/$id');

  /// The investments overview (its `portfolios` are where a cloud can live).
  Future<Json> investments() => fetchObj('/investments');

  /// Every wallet with its balance (where a cloud deposit can come from).
  Future<List<Json>> wallets() => fetchList('/wallets');

  // ---------------------------------------------------------------- corporate actions
  Future<Json> corporateActions(Map<String, Object?> filters) => fetchObj('/investments/corporate-actions', query: filters);

  Future<Json> corporateAction(int id) => fetchObj('/investments/corporate-actions/$id');

  Future<Json> previewCorporateAction(Json action) async => (await post('/investments/corporate-actions/preview', {'action': action})) as Json;

  Future<void> createCorporateAction(Json action, {required bool apply}) => post('/investments/corporate-actions', {'action': {...action, 'requestId': ApiClient.requestId()}, 'apply': apply});

  Future<void> applyCorporateAction(int id) => post('/investments/corporate-actions/$id/apply');

  Future<void> unapplyCorporateAction(int id, String reason) => post('/investments/corporate-actions/$id/unapply', {'reason': reason});

  Future<void> cancelCorporateAction(int id, String reason) => post('/investments/corporate-actions/$id/cancel', {'reason': reason});

  Future<void> setAllocation(int id, String percent) => post('/investments/corporate-actions/$id/allocation', {'allocationPercent': percent});
}
