import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:pub_semver/pub_semver.dart';

/// App version/channel metadata. Override at build time with
/// `--dart-define=APP_VERSION=x.y.z --dart-define=APP_RELEASE_CHANNEL=beta`.
class AppVersion {
  static const tag = String.fromEnvironment('APP_VERSION');
  static const _releaseChannel = String.fromEnvironment(
    'APP_RELEASE_CHANNEL',
    defaultValue: 'released',
  );

  static String get channel => kDebugMode ? 'debug' : _releaseChannel;

  static String get channelLabel => switch (channel) {
    'released' => 'Release stable',
    'pre-release' => 'Pre-release',
    'alpha' => 'Alpha',
    'beta' => 'Beta',
    'rc' => 'Release candidate',
    'development' => 'Développement',
    'debug' => 'Debug',
    _ => channel,
  };
}

class GitHubRelease {
  const GitHubRelease({required this.tagName, required this.version});

  final String tagName;
  final Version version;

  Uri get releaseUri {
    final repository = AppVersionInfo.repository;
    return Uri.parse(
      'https://github.com/$repository/releases/tag/${Uri.encodeComponent(tagName)}',
    );
  }
}

/// Repository coordinates, overridable with
/// `--dart-define=APP_REPOSITORY=owner/name`. When empty, update checks are
/// skipped silently.
class AppVersionInfo {
  static const repository = String.fromEnvironment('APP_REPOSITORY');
}

/// Checks GitHub `releases/latest` against the installed version.
/// Returns `null` when the app is up to date, when the repository has no
/// release yet (empty repo → 404), or when no repository is configured.
class VersionUpdateService {
  const VersionUpdateService({this.client});

  final http.Client? client;

  Future<GitHubRelease?> checkForUpdate({
    required String currentVersion,
  }) async {
    final repository = AppVersionInfo.repository;
    if (repository.isEmpty) return null;

    final uri = Uri.https(
      'api.github.com',
      '/repos/$repository/releases/latest',
    );
    final response = await (client?.get ?? http.get)(
      uri,
      headers: const {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'my_zip',
        'X-GitHub-Api-Version': '2022-11-28',
      },
    ).timeout(const Duration(seconds: 10));

    // 404 = repository exists but has no release yet (e.g. empty repo).
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw Exception('GitHub returned HTTP ${response.statusCode}.');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> || decoded['tag_name'] is! String) {
      throw const FormatException('GitHub returned an invalid release.');
    }

    final tagName = decoded['tag_name'] as String;
    final latestVersion = _parseTag(tagName);
    final installedVersion = _parseTag(currentVersion);
    if (latestVersion <= installedVersion) {
      return null;
    }

    return GitHubRelease(tagName: tagName, version: latestVersion);
  }

  Version _parseTag(String tag) {
    final normalizedTag = tag.startsWith('v') ? tag.substring(1) : tag;
    return Version.parse(normalizedTag);
  }
}
