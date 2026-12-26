import 'dart:convert';
import 'dart:io';

import 'package:anymex_extension_runtime_bridge/Settings/KvStore.dart';
import 'package:anymex_extension_runtime_bridge/anymex_extension_runtime_bridge.dart';

/// The extension repositories and settings every install starts with.
class DefaultExtensionRepos {
  DefaultExtensionRepos._();

  static const String _animeUrl =
      'https://raw.githubusercontent.com/mojuru/anime-repo/refs/heads/repo/index.min.json';
  static const String _mangaBaseUrl =
      'https://raw.githubusercontent.com/keiyoushi/extensions/refs/heads/repo';
  static const String _novelUrl =
      'https://raw.githubusercontent.com/LNReader/lnreader-plugins/plugins/v3.0.0/.dist/plugins.min.json';

  static const String _seededKey = 'aniverse_default_repos_seeded';

  /// The bridge settings "Internal Anime / Manga / Novel Extensions".
  static const List<String> _internalExtensionKeys = [
    'use_internal_anime_extension_loading',
    'use_internal_manga_extension_loading',
    'use_internal_novel_extension_loading',
  ];

  /// Turns the internal extension settings on, so extensions are installed
  /// inside the app. The bridge defaults to off. Runs on every start because
  /// only settings the user never touched are changed.
  static void enableInternalExtensions() {
    if (!Platform.isAndroid) return;
    for (final key in _internalExtensionKeys) {
      if (getVal<bool>(key) == null) setVal(key, true);
    }
  }

  /// Saves the repositories the way the extension managers store them. Has to
  /// run after the bridge starts and before ExtensionManager is created, which
  /// then downloads the lists. Runs once, so a repository the user removes
  /// stays removed.
  static void seed() {
    if (getVal<bool>(_seededKey) ?? false) return;

    // The desktop and iOS manager cannot read index.json, only this format.
    final mangaFile = Platform.isAndroid ? 'index.json' : 'index.pb';
    final aniyomiId = Platform.isAndroid ? 'aniyomi' : 'aniyomi-desktop';

    _add('aniyomi', aniyomiId, ItemType.anime, _animeUrl);
    _add('aniyomi', aniyomiId, ItemType.manga, '$_mangaBaseUrl/$mangaFile');
    _add('lnreader', 'lnreader', ItemType.novel, _novelUrl, name: 'LNReader');

    setVal(_seededKey, true);
  }

  static void _add(
    String keyPrefix,
    String managerId,
    ItemType type,
    String url, {
    String? name,
  }) {
    final key = '$keyPrefix${type.name}Repos';
    final saved = getVal<List<String>>(key) ?? const <String>[];
    if (saved.any((repo) => repo.contains(url))) return;

    final repo = Repo(
      url: url,
      name: name,
      iconUrl: Extension.resolveRepoIconUrl(url),
      managerId: managerId,
    );
    setVal(key, [...saved, jsonEncode(repo.toJson())]);

    // Lists are refreshed every six hours; a new repository should not wait.
    setVal('ext_repo_fetch_ts_${managerId}_${type.name}', 0);
  }
}
