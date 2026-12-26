import 'dart:io';

import 'package:anymex/config/app_info.dart';
import 'package:anymex/utils/abi_checker.dart';
import 'package:anymex/utils/logger.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/utils/update_feed.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_bottomsheet.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_button.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/non_widgets/snackbar.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:expressive_loading_indicator/expressive_loading_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:install_plugin/install_plugin.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:anymex/l10n/l10n_extension.dart';

class UpdateManager {
  /// Shows the update sheet when the file at [UpdateFeed.url] lists a newer
  /// version. See DEVELOPMENT.md for the format of that file.
  Future<void> checkForUpdates(
    BuildContext context, {
    bool isBeta = false,
    bool manualCheck = false,
  }) async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final feed = await UpdateFeed.fetch();
      if (feed == null) {
        if (manualCheck) {
          snackBar(Get.context!.l10n.failedToCheckForUpdates3);
        }
        return;
      }

      final wantsBeta =
          isBeta || packageInfo.packageName == AppInfo.betaPackageId;
      final beta = feed['beta'];
      final releases = [
        if (wantsBeta && beta is Map<String, dynamic>) (beta, true),
        (feed, false),
      ];

      for (final (release, isBetaRelease) in releases) {
        // Installed versions carry no build number, so ignore one here too.
        final version =
            (release['version'] ?? '').toString().trim().split('+').first;
        if (version.isEmpty ||
            !_shouldUpdate(packageInfo.version, version,
                isBeta: isBetaRelease)) {
          continue;
        }

        final downloadUrl = await _downloadUrlFor(release);
        if (downloadUrl.isEmpty) {
          Logger.i('Version $version has no download for this device');
          continue;
        }

        if (context.mounted) {
          _showUpdateBottomSheet(
            context,
            packageInfo.version,
            version,
            (release['notes'] ?? '').toString(),
            downloadUrl,
          );
        }
        return;
      }

      if (manualCheck) {
        snackBar(Get.context!.l10n.noUpdatesAvailable);
      }
    } catch (e) {
      Logger.e('Error checking for updates: $e');
      if (manualCheck) {
        snackBar(Get.context!.l10n.errorCheckingForUpdates);
      }
    }
  }

  /// `downloads` can hold one link per CPU or system. On Android, `url` covers
  /// every CPU that has no link of its own.
  Future<String> _downloadUrlFor(Map<String, dynamic> release) async {
    final downloads = release['downloads'];
    String linkFor(String key) =>
        (downloads is Map ? downloads[key] : null)?.toString().trim() ?? '';

    if (!Platform.isAndroid) return linkFor(Platform.operatingSystem);

    final link = linkFor(await AppAbiDetector.getCurrentAppAbi());
    return link.isNotEmpty ? link : (release['url'] ?? '').toString().trim();
  }

  final bool _currentVersionIncludesHotfix = true;

  bool _shouldUpdate(String currentVersion, String latestVersion,
      {bool isBeta = false}) {
    currentVersion = currentVersion.replaceFirst(RegExp(r'^v'), '');
    latestVersion = latestVersion.replaceFirst(RegExp(r'^v'), '');

    final currentSplit = currentVersion.split('-');
    final latestSplit = latestVersion.split('-');

    final currentNums =
        currentSplit[0].split('+')[0].split('.').map(int.parse).toList();
    final latestNums =
        latestSplit[0].split('+')[0].split('.').map(int.parse).toList();

    for (int i = 0; i < 3; i++) {
      final c = i < currentNums.length ? currentNums[i] : 0;
      final l = i < latestNums.length ? latestNums[i] : 0;
      if (l > c) return true;
      if (l < c) return false;
    }

    int getBuildNumber(String version) {
      final plusIndex = version.indexOf('+');
      if (plusIndex == -1) return 0;
      final suffix = version.substring(plusIndex + 1);
      final digitsOnly = suffix.split('-')[0];
      return int.tryParse(digitsOnly) ?? 0;
    }

    final currentBuild = getBuildNumber(currentVersion);
    final latestBuild = getBuildNumber(latestVersion);
    if (latestBuild > currentBuild) return true;
    if (latestBuild < currentBuild) return false;

    final currentHasTag = currentSplit.length == 2;
    final latestHasTag = latestSplit.length == 2;

    if (latestHasTag && latestSplit[1].toLowerCase() == 'hotfix') {
      if (_currentVersionIncludesHotfix) return false;
      if (currentHasTag && currentSplit[1].toLowerCase() == 'hotfix') {
        return false;
      }
      return true;
    }

    if (!currentHasTag && latestHasTag) {
      if (isBeta) {
        return true;
      }
      return false;
    }

    if (currentHasTag && !latestHasTag) return true;

    if (currentHasTag && latestHasTag) {
      final priority = ['alpha', 'beta', 'rc'];
      final currentTag = currentSplit[1].toLowerCase();
      final latestTag = latestSplit[1].toLowerCase();

      final currentIndex = priority.indexOf(currentTag);
      final latestIndex = priority.indexOf(latestTag);

      if (currentIndex != -1 && latestIndex != -1) {
        return latestIndex > currentIndex;
      }
    }

    Logger.i('Current version ($currentVersion) is up to date.');
    return false;
  }

  void _showUpdateBottomSheet(
    BuildContext context,
    String currentVersion,
    String newVersion,
    String changelog,
    String downloadUrl,
  ) {
    AnymeXSheet.custom(
      UpdateBottomSheet(
        currentVersion: currentVersion,
        newVersion: newVersion,
        changelog: changelog,
        downloadUrl: downloadUrl,
      ),
      context,
      showDragHandle: true,
    );
  }
}

