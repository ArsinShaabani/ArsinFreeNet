import 'dart:io';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/app_controller.dart';
import '../../services/updater/app_updater_service.dart';

class UpdateDialog extends StatefulWidget {
  final AppController controller;
  final AppUpdateInfo info;

  const UpdateDialog({
    super.key,
    required this.controller,
    required this.info,
  });

  static Future<void> show(
    BuildContext context,
    AppController controller,
    AppUpdateInfo info,
  ) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => UpdateDialog(controller: controller, info: info),
    );
  }

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  bool _isDownloading = false;
  bool _isInstalling = false;
  bool _needsPermissionRetry = false;
  bool _cancelled = false;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String? _error;
  File? _downloadedFile;

  Future<void> _startDownloadAndInstall() async {
    if (widget.info.directAssetUrl == null) {
      final uri = Uri.tryParse(widget.info.releasePageUrl);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (mounted) Navigator.of(context).pop();
      return;
    }

    setState(() {
      _isDownloading = true;
      _cancelled = false;
      _error = null;
      _receivedBytes = 0;
      _totalBytes = widget.info.assetSizeBytes;
    });

    try {
      final file = await widget.controller.downloadUpdate(
        widget.info,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _receivedBytes = received;
            if (total > 0) _totalBytes = total;
          });
        },
        isCancelled: () => _cancelled,
      );

      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _downloadedFile = file;
      });

      await _launchInstall(file);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _isInstalling = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _launchInstall(File file) async {
    setState(() {
      _isInstalling = true;
      _needsPermissionRetry = false;
      _error = null;
    });

    final outcome = await widget.controller.installDownloadedUpdate(file);
    if (!mounted) return;

    if (outcome == InstallOutcome.permissionRequired) {
      setState(() {
        _isInstalling = false;
        _needsPermissionRetry = true;
      });
    } else if (outcome == InstallOutcome.launchedInstaller) {
      setState(() => _isInstalling = false);
      if (Platform.isAndroid) {
        Navigator.of(context).pop();
      }
    } else {
      setState(() {
        _isInstalling = false;
        _error = widget.controller.settings.isPersian
            ? 'اجرای نصاب با خطا مواجه شد. می‌توانید فایل را مستقیم از گیت‌هاب نصب کنید.'
            : 'Could not launch installer automatically. You can open GitHub Releases.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isFa = widget.controller.settings.isPersian;
    final info = widget.info;
    final progress = (_totalBytes > 0)
        ? (_receivedBytes / _totalBytes).clamp(0.0, 1.0)
        : null;
    final percentText = progress != null
        ? '${(progress * 100).toStringAsFixed(0)}%'
        : '';

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.connectedEmerald.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.system_update_rounded,
              color: AppTheme.connectedEmerald,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isFa ? 'نسخه جدید آماده نصب است!' : 'New Update Available!',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'v${info.currentVersion}  →  v${info.latestVersion}',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    color: AppTheme.connectedEmerald,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (info.assetName != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryIndigo.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.file_download_outlined,
                        size: 18,
                        color: AppTheme.primaryIndigo,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          info.assetName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (info.assetSizeBytes > 0)
                        Text(
                          Formatters.formatBytes(
                            info.assetSizeBytes,
                            persian: isFa,
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.accentCyan,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),

              if (info.releaseNotes.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  isFa ? 'تغییرات این نسخه:' : 'What\'s new:',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    info.releaseNotes.trim(),
                    style: const TextStyle(fontSize: 12.5, height: 1.5),
                  ),
                ),
              ],

              if (_isDownloading) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      isFa ? 'در حال دانلود...' : 'Downloading...',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    Text(
                      isFa ? Formatters.toPersianDigits(percentText) : percentText,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppTheme.connectedEmerald,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${Formatters.formatBytes(_receivedBytes, persian: isFa)}'
                  '${_totalBytes > 0 ? ' / ${Formatters.formatBytes(_totalBytes, persian: isFa)}' : ''}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],

              if (_isInstalling) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isFa
                            ? 'در حال آماده‌سازی و اجرای نصاب...'
                            : 'Preparing & launching installer...',
                      ),
                    ),
                  ],
                ),
              ],

              if (_needsPermissionRetry) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.warningAmber.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    isFa
                        ? 'لطفاً مجوز «نصب برنامه‌های ناشناس» را برای ArsinFreeNet فعال کنید و سپس دکمه «نصب نسخه دانلودشده» را بزنید.'
                        : 'Please enable "Install unknown apps" for ArsinFreeNet, then tap "Install Downloaded APK".',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.warningAmber,
                    ),
                  ),
                ),
              ],

              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: AppTheme.dangerRose,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (_isDownloading)
          TextButton(
            onPressed: () {
              _cancelled = true;
            },
            child: Text(isFa ? 'لغو دانلود' : 'Cancel Download'),
          )
        else ...[
          TextButton(
            onPressed: _isInstalling ? null : () => Navigator.of(context).pop(),
            child: Text(isFa ? 'بعداً' : 'Later'),
          ),
          if (_downloadedFile != null)
            FilledButton.icon(
              onPressed: _isInstalling
                  ? null
                  : () => _launchInstall(_downloadedFile!),
              icon: const Icon(Icons.install_mobile_rounded),
              label: Text(
                isFa ? 'نصب نسخه دانلودشده' : 'Install Now',
              ),
            )
          else
            FilledButton.icon(
              onPressed: _isInstalling ? null : _startDownloadAndInstall,
              icon: const Icon(Icons.download_rounded),
              label: Text(
                isFa ? 'دانلود و نصب' : 'Download & Install',
              ),
            ),
        ],
      ],
    );
  }
}
