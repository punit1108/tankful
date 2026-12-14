import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/format.dart';
import '../logic/mileage.dart';
import '../models/fill_up.dart';
import '../models/settings.dart';
import '../models/units.dart';
import '../models/vehicle.dart';
import '../state/app_scope.dart';
import '../state/app_state.dart';
import 'navigation.dart';
import 'theme.dart';
import 'vehicles.dart';
import 'widgets/bits.dart';
import 'widgets/rolling_number.dart';

/// The form behind the home-screen widget: odometer + fuel, with everything
/// else tucked away. Built for one hand at the pump.
class RefuelScreen extends StatefulWidget {
  const RefuelScreen({super.key, this.editId});

  static const route = '/refuel';

  /// Guards against stacking two forms when the widget is tapped twice.
  static bool isOpen = false;

  final String? editId;

  @override
  State<RefuelScreen> createState() => _RefuelScreenState();
}

class _RefuelScreenState extends State<RefuelScreen> {
  final _odo = TextEditingController();
  final _vol = TextEditingController();
  final _cost = TextEditingController();
  final _note = TextEditingController();
  final _volFocus = FocusNode();

  late String _id;
  late String _vehicleId;
  FillUp? _editing;
  DateTime _date = DateTime.now();
  bool _full = true;
  bool _missed = false;
  bool _showMore = false;
  bool _submitted = false;
  bool _saving = false;
  bool _initialised = false;

  @override
  void initState() {
    super.initState();
    RefuelScreen.isOpen = true;
    for (final c in [_odo, _vol, _cost]) {
      c.addListener(_onChanged);
    }
  }

