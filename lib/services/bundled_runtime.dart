import 'dart:convert';
import 'dart:io';

import 'package:anymex/config/app_info.dart';
import 'package:anymex/screens/extensions/widgets/plugin_manager.dart';
import 'package:anymex/utils/app_directories.dart';
import 'package:anymex/utils/logger.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Installs the extension plugin that ships inside the app, so Aniyomi
/// extensions work without downloading it first.
///
/// The release workflow puts the plugin in assets/runtime/. Builds without it
/// still offer the plugin as a download.
class BundledRuntime {
  BundledRuntime._();

  static const String _apkAsset = 'assets/runtime/anymex_runtime_host.apk';
  static const String _infoAsset = 'assets/runtime/runtime_host.json';

  /// Has to run before the extension bridge starts, which loads the plugin from
  /// this folder. A newer plugin the user already updated to is kept.
  static Future<void> install() async {
    if (!Platform.isAndroid) return;
    try {
      final bundled = await _bundledVersion();
      if (bundled.isEmpty) return;

      final docsDir = await getAppDocumentsDirectory();
      final dir = Directory(p.join(docsDir.path, AppInfo.name, 'Runtime'));
      final apk = File(p.join(dir.path, 'anymex_runtime_host.apk'));
      final metadata = File(p.join(dir.path, 'metadata.json'));

      final installed = await apk.exists() ? await _versionIn(metadata) : '';
      if (installed.isNotEmpty &&
          !PluginManager().isNewerVersion(installed, bundled)) {
        return;
      }

      await dir.create(recursive: true);
      final data = await rootBundle.load(_apkAsset);
      final temp = File('${apk.path}.tmp');
      await temp.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      await temp.rename(apk.path);
      await metadata.writeAsString(
        jsonEncode({'version': bundled, 'title': bundled}),
      );
      Logger.i('Installed the bundled extension plugin $bundled');
    } catch (e) {
      Logger.e('Could not install the bundled extension plugin: $e');
    }
  }

  static Future<String> _bundledVersion() async {
    try {
      return _parseVersion(await rootBundle.loadString(_infoAsset));
    } catch (_) {
      return ''; // This build has no plugin inside.
    }
  }

  static Future<String> _versionIn(File metadata) async {
    try {
      return _parseVersion(await metadata.readAsString());
    } catch (_) {
      return '';
    }
  }

  static String _parseVersion(String json) =>
      ((jsonDecode(json) as Map)['version'] ?? '').toString().trim();
}
