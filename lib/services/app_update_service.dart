import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:url_launcher/url_launcher.dart';

import '../main.dart';

class RemoteAppVersion {
  const RemoteAppVersion({
    required this.version,
    required this.buildNumber,
    required this.apkUrl,
    this.releaseNotes,
  });

  final String version;
  final int buildNumber;
  final String apkUrl;
  final String? releaseNotes;

  factory RemoteAppVersion.fromJson(Map<String, dynamic> json) {
    return RemoteAppVersion(
      version: (json['version'] as String?)?.trim() ?? '',
      buildNumber: json['buildNumber'] is int
          ? json['buildNumber'] as int
          : int.tryParse(json['buildNumber']?.toString() ?? '') ?? 0,
      apkUrl: (json['apkUrl'] as String?)?.trim() ?? '',
      releaseNotes: (json['releaseNotes'] as String?)?.trim(),
    );
  }
}

class AppUpdateService {
  AppUpdateService._();

  static const String versionCheckUrl =
      'https://bdewev18-droid.github.io/Dice-throne-Solo/version.json';

  static const String playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.bdewev18.dicethronesolo';

  static bool _dialogShownThisSession = false;
  static AppUpdateInfo? _cachedPlayUpdateInfo;

  /// Checks Google Play Store for an available update on Android.
  static Future<RemoteAppVersion?> checkUpdate() async {
    if (kIsWeb) return null;
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final info = await InAppUpdate.checkForUpdate().timeout(
        const Duration(seconds: 5),
      );
      if (info.updateAvailability == UpdateAvailability.updateAvailable) {
        _cachedPlayUpdateInfo = info;
        return RemoteAppVersion(
          version: 'Play Store',
          buildNumber: info.availableVersionCode ?? (appBuildNumber + 1),
          apkUrl: playStoreUrl,
        );
      }
    } catch (_) {
      // Ignore if Play Store API is unavailable (e.g., local sideload / offline)
    }
    return null;
  }

  /// Legacy GitHub Releases check (kept unused for reference).
  static Future<RemoteAppVersion?> checkLegacyGitHubUpdate() async {
    if (kIsWeb) return null;
    if (defaultTargetPlatform != TargetPlatform.android) return null;

    try {
      final uri = Uri.parse('$versionCheckUrl?t=${DateTime.now().millisecondsSinceEpoch}');
      final response = await http.get(uri).timeout(const Duration(seconds: 4));
      if (response.statusCode != 200) return null;

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final remote = RemoteAppVersion.fromJson(json);

      if (remote.buildNumber > appBuildNumber && remote.apkUrl.isNotEmpty) {
        return remote;
      }
    } catch (_) {
      // Échec silencieux si pas de réseau
    }
    return null;
  }

  /// Vérifie et affiche la popin de mise à jour au lancement si nécessaire.
  static Future<void> checkAndPrompt(BuildContext context) async {
    if (_dialogShownThisSession) return;
    final update = await checkUpdate();
    if (update == null || !context.mounted) return;
    _dialogShownThisSession = true;
    await promptUpdate(context, update);
  }

  /// Triggers the official Google Play In-App Update dialog (with Play Store fallback).
  static Future<void> promptUpdate(
    BuildContext context,
    RemoteAppVersion update,
  ) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final info = _cachedPlayUpdateInfo ?? await InAppUpdate.checkForUpdate();
      if (info.updateAvailability == UpdateAvailability.updateAvailable) {
        if (info.immediateUpdateAllowed) {
          await InAppUpdate.performImmediateUpdate();
          return;
        }
        if (info.flexibleUpdateAllowed) {
          final result = await InAppUpdate.startFlexibleUpdate();
          if (result == AppUpdateResult.success) {
            await InAppUpdate.completeFlexibleUpdate();
          }
          return;
        }
      }
    } catch (_) {
      // Fallback to Play Store listing if In-App Update fails
    }
    final uri = Uri.parse(playStoreUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