  void _onChanged() => setState(() {});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;
    // A lingering "saved" message from the last fill-up would cover Save.
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    final state = AppScope.read(context);
    final s = state.settings;
    _editing = widget.editId == null ? null : state.byId(widget.editId!);
    _id = _editing?.id ?? AppState.newId();
    _vehicleId = state.vehicleById(_editing?.vehicleId ?? '')?.id ?? state.activeVehicle.id;
    final e = _editing;
    if (e != null) {
      _odo.text = _plain(s.distanceUnit.fromKm(e.odometerKm), 1);
      _vol.text = _plain(s.volumeUnit.fromLitres(e.volumeL), 3);
      if (e.totalCost != null) _cost.text = _plain(e.totalCost!, 2);
      _note.text = e.note ?? '';
      _date = e.date;
      _full = e.isFullTank;
      _missed = e.missedPrevious;
      _showMore = e.totalCost != null || e.missedPrevious || (e.note?.isNotEmpty ?? false);
    }
  }

  @override
  void dispose() {
    RefuelScreen.isOpen = false;
    for (final c in [_odo, _vol, _cost, _note]) {
      c.dispose();
    }
    _volFocus.dispose();
    super.dispose();
  }

  static String _plain(double v, int decimals) {
    var s = v.toStringAsFixed(decimals);
    if (s.contains('.')) s = s.replaceFirst(RegExp(r'\.?0+$'), '');
    return s;
  }

  // ---- Parsing and validation -------------------------------------------

  AppSettings get _settings => AppScope.of(context).settings;

  double? get _odoKm {
    final v = Fmt.parse(_odo.text);
    return v == null || v <= 0 ? null : _settings.distanceUnit.toKm(v);
  }

  double? get _volL {
    final v = Fmt.parse(_vol.text);
    if (v == null || v <= 0) return null;
    final l = _settings.volumeUnit.toLitres(v);
    return l > 1000 ? null : l;
  }

  double? get _costValue => Fmt.parse(_cost.text);

  String? _odoError(List<FillUp> existing, Fmt fmt) {
    final text = _odo.text.trim();
    if (text.isEmpty) return _submitted ? 'Enter the odometer reading' : null;
    final v = Fmt.parse(text);
    if (v == null) return "That doesn't look like a number";
    if (v <= 0) return 'Must be more than zero';
    final problem = OdometerCheck.check(
      existing,
      odometerKm: _settings.distanceUnit.toKm(v),
      date: _date,
      excludingId: _id,
    );
    if (problem == null) return null;
    final n = problem.neighbour;
    final reading = '${fmt.odometer(n.odometerKm)} ${_settings.distanceUnit.symbol}';
    return problem.isPrevious
        ? 'Must be above $reading (your ${Fmt.shortDate(n.date)} reading)'
        : 'Must be below $reading (your later ${Fmt.shortDate(n.date)} reading)';
  }

  String? _volError() {
    final text = _vol.text.trim();
    if (text.isEmpty) return _submitted ? 'Enter how much fuel you added' : null;
    final v = Fmt.parse(text);
    if (v == null) return "That doesn't look like a number";
    if (v <= 0) return 'Must be more than zero';
    if (_settings.volumeUnit.toLitres(v) > 1000) return 'That is a lot of fuel. Check the units?';
    return null;
  }

  String? _costError() {
    if (_cost.text.trim().isEmpty) return null;
    final v = _costValue;
    return v == null || v < 0 ? 'Enter an amount, or leave it blank' : null;
  }

  FillUp? _candidate(List<FillUp> existing, Fmt fmt) {
    final odo = _odoKm, vol = _volL;
    if (odo == null || vol == null) return null;
    if (_odoError(existing, fmt) != null || _costError() != null) return null;
    return FillUp(
      id: _id,
      vehicleId: _vehicleId,
      date: _date,
      odometerKm: odo,
      volumeL: vol,
      isFullTank: _full,
      missedPrevious: _missed,
      totalCost: _cost.text.trim().isEmpty ? null : _costValue,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    );
  }

  /// The reading just before this one in time, for "since last fill".
  FillUp? _previous(List<FillUp> existing) {
    FillUp? prev;
    for (final f in existing) {
      if (f.id == _id || f.date.isAfter(_date)) continue;
      if (prev == null || f.date.isAfter(prev.date)) prev = f;
    }
    return prev;
  }

  // ---- Actions ----------------------------------------------------------

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1990),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_date));
    if (!mounted) return;
    setState(() {
      _date = DateTime(d.year, d.month, d.day, t?.hour ?? _date.hour, t?.minute ?? _date.minute);
    });
  }

  Future<void> _save() async {
    final state = AppScope.read(context);
    final fmt = Fmt(state.settings);
    final existing = state.reportFor(_vehicleId).fillUps;
    setState(() => _submitted = true);
    final candidate = _candidate(existing, fmt);
    if (candidate == null || _volError() != null) {
      HapticFeedback.heavyImpact();
      return;
    }
    setState(() => _saving = true);
    final preview = MileageCalculator.preview(existing, candidate);
    await state.upsert(candidate);
    // Show the vehicle you just fuelled on the dashboard.
    await state.selectVehicle(_vehicleId);
    HapticFeedback.mediumImpact();
    if (!mounted) return;
    Navigator.of(context).pop();
    _showSaveFeedback(preview, state.settings, edited: _editing != null);
  }

  Future<void> _delete() async {
    final state = AppScope.read(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this fill-up?'),
        content: const Text('Your mileage will be recalculated without it.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final removed = await state.delete(_id);
    if (!mounted) return;
    Navigator.of(context).pop();
    final ctx = rootNavigatorKey.currentContext;
    if (removed == null || ctx == null || !ctx.mounted) return;
    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
      content: const Text('Fill-up deleted'),
      action: SnackBarAction(label: 'Undo', onPressed: () => state.upsert(removed)),
    ));
  }

  // ---- UI ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = AppScope.of(context);
    final s = state.settings;
    final fmt = Fmt(s);
    final existing = state.reportFor(_vehicleId).fillUps;
    final candidate = _candidate(existing, fmt);
    final preview = candidate == null ? null : MileageCalculator.preview(existing, candidate);
    final prev = _previous(existing);
    final odoKm = _odoKm;
    final sincePrev = (odoKm != null && prev != null) ? odoKm - prev.odometerKm : null;

    Widget? odoHelper;
    if (sincePrev != null && sincePrev > 0) {
      odoHelper = TrendChip(better: null, label: '+${fmt.distance(sincePrev)} since ${Fmt.shortDate(prev!.date)}', dense: true);
    } else if (prev != null) {
      odoHelper = Text(
        'Last reading: ${fmt.odometer(prev.odometerKm)} ${s.distanceUnit.symbol} on ${Fmt.shortDate(prev.date)}',
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(_editing == null ? 'Log a fill-up' : 'Edit fill-up'),
        actions: [
          if (_editing != null)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: _delete,
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                if (state.vehicles.length > 1) ...[
                  _VehiclePicker(
                    selected: _vehicleId,
                    enabled: _editing == null,
                    onChanged: (id) => setState(() => _vehicleId = id),
                  ),
                  const SizedBox(height: 20),
                ],
                _BigNumberField(
                  label: 'Odometer',
                  controller: _odo,
                  unit: s.distanceUnit.symbol,
                  hint: prev == null ? 'e.g. 24512' : fmt.odometer(prev.odometerKm + 1),
                  autofocus: _editing == null,
                  error: _odoError(existing, fmt),
                  helper: odoHelper,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _volFocus.requestFocus(),
                ),
                const SizedBox(height: 20),
                _BigNumberField(
                  label: 'Fuel added',
                  controller: _vol,
                  focusNode: _volFocus,
                  unit: s.volumeUnit.symbol,
                  hint: s.volumeUnit == VolumeUnit.liters ? 'e.g. 35.4' : 'e.g. 9.35',
                  error: _volError(),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: true,
                        icon: Icon(Icons.local_gas_station_rounded),
                        label: Text('Filled to the brim'),
                      ),
                      ButtonSegment(
                        value: false,
                        icon: Icon(Icons.water_drop_outlined),
                        label: Text('Partial'),
                      ),
                    ],
                    selected: {_full},
                    onSelectionChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() => _full = v.first);
                    },
                  ),
                ),
                const SizedBox(height: 20),
                AnimatedSize(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: _PreviewCard(
                    preview: preview,
                    isFull: _full,
                    vehicleType: state.vehicleById(_vehicleId)?.type ?? VehicleType.car,
                    hasInputs: _odo.text.isNotEmpty && _vol.text.isNotEmpty,
                    fmt: fmt,
                  ),
                ),
                const SizedBox(height: 20),
                _MoreDetails(
                  expanded: _showMore,
                  onToggle: () => setState(() => _showMore = !_showMore),
                  children: [
                    ListTile(
                      leading: const Icon(Icons.event_rounded),
                      title: Text(Fmt.longDate(_date)),
                      subtitle: Text(Fmt.time(_date)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _pickDate,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: TextField(
                        controller: _cost,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]'))],
                        decoration: InputDecoration(
                          labelText: 'Total paid (optional)',
                          prefixText: s.currencySymbol.isEmpty ? null : '${s.currencySymbol} ',
                          errorText: _costError(),
                          helperText: (_costValue != null && _volL != null && _costError() == null)
                              ? '= ${fmt.pricePerVolume(_costValue!, _volL!)}'
                              : 'Unlocks running cost per ${s.distanceUnit.symbol}',
                        ),
                      ),
                    ),
                    SwitchListTile(
                      value: _missed,
                      onChanged: (v) => setState(() => _missed = v),
                      title: const Text('I skipped logging a fill-up before this'),
                      subtitle: const Text(
                        "We won't measure across the gap, so your average stays honest.",
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: TextField(
                        controller: _note,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Note (optional)',
                          hintText: 'Highway trip, new tyres, A/C on...',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Pressable(
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.check_rounded),
                    label: Text(_editing == null ? 'Save fill-up' : 'Save changes'),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Logging for": which vehicle this fill-up belongs to.
class _VehiclePicker extends StatelessWidget {
  const _VehiclePicker({required this.selected, required this.enabled, required this.onChanged});

  final String selected;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = AppScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'LOGGING FOR',
            style: theme.textTheme.labelMedium?.copyWith(
              letterSpacing: 1.6,
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final v in state.vehicles)
              ChoiceChip(
                avatar: Icon(
                  vehicleIcon(v.type),
                  size: 18,
                  color: v.id == selected
                      ? TankfulColors.of(context).onAccent
                      : theme.colorScheme.onSurfaceVariant,
                ),
                label: Text(v.name),
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: v.id == selected
                      ? TankfulColors.of(context).onAccent
                      : theme.colorScheme.onSurface,
                ),
                selected: v.id == selected,
                showCheckmark: false,
                onSelected: enabled
                    ? (_) {
                        HapticFeedback.selectionClick();
                        onChanged(v.id);
                      }
                    : null,
              ),
          ],
        ),
      ],
    );
  }
}

