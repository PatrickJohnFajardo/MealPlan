import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

/// Checks Firestore (`app_config/android_update`) for an approved Android APK
/// update and prompts the user to download and install it.
class UpdateService {
  static bool _checkedThisSession = false;

  static Future<void> checkForUpdate(BuildContext context) async {
    if (_checkedThisSession || kIsWeb || !Platform.isAndroid) return;
    _checkedThisSession = true;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('android_update')
          .get();

      if (!doc.exists || doc.data() == null) return;
      final data = doc.data()!;

      final approved = data['approved'] == true;
      final apkUrl = (data['apkUrl'] as String?)?.trim() ?? '';
      final remoteVersionCode = (data['versionCode'] as num?)?.toInt() ?? 0;
      final remoteVersionName =
          (data['versionName'] as String?)?.trim() ?? 'New Version';
      final releaseNotes = (data['releaseNotes'] as String?)?.trim() ?? '';
      final forceUpdate = data['forceUpdate'] == true;

      if (!approved || apkUrl.isEmpty || remoteVersionCode <= 0) return;

      final parsedUri = Uri.tryParse(apkUrl);
      if (parsedUri == null || parsedUri.scheme.toLowerCase() != 'https') {
        debugPrint('UpdateService: Rejected non-HTTPS apkUrl');
        return;
      }

      final packageInfo = await PackageInfo.fromPlatform();
      final currentBuildNumber = int.tryParse(packageInfo.buildNumber) ?? 0;

      if (remoteVersionCode <= currentBuildNumber) return;
      if (!context.mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: !forceUpdate,
        builder: (dialogContext) => _UpdateDialog(
          versionName: remoteVersionName,
          releaseNotes: releaseNotes,
          apkUrl: apkUrl,
          forceUpdate: forceUpdate,
        ),
      );
    } catch (e) {
      debugPrint('UpdateService check failed: $e');
    }
  }
}

class _UpdateDialog extends StatefulWidget {
  final String versionName;
  final String releaseNotes;
  final String apkUrl;
  final bool forceUpdate;

  const _UpdateDialog({
    required this.versionName,
    required this.releaseNotes,
    required this.apkUrl,
    required this.forceUpdate,
  });

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool _downloading = false;
  String _statusText = '';
  double? _progress;
  String? _errorText;

  Future<void> _startDownload() async {
    setState(() {
      _downloading = true;
      _errorText = null;
      _progress = 0;
      _statusText = 'Starting download...';
    });

    final client = http.Client();
    try {
      final request = http.Request('GET', Uri.parse(widget.apkUrl));
      final response = await client.send(request);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('HTTP ${response.statusCode}');
      }

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/foodie_update.apk');
      if (await file.exists()) {
        await file.delete();
      }

      final totalBytes = response.contentLength ?? 0;
      int receivedBytes = 0;
      final sink = file.openWrite();

      await for (final chunk in response.stream) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (mounted && totalBytes > 0) {
          final pct = (receivedBytes / totalBytes).clamp(0.0, 1.0);
          setState(() {
            _progress = pct;
            _statusText = 'Downloading... ${(pct * 100).toStringAsFixed(0)}%';
          });
        }
      }

      await sink.flush();
      await sink.close();

      if (!mounted) return;
      setState(() {
        _progress = 1.0;
        _statusText = 'Opening installer...';
      });

      final result = await OpenFilex.open(
        file.path,
        type: 'application/vnd.android.package-archive',
      );

      if (!mounted) return;
      if (result.type != ResultType.done) {
        setState(() {
          _downloading = false;
          _errorText = 'Could not open installer: ${result.message}';
        });
      } else {
        setState(() {
          _downloading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _errorText = 'Update failed: $e';
      });
    } finally {
      client.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.forceUpdate && !_downloading,
      child: AlertDialog(
        title: Text('Update Available (${widget.versionName})'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.releaseNotes.isNotEmpty) ...[
              Text(widget.releaseNotes),
              const SizedBox(height: 12),
            ] else ...[
              const Text('A new version of Foodie is ready to install.'),
              const SizedBox(height: 12),
            ],
            if (_downloading) ...[
              LinearProgressIndicator(value: _progress),
              const SizedBox(height: 8),
              Text(_statusText, style: Theme.of(context).textTheme.bodySmall),
            ],
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
        actions: [
          if (!widget.forceUpdate && !_downloading)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Later'),
            ),
          if (!_downloading)
            FilledButton(
              onPressed: _startDownload,
              child: Text(_errorText != null ? 'Retry' : 'Update Now'),
            ),
        ],
      ),
    );
  }
}
