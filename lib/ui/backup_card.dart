import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/format.dart';
import '../sync/backup_scope.dart';
import '../sync/backup_service.dart';
import 'theme.dart';

/// Turns backup on and reports problems. Returns true when it ended synced.
Future<bool> connectDriveBackup(BuildContext context, BackupService backup) async {
  final messenger = ScaffoldMessenger.of(context);
  final ok = await backup.connect();
  final msg = backup.message;
  if (!ok && msg != null) {
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  } else if (ok) {
    HapticFeedback.mediumImpact();
    messenger.showSnackBar(const SnackBar(
      content: Text('Backed up to your Google Drive. It stays in sync from now on.'),
    ));
  }
  return ok;
}

/// The "Backup & sync" card in Settings.
class BackupCard extends StatelessWidget {
  const BackupCard({super.key});

  @override
  Widget build(BuildContext context) {
    final backup = BackupScope.maybeOf(context);
    final theme = Theme.of(context);
    final c = TankfulColors.of(context);
    if (backup == null) return const SizedBox.shrink();

    final status = backup.status;
    if (status == BackupStatus.unavailable) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.cloud_off_rounded),
          title: const Text('Google Drive backup'),
          subtitle: const Text(
            "This build doesn't include Google sign-in yet "
            '(setup: docs/GOOGLE_DRIVE_SETUP.md). Meanwhile, use Export below to keep a copy.',
          ),
          contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        ),
      );
    }

    if (status == BackupStatus.off || (status == BackupStatus.signingIn && !backup.enabled)) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.cloud_upload_rounded, color: c.info),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Back up to Google Drive', style: theme.textTheme.titleMedium)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Keeps your log safe if you uninstall or change phones. Stored privately in a '
                'hidden folder of your own Drive that only Tankful can read.',
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: backup.isBusy ? null : () => connectDriveBackup(context, backup),
                icon: backup.isBusy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : const Icon(Icons.login_rounded),
                label: const Text('Sign in with Google'),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: backup.isBusy ? null : () => _deleteAccount(context, backup),
                child: const Text('Delete account'),
              ),
            ],
          ),
        ),
      );
    }

    final (IconData icon, Color color, String title, String? detail) = switch (status) {
      BackupStatus.syncing || BackupStatus.signingIn => (
          Icons.sync_rounded,
          c.info,
          'Syncing…',
          null,
        ),
      BackupStatus.upToDate => (
          Icons.cloud_done_rounded,
          c.good,
          backup.lastSyncAt == null ? 'Backed up' : 'Backed up ${Fmt.ago(backup.lastSyncAt!)}',
          null,
        ),
      BackupStatus.offline => (
          Icons.cloud_queue_rounded,
          theme.colorScheme.onSurfaceVariant,
          'Waiting for a connection',
          'Your changes are saved on this phone and will back up when you are online.',
        ),
      BackupStatus.needsSignIn => (
          Icons.lock_clock_rounded,
          c.warn,
          'Sign in again to keep backing up',
          backup.message,
        ),
      _ => (Icons.error_outline_rounded, theme.colorScheme.error, 'Backup needs attention', backup.message),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (backup.isBusy)
                  const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.6))
                else
                  Icon(icon, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      if (backup.email != null)
                        Text(
                          'Google Drive · ${backup.email}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (detail != null) ...[
              const SizedBox(height: 10),
              Text(detail, style: theme.textTheme.bodyMedium?.copyWith(color: color)),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              children: [
                if (status == BackupStatus.needsSignIn)
                  TextButton.icon(
                    onPressed: () => connectDriveBackup(context, backup),
                    icon: const Icon(Icons.login_rounded),
                    label: const Text('Sign in'),
                  )
                else
                  TextButton.icon(
                    onPressed: backup.isBusy ? null : backup.sync,
                    icon: const Icon(Icons.sync_rounded),
                    label: Text(status == BackupStatus.error ? 'Try again' : 'Sync now'),
                  ),
                TextButton.icon(
                  onPressed: backup.isBusy || status == BackupStatus.needsSignIn
                      ? null
                      : () => showRestorePoints(context, backup),
                  icon: const Icon(Icons.history_rounded),
                  label: const Text('Restore points'),
                ),
                TextButton.icon(
                  onPressed: backup.isBusy ? null : () => _turnOff(context, backup),
                  icon: const Icon(Icons.cloud_off_rounded),
                  label: const Text('Turn off'),
                ),
                TextButton.icon(
                  onPressed: backup.isBusy ? null : () => _deleteAccount(context, backup),
                  icon: const Icon(Icons.person_off_outlined),
                  label: const Text('Delete account'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> _turnOff(BuildContext context, BackupService backup) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Turn off Drive backup?'),
        content: const Text(
          'Tankful stops syncing and gives up its access to your Drive. The backup already in '
          'your Drive stays there; signing in again later restores and merges it.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep on')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Turn off')),
        ],
      ),
    );
    if (ok == true) await backup.disconnect();
  }

  static Future<void> _deleteAccount(BuildContext context, BackupService backup) async {
    final signedIn = backup.enabled;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your Tankful account?'),
        content: Text(
          signedIn
              ? 'This deletes the Google sign-in Tankful uses for backup and removes the backup '
                  'in your Google Drive. The fill-up log on this phone stays. This cannot be undone.'
              : 'Sign in with the Google account you used for backup. Tankful then deletes that '
                  'account and the backup in your Google Drive. The fill-up log on this phone stays. '
                  'This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await backup.deleteAccount();
    if (deleted) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Your Tankful account and Drive backup were deleted.'),
      ));
    } else if (backup.message != null) {
      messenger.showSnackBar(SnackBar(content: Text(backup.message!)));
    }
  }
}

/// Dated copies in Drive; picking one rolls the log back to that day.
Future<void> showRestorePoints(BuildContext context, BackupService backup) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: FutureBuilder(
        future: backup.restorePoints(),
        builder: (context, snap) {
          final theme = Theme.of(context);
          final points = snap.data;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Restore points', style: theme.textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  'Tankful keeps a copy of your log in Drive for each of the last 7 days you used it. '
                  'Restoring one undoes later changes on this phone and in Drive.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                if (snap.hasError)
                  Text("Couldn't load restore points. Check your connection and try again.",
                      style: TextStyle(color: theme.colorScheme.error))
                else if (points == null)
                  const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
                else if (points.isEmpty)
                  const Text('No restore points yet. The first one is made at your next sync.')
                else
                  for (final p in points)
                    ListTile(
                      leading: const Icon(Icons.event_available_rounded),
                      title: Text(Fmt.longDate(DateTime.parse(p.day))),
                      trailing: const Icon(Icons.restore_rounded),
                      onTap: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final nav = Navigator.of(context);
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: Text('Restore ${Fmt.shortDate(DateTime.parse(p.day))}?'),
                            content: const Text(
                              'Your log goes back to how it was that day. Changes made since are '
                              'undone on this phone and in Drive.',
                            ),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                              TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Restore')),
                            ],
                          ),
                        );
                        if (confirmed != true) return;
                        nav.pop();
                        try {
                          await backup.restoreFrom(p);
                          messenger.showSnackBar(SnackBar(
                            content: Text('Restored your log to ${Fmt.shortDate(DateTime.parse(p.day))}.'),
                          ));
                        } catch (_) {
                          messenger.showSnackBar(const SnackBar(
                            content: Text("Couldn't restore. Check your connection and try again."),
                          ));
                        }
                      },
                    ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