class _BigNumberField extends StatelessWidget {
  const _BigNumberField({
    required this.label,
    required this.controller,
    required this.unit,
    required this.hint,
    this.focusNode,
    this.autofocus = false,
    this.error,
    this.helper,
    this.textInputAction,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String unit;
  final String hint;
  final bool autofocus;
  final String? error;
  final Widget? helper;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = TankfulColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            label.toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(
              letterSpacing: 1.6,
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        TextField(
          controller: controller,
          focusNode: focusNode,
          autofocus: autofocus,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: textInputAction,
          onSubmitted: onSubmitted,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]'))],
          style: theme.textTheme.displaySmall?.copyWith(
            fontFeatures: TankfulTheme.tabular,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: theme.textTheme.displaySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
            ),
            suffixText: unit,
            suffixStyle: theme.textTheme.titleLarge?.copyWith(color: c.good),
            errorText: error,
            errorMaxLines: 2,
            contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          ),
        ),
        if (helper != null && error == null)
          Padding(padding: const EdgeInsets.only(top: 10, left: 4), child: helper),
      ],
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.preview,
    required this.isFull,
    required this.hasInputs,
    required this.fmt,
    required this.vehicleType,
  });

  final FillUpPreview? preview;
  final bool isFull;
  final bool hasInputs;
  final Fmt fmt;
  final VehicleType vehicleType;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = TankfulColors.of(context);
    final p = preview;
    final segment = p?.segment;

    Widget content;
    if (p == null) {
      content = _hint(
        context,
        Icons.speed_rounded,
        hasInputs ? 'Almost there. Check the fields above.' : 'Enter your odometer and fuel to see this tank\'s mileage.',
      );
    } else if (!isFull) {
      content = _hint(
        context,
        Icons.water_drop_outlined,
        'Partial top-up. Its fuel gets added to your next full tank, so nothing is lost.',
      );
    } else if (segment == null) {
      content = _hint(
        context,
        Icons.flag_rounded,
        'This full tank starts the clock. Your number appears after the next full fill-up.',
      );
    } else {
      final vs = p.vsPreviousAverage;
      final kmPerL = segment.kmPerL;
      // What's believable depends on the vehicle: 45 km/L is normal for a bike.
      final implausible = !vehicleType.isPlausible(kmPerL);
      content = Column(
        key: const ValueKey('result'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'THIS TANK',
            style: theme.textTheme.labelMedium?.copyWith(
              letterSpacing: 1.6,
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                flex: 3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      RollingNumber(
                        fmt.efficiency(kmPerL),
                        style: theme.textTheme.displayMedium!,
                        duration: const Duration(milliseconds: 500),
                        rollFromZero: false,
                      ),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(fmt.efficiencyUnit, style: theme.textTheme.titleMedium?.copyWith(
                          color: c.good,
                          fontFamily: TankfulTheme.display,
                          fontWeight: FontWeight.w700,
                        )),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                flex: 2,
                child: Align(
                  alignment: Alignment.bottomRight,
                  child: p.isNewBest
                      ? const TrendChip(better: true, label: 'New best', dense: true)
                      : vs == null
                          ? const SizedBox.shrink()
                          : TrendChip(
                              better: vs.abs() < 0.01 ? null : vs > 0,
                              label: '${Fmt.percent(vs)} vs avg',
                              dense: true,
                            ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${fmt.distance(segment.distanceKm)} on ${fmt.volume(segment.fuelL)}',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          if (implausible) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, size: 18, color: c.warn),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'That is unusually ${kmPerL > vehicleType.maxPlausibleKmPerL ? 'high' : 'low'} for a ${vehicleType.label.toLowerCase()}. Double-check the odometer and fuel.',
                    style: theme.textTheme.bodySmall?.copyWith(color: c.warn),
                  ),
                ),
              ],
            ),
          ],
        ],
      );
    }

    return Card(
      color: theme.colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: content,
        ),
      ),
    );
  }

  Widget _hint(BuildContext context, IconData icon, String text) {
    final theme = Theme.of(context);
    return Row(
      key: ValueKey(text),
      children: [
        Icon(icon, color: TankfulColors.of(context).info),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          )),
        ),
      ],
    );
  }
}

