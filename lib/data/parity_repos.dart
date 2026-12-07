import '../core/api/api_client.dart';
import '../features/utilities/import_screens.dart' show ImportsRepository;
import 'account/account_repository.dart';
import 'extras/extras_repository.dart';
import 'more/more_repositories.dart';
import 'freelance/freelance_repository.dart';
import 'investments/advanced_investments_repository.dart';
import 'smart/smart_repositories.dart';
import 'wealth/asset_extras_repository.dart';

/// The repositories of the modules added for parity with the web app. Each is
/// a thin client of the existing API (see [ServerRepo]); tests replace any of them.
class ParityRepos {
  ParityRepos(ApiClient? api, {AccountRepository? account, TransfersRepository? transfers, WorkspaceRepository? workspace, AssetExtrasRepository? assets, FreelanceRepository? freelance, ProgressRepository? progress, ReferralsRepository? referrals, LifeEventsRepository? lifeEvents, AiRepository? ai, ImportsRepository? imports, AdvancedInvestmentsRepository? invest, WalletExtrasRepository? walletExtras, ExtrasRepository? extras})
      : account = account ?? AccountRepository(api),
        transfers = transfers ?? TransfersRepository(api),
        workspace = workspace ?? WorkspaceRepository(api),
        assets = assets ?? AssetExtrasRepository(api),
        freelance = freelance ?? FreelanceRepository(api),
        progress = progress ?? ProgressRepository(api),
        referrals = referrals ?? ReferralsRepository(api),
        lifeEvents = lifeEvents ?? LifeEventsRepository(api),
        ai = ai ?? AiRepository(api),
        imports = imports ?? ImportsRepository(api),
        invest = invest ?? AdvancedInvestmentsRepository(api),
        walletExtras = walletExtras ?? WalletExtrasRepository(api),
        extras = extras ?? ExtrasRepository(api);

  final AccountRepository account;
  final TransfersRepository transfers;
  final WorkspaceRepository workspace;
  final AssetExtrasRepository assets;
  final FreelanceRepository freelance;
  final ProgressRepository progress;
  final ReferralsRepository referrals;
  final LifeEventsRepository lifeEvents;
  final AiRepository ai;
  final ImportsRepository imports;
  final AdvancedInvestmentsRepository invest;
  final WalletExtrasRepository walletExtras;

  /// The pages that were on the website only (categories, tags, rates, AI clients, clouds, corporate actions…).
  final ExtrasRepository extras;
}
