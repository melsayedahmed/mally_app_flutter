import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart' show Repos;
import '../../core/api/api_client.dart';

/// A member's photo in a circle, as on the web (settings/avatar.tsx): the account's own
/// (`/account/avatar`) or another member's on a leaderboard (`/avatars/<key>`, the photo's
/// random public key). Downloaded with the session and kept in memory while the app runs.
/// [fallback] (the initial, or a person icon) shows until the photo arrives, and when there
/// is none, the demo has no server, or the download fails.
class MemberPhoto extends StatefulWidget {
  const MemberPhoto({super.key, required this.path, required this.size, required this.fallback});

  /// The API path to download (without `/api`), or null: [fallback] only.
  final String? path;
  final double size;
  final Widget fallback;

  /// The account's own photo at its current version: a new upload has a new version, so the new photo shows.
  static String? own(String? avatarVersion) => avatarVersion == null || avatarVersion.isEmpty ? null : '/account/avatar?v=$avatarVersion';

  /// Another member's photo (leaderboards), by the key the server lists with them.
  static String? member(String? avatarKey) => avatarKey == null || avatarKey.isEmpty ? null : '/avatars/${Uri.encodeComponent(avatarKey)}';

  static const _maxCached = 150;
  static final _cache = <String, Future<Uint8List?>>{}; // insertion-ordered (a LinkedHashMap): oldest first

  /// Signing out: no photo of this account stays in memory.
  static void forgetAll() => _cache.clear();

  static Future<Uint8List?> _fetch(ApiClient api, String path) async {
    try {
      final uri = Uri.parse(path);
      final file = await api.download(uri.path, query: uri.queryParameters.isEmpty ? null : uri.queryParameters, timeout: const Duration(seconds: 30));
      return file.bytes.isEmpty ? null : file.bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  State<MemberPhoto> createState() => _MemberPhotoState();
}

class _MemberPhotoState extends State<MemberPhoto> {
  Uint8List? _bytes;
  String? _shown;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(MemberPhoto old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _load();
  }

  Future<void> _load() async {
    final path = widget.path;
    if (path == _shown && _bytes != null) return;
    final api = Repos.of(context).api;
    if (path == null || api == null) {
      if (_bytes != null) setState(() => (_bytes = null, _shown = null));
      return;
    }
    final cache = MemberPhoto._cache;
    final pending = cache.remove(path) ?? MemberPhoto._fetch(api, path);
    cache[path] = pending; // most recently used last
    while (cache.length > MemberPhoto._maxCached) {
      cache.remove(cache.keys.first);
    }
    final bytes = await pending;
    if (bytes == null) cache.remove(path); // tried again next time (offline, or a server hiccup)
    if (!mounted || widget.path != path) return;
    setState(() => (_bytes = bytes, _shown = path));
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    return SizedBox.square(
      dimension: widget.size,
      child: ClipOval(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: bytes == null || _shown != widget.path
              ? KeyedSubtree(key: const ValueKey('fallback'), child: widget.fallback)
              : Image.memory(
                  bytes,
                  key: ValueKey(_shown),
                  width: widget.size,
                  height: widget.size,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => widget.fallback,
                ),
        ),
      ),
    );
  }
}