class _MoreDetails extends StatelessWidget {
  const _MoreDetails({required this.expanded, required this.onToggle, required this.children});

  final bool expanded;
  final VoidCallback onToggle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Column(
        children: [
          ListTile(
            onTap: onToggle,
            leading: const Icon(Icons.tune_rounded),
            title: const Text('More details'),
            subtitle: const Text('Date, price, skipped fill-ups, notes'),
            trailing: AnimatedRotation(
              turns: expanded ? 0.5 : 0,
              duration: const Duration(milliseconds: 250),
              child: Icon(Icons.expand_more_rounded, color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: expanded
                ? Column(children: [const Divider(), ...children])
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

// ---- After saving -------------------------------------------------------

void _showSaveFeedback(FillUpPreview p, AppSettings settings, {required bool edited}) {
  final ctx = rootNavigatorKey.currentContext;
  if (ctx == null) return;
  if (p.segment != null && !edited) {
    showModalBottomSheet<void>(
      context: ctx,
      isScrollControlled: true,
      builder: (_) => ResultSheet(preview: p, settings: settings),
    );
    return;
  }
  final saved = p.after.fillUps;
  final msg = edited
      ? 'Fill-up updated. Numbers recalculated.'
      : saved.length == 1
          ? 'First fill-up logged. The clock is running.'
          : 'Saved. It counts toward your next full tank.';
  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(msg)));
}

/// The payoff moment after logging a tank that produced a number.
class ResultSheet extends StatelessWidget {
  const ResultSheet({super.key, required this.preview, required this.settings});

  final FillUpPreview preview;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = TankfulColors.of(context);
    final fmt = Fmt(settings);
    final segment = preview.segment!;
    final vs = preview.vsPreviousAverage;
    final (title, chip) = switch ((preview.isNewBest, vs)) {
      (true, _) => (
          'Great Scott! A new personal best.',
          const TrendChip(better: true, label: 'Personal best'),
        ),
      (_, null) => (
          'Your first number is in. The clock is officially running.',
          null,
        ),
      (_, final v?) when v >= 0.03 => (
          'Better than your average. Smooth operator.',
          TrendChip(better: true, label: '${Fmt.percent(v)} better than avg'),
        ),
      (_, final v?) when v <= -0.08 => (
          'Thirstier than usual. It happens to the best of us.',
          TrendChip(better: false, label: '${Fmt.percent(v)} worse than avg'),
        ),
      (_, final v?) => (
          'Right on your average. Steady as she goes.',
          TrendChip(better: v.abs() < 0.01 ? null : v > 0, label: '${Fmt.percent(v)} vs avg'),
        ),
    };
    final cost = segment.end.totalCost;
    return Stack(
      children: [
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'THIS TANK',
                  style: theme.textTheme.labelMedium?.copyWith(
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                RollingNumber(
                  fmt.efficiency(segment.kmPerL),
                  style: theme.textTheme.displayLarge!.copyWith(fontSize: 76),
                ),
                const SizedBox(height: 6),
                Text(fmt.efficiencyUnit, style: theme.textTheme.titleLarge?.copyWith(color: c.good)),
                const SizedBox(height: 14),
                ?chip,
                const SizedBox(height: 18),
                Text(title, textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(
                  [
                    '${fmt.distance(segment.distanceKm)} on ${fmt.volume(segment.fuelL)}',
                    if (cost != null) fmt.pricePerVolume(cost, segment.end.volumeL),
                  ].join(' · '),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(preview.isNewBest ? 'Do it again' : 'Nice'),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (preview.isNewBest)
          Positioned.fill(
            child: ConfettiBurst(colors: [c.good, c.info, c.warn, Colors.white]),
          ),
      ],
    );
  }
}
