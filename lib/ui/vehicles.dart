import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/format.dart';
import '../logic/mileage.dart';
import '../models/vehicle.dart';
import '../state/app_scope.dart';
import 'theme.dart';
import 'widgets/bits.dart';

IconData vehicleIcon(VehicleType type) => switch (type) {
      VehicleType.car => Icons.directions_car_rounded,
      VehicleType.bike => Icons.two_wheeler_rounded,
      VehicleType.scooter => Icons.moped_rounded,
      VehicleType.truck => Icons.local_shipping_rounded,
    };

/// The active vehicle's name as a big, tappable title that opens the garage.
class VehicleSwitcherTitle extends StatelessWidget {
  const VehicleSwitcherTitle({super.key, this.style});

  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final v = AppScope.of(context).activeVehicle;
    return Pressable(
      onTap: () => showGarageSheet(context),
      child: Semantics(
        button: true,
        label: 'Vehicle: ${v.name}. Tap to switch or add a vehicle.',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(vehicleIcon(v.type), size: 30, color: TankfulColors.of(context).good),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                v.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style ?? theme.textTheme.headlineLarge,
              ),
            ),
            Icon(Icons.expand_more_rounded, color: theme.colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// One-tap switching between vehicles. Hidden when there is only one.
class VehicleChips extends StatelessWidget {
  const VehicleChips({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (state.vehicles.length < 2) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final c = TankfulColors.of(context);
    final accentFill = theme.brightness == Brightness.dark
        ? theme.colorScheme.primary
        : theme.colorScheme.primaryContainer;
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        children: [
          for (final v in state.vehicles) ...[
            Pressable(
              onTap: () {
                HapticFeedback.selectionClick();
                state.selectVehicle(v.id);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  color: v.id == state.activeVehicle.id
                      ? accentFill
                      : theme.colorScheme.surfaceContainerHigh,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      vehicleIcon(v.type),
                      size: 18,
                      color: v.id == state.activeVehicle.id
                          ? c.onAccent
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      v.name,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: v.id == state.activeVehicle.id
                            ? c.onAccent
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          IconButton.filledTonal(
            tooltip: 'Add a vehicle',
            onPressed: () => showVehicleEditor(context),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
    );
  }
}

/// The garage: switch, review and add vehicles.
Future<void> showGarageSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => const _GarageSheet(),
  );
}

class _GarageSheet extends StatelessWidget {
  const _GarageSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = AppScope.of(context);
    final fmt = Fmt(state.settings);
    final c = TankfulColors.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your garage', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(
              'Each vehicle keeps its own log and its own mileage.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final v in state.vehicles)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: v.id == state.activeVehicle.id
                            ? theme.colorScheme.surfaceContainerHighest
                            : theme.colorScheme.surfaceContainer,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            state.selectVehicle(v.id);
                            Navigator.pop(context);
                          },
                          leading: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: c.good.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(vehicleIcon(v.type), color: c.good),
                          ),
                          title: Text(v.name, style: theme.textTheme.titleMedium),
                          subtitle: Text(_summary(state.reportFor(v.id), fmt, v)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (v.id == state.activeVehicle.id)
                                Icon(Icons.check_circle_rounded, color: c.good),
                              IconButton(
                                tooltip: 'Edit ${v.name}',
                                icon: const Icon(Icons.edit_rounded),
                                onPressed: () => showVehicleEditor(context, vehicle: v),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final added = await showVehicleEditor(context);
                  if (added && context.mounted) Navigator.pop(context);
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add a vehicle'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _summary(MileageReport r, Fmt fmt, Vehicle v) {
    final count = r.fillUps.length;
    if (count == 0) return '${v.type.label} · no fill-ups yet';
    final fills = '$count fill-up${count == 1 ? '' : 's'}';
    final latest = r.latest;
    if (latest == null) return '${v.type.label} · $fills';
    return '${fmt.efficiencyWithUnit(latest.kmPerL)} · $fills';
  }
}

/// Add (vehicle == null) or edit a vehicle. Returns true when something was
/// saved or deleted.
Future<bool> showVehicleEditor(BuildContext context, {Vehicle? vehicle}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _VehicleEditor(vehicle: vehicle),
  );
  return result ?? false;
}

class _VehicleEditor extends StatefulWidget {
  const _VehicleEditor({this.vehicle});

  final Vehicle? vehicle;

  @override
  State<_VehicleEditor> createState() => _VehicleEditorState();
}

class _VehicleEditorState extends State<_VehicleEditor> {
  late final _name = TextEditingController(text: widget.vehicle?.name ?? '');
  late VehicleType _type = widget.vehicle?.type ?? VehicleType.car;
  bool _tried = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    setState(() => _tried = true);
    if (name.isEmpty) return;
    final state = AppScope.read(context);
    final v = widget.vehicle;
    if (v == null) {
      await state.addVehicle(name, _type);
    } else {
      await state.updateVehicle(v.copyWith(name: name, type: _type));
    }
    HapticFeedback.mediumImpact();
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    final state = AppScope.read(context);
    final v = widget.vehicle!;
    final count = state.reportFor(v.id).fillUps.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${v.name}?'),
        content: Text(count == 0
            ? 'This vehicle has no fill-ups.'
            : 'Its $count fill-up${count == 1 ? '' : 's'} will be deleted too. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    await state.deleteVehicle(v.id);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = AppScope.of(context);
    final editing = widget.vehicle != null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(editing ? 'Edit vehicle' : 'Add a vehicle', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 16),
              TextField(
                controller: _name,
                autofocus: !editing,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
                decoration: InputDecoration(
                  labelText: 'Name',
                  hintText: switch (_type) {
                    VehicleType.car => 'Daily driver, Family SUV...',
                    VehicleType.bike => 'Weekend bike, Commuter...',
                    VehicleType.scooter => 'City scooter...',
                    VehicleType.truck => 'Work truck...',
                  },
                  errorText: _tried && _name.text.trim().isEmpty ? 'Give it a name' : null,
                ),
              ),
              const SizedBox(height: 16),
              Text('Type', style: theme.textTheme.titleSmall),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in VehicleType.values)
                    ChoiceChip(
                      avatar: Icon(
                        vehicleIcon(t),
                        size: 18,
                        color: _type == t
                            ? TankfulColors.of(context).onAccent
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      label: Text(t.label),
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _type == t
                            ? TankfulColors.of(context).onAccent
                            : theme.colorScheme.onSurface,
                      ),
                      selected: _type == t,
                      showCheckmark: false,
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        setState(() => _type = t);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _save,
                  child: Text(editing ? 'Save' : 'Add to garage'),
                ),
              ),
              if (editing && state.vehicles.length > 1) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: _delete,
                    style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Delete vehicle'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
