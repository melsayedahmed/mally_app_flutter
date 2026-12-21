import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/navigation.dart';
import '../../core/files/file_actions.dart';
import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../data/year_review/year_review.dart';
import '../../ui/motion/pressable.dart';
import '../quick_add/quick_add_sheet.dart';
import 'year_review_screen.dart';

/// Which banner the user closed (its version): it stays closed until the administrator changes it.
class BannerDismissals {
  static const _storage = FlutterSecureStorage();
  static const _key = 'app_banner_closed';

  /// Tests replace it (no secure storage there).
  static Future<String?> Function() read = () async {
    try {
      return await _storage.read(key: _key);
    } catch (_) {
      return null;
    }
  };

  static Future<void> Function(String version) write = (version) async {
    try {
      await _storage.write(key: _key, value: version);
    } catch (_) {
      // Not remembered: it shows again next time.
    }
  };
}

/// The administrator's banner on the home page, above «أحدث العمليات» (the app only — never the web).
/// Nothing when there is none today, it failed to load, or the user closed this version of it.
class HomeBanner extends StatefulWidget {
  const HomeBanner({super.key, this.stamp});

  /// Changes when the home page reloads (a new record may open the year's story): asked again then.
  final Object? stamp;

  @override
  State<HomeBanner> createState() => _HomeBannerState();
}

class _HomeBannerState extends State<HomeBanner> {
  AppBannerData? _banner;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(HomeBanner old) {
    super.didUpdateWidget(old);
    if (old.stamp != widget.stamp) _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final repo = YearReviewRepository(Repos.of(context).api);
    try {
      final banner = await repo.currentBanner();
      final closed = banner != null && await BannerDismissals.read() == banner.version;
      if (mounted) {
        setState(() {
          _banner = banner;
          _closed = closed;
        });
      }
    } catch (_) {
      // No banner when it can't be loaded: the home page carries on.
    }
  }

  Future<void> _close() async {
    final b = _banner;
    if (b == null) return;
    setState(() => _closed = true);
    await BannerDismissals.write(b.version);
  }

  Future<void> _open() async {
    final b = _banner;
    if (b == null) return;
    switch (b.action) {
      case 'year_review' when b.locked:
        await showQuickAdd(context);
        if (mounted) await _load();
      case 'year_review':
        await Navigator.of(context).push(PageRouteBuilder<void>(
          opaque: true,
          transitionDuration: context.motion(Motion.slow),
          pageBuilder: (_, _, _) => YearReviewScreen(year: b.review!.year, repo: YearReviewRepository(Repos.of(context).api)),
          transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(CurvedAnimation(parent: a, curve: Motion.settle)), child: child)),
        ));
      case 'route' when b.actionTarget != null:
        await openLink(context, b.actionTarget!);
      case 'url' when b.actionTarget != null:
        await FileActions.instance.openUrl(b.actionTarget!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _banner;
    final show = b != null && !_closed;
    return AnimatedSize(
      duration: context.motion(Motion.medium),
      curve: Motion.easeOutSoft,
      alignment: Alignment.topCenter,
      child: !show
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 16),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: context.motion(Motion.slow),
                curve: Motion.settle,
                builder: (context, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child)),
                child: BannerTicket(banner: b, onTap: b.action == 'none' ? null : _open, onClose: _close),
              ),
            ),
    );
  }
}

/// The ticket: the words on one side, a dashed cut with a notch at each end, the side text («2026») on the other.
class BannerTicket extends StatelessWidget {
  const BannerTicket({super.key, required this.banner, this.onTap, this.onClose});

  final AppBannerData banner;
  final VoidCallback? onTap;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final b = banner;
    final fg = b.foreground;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final body = b.shownBody;
    final cta = b.action == 'none' ? null : b.shownCta;
    final words = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 14, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(b.title, style: TextStyle(fontSize: 19, height: 1.35, fontWeight: FontWeight.w900, color: fg)),
        if (body != null) ...[
          const SizedBox(height: 4),
          Text(context.t(body), style: TextStyle(fontSize: 13.5, height: 1.45, fontWeight: FontWeight.w600, color: fg.withValues(alpha: 0.78))),
        ],
        if (cta != null) ...[
          const SizedBox(height: 10),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(context.t(cta), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: fg)),
            const SizedBox(width: 4),
            Icon(rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight, size: 18, color: fg),
          ]),
        ],
      ]),
    );
    final side = b.sideLabel;
    final ticket = ClipPath(
      clipper: _TicketClipper(cut: side == null ? null : 85, rtl: rtl),
      child: ColoredBox(
        color: b.background,
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: words),
            if (side != null) ...[
              CustomPaint(size: const Size(2, double.infinity), painter: _DashPainter(b.accent)),
              SizedBox(
                width: 84,
                child: Center(
                  child: RotatedBox(
                    quarterTurns: 3,
                    child: Text(side, style: TextStyle(fontSize: 34, height: 1, fontWeight: FontWeight.w900, letterSpacing: -0.5, color: fg)),
                  ),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
    return Semantics(
      container: true,
      label: [b.title, if (body != null) context.t(body)].join('، '),
      child: Stack(children: [
        Pressable(onTap: onTap, scale: 0.98, button: onTap != null, child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 132), child: ticket)),
        if (onClose != null)
          PositionedDirectional(
            top: 4,
            end: side == null ? 4 : 88,
            child: IconButton(
              onPressed: onClose,
              tooltip: context.t('إغلاق'),
              visualDensity: VisualDensity.compact,
              icon: Icon(LucideIcons.x, size: 18, color: fg.withValues(alpha: 0.75)),
            ),
          ),
      ]),
    );
  }
}

/// Rounded corners, and a half-circle notch at the top and bottom of the cut [cut] px from the side's edge.
class _TicketClipper extends CustomClipper<Path> {
  const _TicketClipper({required this.cut, required this.rtl});

  final double? cut;
  final bool rtl;

  @override
  Path getClip(Size size) {
    final card = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(24)));
    if (cut == null) return card;
    // The side text sits at the end: the left in Arabic, the right in English.
    final x = rtl ? cut! : size.width - cut!;
    final notches = Path()
      ..addOval(Rect.fromCircle(center: Offset(x, 0), radius: 11))
      ..addOval(Rect.fromCircle(center: Offset(x, size.height), radius: 11));
    return Path.combine(PathOperation.difference, card, notches);
  }

  @override
  bool shouldReclip(_TicketClipper old) => old.cut != cut || old.rtl != rtl;
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    for (var y = 14.0; y < size.height - 14; y += 10) {
      canvas.drawLine(Offset(1, y), Offset(1, y + 5), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}
