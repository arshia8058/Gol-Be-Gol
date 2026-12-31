import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/store.dart';
import '../data/updater.dart';

/// Shows the update dialog for [release]: changelog, download with
/// progress + cancel, SHA-256 verification, then the system installer.
Future<void> showUpdateDialog(BuildContext context, AppRelease release) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UpdateDialog(release: release),
  );
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.release});
  final AppRelease release;
  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  double? _progress;
  String? _error;
  bool _verifying = false;
  Completer<void>? _cancel;

  Future<void> _download() async {
    final app = context.app;
    setState(() {
      _progress = 0;
      _error = null;
      _verifying = false;
    });
    _cancel = Completer<void>();
    try {
      final file = await updater.download(
        widget.release,
        onProgress: (p) {
          if (!mounted) return;
          setState(() {
            _progress = p;
            _verifying = p >= 1;
          });
        },
        cancelToken: _cancel!.future,
      );
      if (!mounted) return;
      final started = await updater.install(file);
      if (!mounted) return;
      if (started) {
        Navigator.of(context).pop();
      } else {
        setState(() {
          _progress = null;
          _verifying = false;
          _error = app.s.installPermissionNote;
        });
      }
    } on UpdateCancelledException {
      if (!mounted) return;
      setState(() {
        _progress = null;
        _verifying = false;
      });
    } on UpdateVerifyException {
      if (!mounted) return;
      setState(() {
        _progress = null;
        _verifying = false;
        _error = app.s.updateVerifyFailed;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _progress = null;
        _verifying = false;
        _error = app.s.updateDownloadFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.s;
    final release = widget.release;
    final downloading = _progress != null;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: context.greenSoft,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(Icons.system_update_rounded, color: context.accentText),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.updateAvailable,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${s.version} ${digits(release.version, fa: app.fa)}',
                  style: TextStyle(fontSize: 12.5, color: context.muted),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (release.notes.isNotEmpty) ...[
              Text(
                s.changelog,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 180),
                child: SingleChildScrollView(
                  child: Text(
                    release.notes,
                    style: TextStyle(fontSize: 13, color: context.muted),
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (downloading) ...[
              LinearProgressIndicator(
                value: _verifying ? null : _progress,
                minHeight: 8,
                borderRadius: BorderRadius.circular(6),
                backgroundColor: context.surface2,
                color: context.accentFill,
              ),
              const SizedBox(height: 8),
              Text(
                _verifying
                    ? s.verifying
                    : '${s.downloading} ${digits((_progress! * 100).round(), fa: app.fa)}٪'
                          .replaceAll('٪', app.fa ? '٪' : '%'),
                style: TextStyle(fontSize: 12.5, color: context.muted),
              ),
            ],
            if (_error != null)
              Text(
                _error!,
                style: const TextStyle(fontSize: 13, color: GColors.liveRed),
              ),
          ],
        ),
      ),
      actions: [
        if (downloading)
          TextButton(
            onPressed: () {
              if (!(_cancel?.isCompleted ?? true)) _cancel!.complete();
            },
            child: Text(s.cancel),
          )
        else ...[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(s.later),
          ),
          FilledButton.icon(
            onPressed: _download,
            icon: const Icon(Icons.download_rounded, size: 18),
            label: Text(s.downloadUpdate),
          ),
        ],
      ],
    );
  }
}
