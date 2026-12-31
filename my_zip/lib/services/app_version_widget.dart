import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'version_update_service.dart';

/// Footer card showing the app version (from pubspec via package_info, or the
/// `APP_VERSION` dart-define) and, when a newer GitHub release exists, a
/// banner linking to it. Update-check failures are silent: the current
/// version is always displayed.
class AppVersionWidget extends StatefulWidget {
  const AppVersionWidget({
    super.key,
    this.releaseService = const VersionUpdateService(),
  });

  final VersionUpdateService releaseService;

  @override
  State<AppVersionWidget> createState() => _AppVersionWidgetState();
}

class _AppVersionWidgetState extends State<AppVersionWidget> {
  bool _checking = true;
  GitHubRelease? _release;
  String? _version;

  @override
  void initState() {
    super.initState();
    _checkForUpdate();
  }

  Future<void> _checkForUpdate() async {
    try {
      final version = AppVersion.tag.isNotEmpty
          ? AppVersion.tag
          : (await PackageInfo.fromPlatform()).version;
      final release = await widget.releaseService.checkForUpdate(
        currentVersion: version,
      );
      if (!mounted) return;
      setState(() {
        _version = version;
        _release = release;
        _checking = false;
      });
    } on Exception {
      // Silent fallback: still display whatever version we could resolve.
      if (!mounted) return;
      setState(() => _checking = false);
    }
  }

  Future<void> _openRelease(Uri uri) async {
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        _showOpenError();
      }
    } on PlatformException {
      if (mounted) {
        _showOpenError();
      }
    }
  }

  void _showOpenError() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Impossible d’ouvrir la page GitHub.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) => SizedBox(
        width: constraints.maxWidth < 420 ? constraints.maxWidth : 420,
        child: Card(
          elevation: _release == null ? 0 : 1,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_version case final version?)
                  Text(
                    'Version $version',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: _release == null ? colors.primary : null,
                    ),
                  ),
                Text(AppVersion.channelLabel, textAlign: TextAlign.center),
                if (_checking) ...[
                  const SizedBox(height: 8),
                  const Text('Recherche de mise à jour…'),
                ] else if (_release case final release?) ...[
                  const SizedBox(height: 12),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nouvelle version disponible ${release.tagName}',
                            style: TextStyle(
                              color: colors.onSecondaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => _openRelease(release.releaseUri),
                            icon: const Icon(Icons.open_in_new),
                            label: const Text('Voir la release GitHub'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
