import 'package:material_ui/material_ui.dart';

import 'backup_service.dart';

/// Makes the [BackupService] available to widgets. Optional: tests and
/// previews can run without one.
class BackupScope extends InheritedNotifier<BackupService> {
  const BackupScope({super.key, required BackupService service, required super.child})
      : super(notifier: service);

  static BackupService? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BackupScope>()?.notifier;
}