class UpdateBottomSheet extends StatefulWidget {
  final String currentVersion;
  final String newVersion;
  final String changelog;
  final String downloadUrl;

  const UpdateBottomSheet({
    super.key,
    required this.currentVersion,
    required this.newVersion,
    required this.changelog,
    required this.downloadUrl,
  });

  @override
  State<UpdateBottomSheet> createState() => _UpdateBottomSheetState();
}

class _UpdateBottomSheetState extends State<UpdateBottomSheet>
    with TickerProviderStateMixin {
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  String _downloadStatus = '';
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(
      begin: 0.85,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  /// The sheet can be swiped away while a download is still reporting progress.
  @override
  void setState(VoidCallback fn) {
    if (mounted) super.setState(fn);
  }

  Dio _createDownloader() => Dio()
    ..httpClientAdapter =
        IOHttpClientAdapter(createHttpClient: UpdateFeed.secureClient);

  Future<void> _downloadAndInstall() async {
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.0;
      _downloadStatus = Get.context!.l10n.preparingDownload;
    });

    try {
      final downloadUrl = widget.downloadUrl;

      if (Platform.isAndroid) {
        await _downloadAndInstallAndroid(downloadUrl);
      } else if (Platform.isWindows) {
        await _downloadWindows(downloadUrl);
      } else {
        final Uri url = Uri.parse(downloadUrl);
        if (await canLaunchUrl(url)) {
          await launchUrl(url, mode: LaunchMode.externalApplication);
        }
      }
    } catch (e) {
      if (mounted) _showErrorDialog(Get.context!.l10n.downloadFailedError(e.toString()));
    } finally {
      setState(() {
        _isDownloading = false;
        _downloadProgress = 0.0;
        _downloadStatus = '';
      });
    }
  }

  Future<void> _downloadAndInstallAndroid(String downloadUrl) async {
    setState(() {
      _downloadStatus = Get.context!.l10n.downloadingApk;
    });

    final dio = _createDownloader();
    final tempDir = await getTemporaryDirectory();
    final savePath = '${tempDir.path}/app_update.apk';

    await dio.download(
      downloadUrl,
      savePath,
      onReceiveProgress: (received, total) {
        if (total != -1) {
          setState(() {
            _downloadProgress = received / total;
            _downloadStatus =
                Get.context!.l10n.downloadedMbOfMb((received / 1024 / 1024).toStringAsFixed(1), (total / 1024 / 1024).toStringAsFixed(1));
          });
        }
      },
    );

    setState(() {
      _downloadStatus = Get.context!.l10n.installingEllipsis;
    });

    final status = await Permission.requestInstallPackages.request();
    if (!status.isGranted) {
      snackBar(Get.context!.l10n.installPermissionRequired);
    }

    final packageInfo = await PackageInfo.fromPlatform();
    final result = await InstallPlugin.installApk(
      savePath,
      appId: packageInfo.packageName,
    );

    if (result['isSuccess']) {
      if (mounted) _showSuccessDialog();
    } else {
      throw Exception('Installation failed: ${result['errorMessage']}');
    }
  }

  Future<void> _downloadWindows(String downloadUrl) async {
    setState(() {
      _downloadStatus = Get.context!.l10n.downloadingInstaller;
    });

    final dio = _createDownloader();
    final downloadsDir = await getDownloadsDirectory();
    final savePath =
        '${downloadsDir?.path ?? ''}/app_update_${widget.newVersion}.exe';

    await dio.download(
      downloadUrl,
      savePath,
      onReceiveProgress: (received, total) {
        if (total != -1) {
          setState(() {
            _downloadProgress = received / total;
            _downloadStatus =
                Get.context!.l10n.downloadedMbOfMb((received / 1024 / 1024).toStringAsFixed(1), (total / 1024 / 1024).toStringAsFixed(1));
          });
        }
      },
    );

    if (mounted) _showSuccessDialog(filePath: savePath);
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.error_outline, size: 32, color: Colors.red),
        title: AnymeXText(Get.context!.l10n.downloadFailed3),
        content: AnymeXText(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: AnymeXText(Get.context!.l10n.actionOk),
          )
        ],
      ),
    );
  }

  void _showSuccessDialog({String? filePath}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(
          Icons.check_circle_outline,
          color: context.colors.primary,
          size: 32,
        ),
        title: AnymeXText(
            Platform.isAndroid ? Get.context!.l10n.installationStarted : Get.context!.l10n.downloadComplete),
        content: AnymeXText(
          Platform.isAndroid
              ? Get.context!.l10n.followInstallationPrompts
              : Get.context!.l10n.installerSavedTo(filePath ?? 'Downloads'),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: AnymeXText(Get.context!.l10n.actionOk),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AnimatedBuilder(
              animation: _pulseAnimation,
              builder: (context, child) => Transform.scale(
                scale: _pulseAnimation.value,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer.opaque(0.6),
                    shape: BoxShape.circle,
                    border: Border.all(color: colorScheme.primary.opaque(0.3)),
                  ),
                  child: Icon(
                    Icons.system_update_rounded,
                    size: 26,
                    color: colorScheme.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnymeXText(Get.context!.l10n.newVersionAvailable,
                    variant: TextVariant.bold,
                    size: 18,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: AnymeXText(
                          widget.currentVersion.startsWith('v')
                              ? widget.currentVersion
                              : "v${widget.currentVersion}",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(Icons.arrow_forward_rounded, size: 14),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: colorScheme.primary.opaque(0.15),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: colorScheme.primary.opaque(0.3)),
                        ),
                        child: AnymeXText(
                          widget.newVersion.startsWith('v')
                              ? widget.newVersion
                              : "v${widget.newVersion}",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Icon(Icons.auto_awesome_rounded,
                color: colorScheme.primary, size: 18),
            const SizedBox(width: 8),
            AnymeXText(Get.context!.l10n.whatSNew,
              variant: TextVariant.bold,
              size: 15,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxHeight: 240),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: colorScheme.surfaceContainerHigh.opaque(0.5),
            border: Border.all(
              color: colorScheme.outline.opaque(0.15),
            ),
          ),
          child: SingleChildScrollView(
            child: MarkdownBody(
              data: widget.changelog,
              selectable: true,
              styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
                p: TextStyle(fontSize: 13, color: colorScheme.onSurface),
                h3: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_isDownloading) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer.opaque(0.25),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: colorScheme.primary.opaque(0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: ExpressiveLoadingIndicator(
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AnymeXText(
                        _downloadStatus,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    ),
                    AnymeXText(
                      '${(_downloadProgress * 100).toInt()}%',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: _downloadProgress,
                    minHeight: 6,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation(colorScheme.primary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Row(
          children: [
            Expanded(
              child: AnymeXContainerButton(
                onTap: _isDownloading ? null : () => Navigator.pop(context),
                height: 48,
                borderRadius: BorderRadius.circular(16),
                border: BorderSide(color: colorScheme.outline.opaque(0.2)),
                child: Center(
                  child: AnymeXText(
                    Get.context!.l10n.later,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: AnymeXContainerButton(
                onTap: _isDownloading ? null : _downloadAndInstall,
                height: 48,
                color: colorScheme.primary,
                borderRadius: BorderRadius.circular(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.download_rounded,
                      size: 20,
                      color: colorScheme.onPrimary,
                    ),
                    const SizedBox(width: 8),
                    AnymeXText(
                      _isDownloading
                          ? Get.context!.l10n.downloadingEllipsis
                          : (Platform.isAndroid
                              ? Get.context!.l10n.downloadAndInstall
                              : "Download"),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
