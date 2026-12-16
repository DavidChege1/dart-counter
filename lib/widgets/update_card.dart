import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../update/app_updater.dart';

/// Offers a newer version of the app. Takes up no space when there isn't one.
class UpdateCard extends StatelessWidget {
  const UpdateCard({super.key});

  @override
  Widget build(BuildContext context) {
    final updater = context.watch<AppUpdater>();
    final release = updater.release;
    if (updater.status == UpdateStatus.none || release == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final downloading = updater.status == UpdateStatus.downloading;
    final (title, detail) = switch (updater.status) {
      UpdateStatus.downloading => (
        'Downloading version ${release.version}',
        '${(updater.progress * 100).floor()}%. Keep the app open.',
      ),
      UpdateStatus.ready => (
        'Version ${release.version} is ready',
        'Your games and groups stay as they are.',
      ),
      UpdateStatus.failed => (
        'The update didn\'t work',
        'Check your internet and that your phone has space, then try again.',
      ),
      _ => (
        'Version ${release.version} is out',
        'It\'s ${(release.size / (1024 * 1024)).ceil()} MB, so Wi-Fi is best.',
      ),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(detail),
            const SizedBox(height: 12),
            if (downloading) ...[
              LinearProgressIndicator(value: updater.progress),
              const SizedBox(height: 4),
              TextButton(onPressed: updater.cancel, child: const Text('Cancel')),
            ] else
              Wrap(
                spacing: 8,
                children: [
                  switch (updater.status) {
                    UpdateStatus.ready => FilledButton(
                      onPressed: updater.install,
                      child: const Text('Install'),
                    ),
                    UpdateStatus.failed => FilledButton(
                      onPressed: updater.download,
                      child: const Text('Try again'),
                    ),
                    _ => FilledButton(onPressed: updater.download, child: const Text('Update')),
                  },
                  TextButton(onPressed: updater.later, child: const Text('Later')),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
