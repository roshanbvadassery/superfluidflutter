import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart'
    show Icons, MaterialLocalizations, TimeOfDay;

import 'buttons.dart';
import 'theme.dart';

/// A column of values that spins under the finger.
class LiquidWheelPicker extends StatefulWidget {
  /// Creates a wheel over [labels].
  const LiquidWheelPicker({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.loop = false,
    this.semanticLabel,
    this.height = 180,
    this.showBand = true,
    this.alignment = Alignment.center,
  }) : assert(labels.length > 0);

  /// The values.
  final List<String> labels;

  /// Index of the centered value.
  final int selectedIndex;

  /// Called as values pass the center.
  final ValueChanged<int> onChanged;

  /// Whether the values repeat forever, as minutes on a clock do.
  final bool loop;

  /// The accessible name.
  final String? semanticLabel;

  /// Height of the wheel.
  final double height;

  /// Whether to mark the center row. Turn it off when several wheels share
  /// one band.
  final bool showBand;

  /// Alignment of each label.
  final Alignment alignment;

  @override
  State<LiquidWheelPicker> createState() => _LiquidWheelPickerState();
}

class _LiquidWheelPickerState extends State<LiquidWheelPicker> {
  late final FixedExtentScrollController _scroll = FixedExtentScrollController(
    initialItem: widget.selectedIndex,
  );
  late int _index = widget.selectedIndex;
  bool _syncing = false;

  @override
  void didUpdateWidget(LiquidWheelPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex == _index) return;
    // Follow an outside change, but never fight a finger.
    _index = widget.selectedIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || !_scroll.hasClients) return;
      final n = widget.labels.length;
      var target = _index;
      if (widget.loop) {
        final now = _scroll.selectedItem;
        var delta = (_index - now) % n;
        if (delta > n / 2) delta -= n;
        target = now + delta;
      }
      _syncing = true;
      await _scroll.animateToItem(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
      _syncing = false;
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _changed(int raw) {
    final i = raw % widget.labels.length;
    if (_syncing || i == _index) return;
    _index = i;
    LiquidTheme.of(context).selectionFeedback();
    widget.onChanged(i);
    setState(() {});
  }

  void _nudge(int by) => _scroll.animateToItem(
    _scroll.selectedItem + by,
    duration: const Duration(milliseconds: 200),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final n = widget.labels.length;
    String? at(int i) =>
        widget.loop ? widget.labels[i % n] : widget.labels.elementAtOrNull(i);
    final children = [
      for (final label in widget.labels)
        Align(
          alignment: widget.alignment,
          child: Text(label, maxLines: 1, style: style.text(21)),
        ),
    ];
    final previous = widget.loop || _index > 0;
    final next = widget.loop || _index < n - 1;
    return Semantics(
      container: true,
      label: widget.semanticLabel,
      value: widget.labels[_index],
      increasedValue: next ? at(_index + 1) : null,
      decreasedValue: previous ? at((_index - 1) % n) : null,
      onIncrease: next ? () => _nudge(1) : null,
      onDecrease: previous ? () => _nudge(-1) : null,
      excludeSemantics: true,
      child: SizedBox(
        height: widget.height,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (widget.showBand) const LiquidWheelBand(),
            ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x00000000),
                  Color(0xff000000),
                  Color(0xff000000),
                  Color(0x00000000),
                ],
                stops: [0, 0.38, 0.62, 1],
              ).createShader(rect),
              child: ListWheelScrollView.useDelegate(
                controller: _scroll,
                itemExtent: 36,
                diameterRatio: 1.35,
                squeeze: 1.05,
                physics: const FixedExtentScrollPhysics(),
                onSelectedItemChanged: _changed,
                childDelegate: widget.loop
                    ? ListWheelChildLoopingListDelegate(children: children)
                    : ListWheelChildListDelegate(children: children),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The capsule behind the selected row of one or more wheels.
class LiquidWheelBand extends StatelessWidget {
  /// Creates a band.
  const LiquidWheelBand({super.key});

  @override
  Widget build(BuildContext context) => Container(
    height: 38,
    decoration: BoxDecoration(
      color: Color(LiquidTheme.of(context).dark ? 0x3d767680 : 0x1f767680),
      borderRadius: BorderRadius.circular(19),
    ),
  );
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Wheels for a time of day, in the device's 12 or 24-hour format.
class LiquidTimePicker extends StatelessWidget {
  /// Creates a time picker.
  const LiquidTimePicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.minuteInterval = 1,
    this.use24HourFormat,
    this.hourLabel = 'Hour',
    this.minuteLabel = 'Minute',
  }) : assert(minuteInterval > 0 && 60 % minuteInterval == 0);

  /// The current time.
  final TimeOfDay value;

  /// Called with the new time.
  final ValueChanged<TimeOfDay> onChanged;

  /// Minutes between choices. Must divide 60.
  final int minuteInterval;

  /// Overrides the device's clock format.
  final bool? use24HourFormat;

  /// Accessible name of the hour wheel.
  final String hourLabel;

  /// Accessible name of the minute wheel.
  final String minuteLabel;

  @override
  Widget build(BuildContext context) {
    final words = MaterialLocalizations.of(context);
    final full = use24HourFormat ?? MediaQuery.alwaysUse24HourFormatOf(context);
    final pm = value.hour >= 12;
    void hour(int h) => onChanged(value.replacing(hour: h));
    return Stack(
      alignment: Alignment.center,
      children: [
        const LiquidWheelBand(),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: Row(
              children: [
                Expanded(
                  child: LiquidWheelPicker(
                    semanticLabel: hourLabel,
                    showBand: false,
                    loop: true,
                    labels: full
                        ? [for (var h = 0; h < 24; h++) _two(h)]
                        : [for (var h = 0; h < 12; h++) '${h == 0 ? 12 : h}'],
                    selectedIndex: full ? value.hour : value.hour % 12,
                    onChanged: (i) => hour(full ? i : i + (pm ? 12 : 0)),
                  ),
                ),
                Expanded(
                  child: LiquidWheelPicker(
                    semanticLabel: minuteLabel,
                    showBand: false,
                    loop: true,
                    labels: [
                      for (var m = 0; m < 60; m += minuteInterval) _two(m),
                    ],
                    selectedIndex: value.minute ~/ minuteInterval,
                    onChanged: (i) =>
                        onChanged(value.replacing(minute: i * minuteInterval)),
                  ),
                ),
                if (!full)
                  Expanded(
                    child: LiquidWheelPicker(
                      showBand: false,
                      labels: [
                        words.anteMeridiemAbbreviation,
                        words.postMeridiemAbbreviation,
                      ],
                      selectedIndex: pm ? 1 : 0,
                      onChanged: (i) => hour(value.hour % 12 + i * 12),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Wheels for a duration of up to 23:59:59.
class LiquidTimerPicker extends StatelessWidget {
  /// Creates a duration picker.
  const LiquidTimerPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.showSeconds = true,
    this.units = const ['hr', 'min', 'sec'],
  }) : assert(units.length == 3);

  /// The current duration.
  final Duration value;

  /// Called with the new duration.
  final ValueChanged<Duration> onChanged;

  /// Whether to offer seconds.
  final bool showSeconds;

  /// Unit names after each wheel.
  final List<String> units;

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final parts = [
      value.inHours.clamp(0, 23),
      value.inMinutes % 60,
      showSeconds ? value.inSeconds % 60 : 0,
    ];
    return Stack(
      alignment: Alignment.center,
      children: [
        const LiquidWheelBand(),
        Row(
          children: [
            for (var i = 0; i < (showSeconds ? 3 : 2); i++)
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: LiquidWheelPicker(
                        semanticLabel: units[i],
                        showBand: false,
                        alignment: Alignment.centerRight,
                        labels: [
                          for (var n = 0; n < (i == 0 ? 24 : 60); n++) '$n',
                        ],
                        selectedIndex: parts[i],
                        onChanged: (n) {
                          final next = [...parts]..[i] = n;
                          onChanged(
                            Duration(
                              hours: next[0],
                              minutes: next[1],
                              seconds: next[2],
                            ),
                          );
                        },
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(start: 6),
                        child: ExcludeSemantics(
                          child: Text(
                            units[i],
                            maxLines: 1,
                            style: style.text(15, weight: FontWeight.w500),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// A month grid for choosing one day.
///
/// Dates are calendar days in the caller's local time. Their time of day is
/// ignored, and [onChanged] reports midnight.
class LiquidCalendar extends StatefulWidget {
  /// Creates a calendar.
  LiquidCalendar({
    super.key,
    required this.selected,
    required this.onChanged,
    DateTime? firstDate,
    DateTime? lastDate,
    this.today,
  }) : firstDate = firstDate ?? DateTime(1900),
       lastDate = lastDate ?? DateTime(2100, 12, 31);

  /// The chosen day.
  final DateTime? selected;

  /// Called with the new day.
  final ValueChanged<DateTime> onChanged;

  /// The earliest day that can be chosen.
  final DateTime firstDate;

  /// The latest day that can be chosen.
  final DateTime lastDate;

  /// The day drawn as today. Defaults to the device's date.
  final DateTime? today;

  @override
  State<LiquidCalendar> createState() => _LiquidCalendarState();
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

class _LiquidCalendarState extends State<LiquidCalendar> {
  late DateTime _month = _start();
  int _direction = 1;

  DateTime get _today => _day(widget.today ?? DateTime.now());

  DateTime _start() {
    var d = widget.selected ?? _today;
    if (d.isBefore(widget.firstDate)) d = widget.firstDate;
    if (d.isAfter(widget.lastDate)) d = widget.lastDate;
    return DateTime(d.year, d.month);
  }

  @override
  void didUpdateWidget(LiquidCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.selected;
    if (next == null || next == oldWidget.selected) return;
    final month = DateTime(next.year, next.month);
    if (month != _month) {
      _direction = month.isAfter(_month) ? 1 : -1;
      _month = month;
    }
  }

  bool _canGo(int by) {
    final target = DateTime(_month.year, _month.month + by);
    return by < 0
        ? !DateTime(
            target.year,
            target.month + 1,
            0,
          ).isBefore(_day(widget.firstDate))
        : !target.isAfter(_day(widget.lastDate));
  }

  void _go(int by) {
    if (!_canGo(by)) return;
    LiquidTheme.of(context).selectionFeedback();
    setState(() {
      _direction = by;
      _month = DateTime(_month.year, _month.month + by);
    });
  }

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final words = MaterialLocalizations.of(context);
    final first = words.firstDayOfWeekIndex;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    Widget arrow(int by, IconData icon, String label) => LiquidPressable(
      semanticLabel: label,
      haptics: false,
      onPressed: _canGo(by) ? () => _go(by) : null,
      child: Icon(icon, size: 28, color: style.accent),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                words.formatMonthYear(_month),
                style: style.text(18, weight: FontWeight.w600),
              ),
            ),
            arrow(
              -1,
              rtl ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
              words.previousMonthTooltip,
            ),
            arrow(
              1,
              rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
              words.nextMonthTooltip,
            ),
          ],
        ),
        ExcludeSemantics(
          child: Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Center(
                    child: Text(
                      words.narrowWeekdays[(first + i) % 7],
                      style: style.text(
                        13,
                        weight: FontWeight.w600,
                        color: style.muted,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        GestureDetector(
          excludeFromSemantics: true,
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v.abs() > 200) _go((v < 0) != rtl ? 1 : -1);
          },
          child: ClipRect(
            child: AnimatedSwitcher(
              duration: Duration(milliseconds: style.reducedMotion ? 0 : 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final incoming = child.key == ValueKey(_month);
                final side = (incoming ? 1.0 : -1.0) * _direction;
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween(
                      begin: Offset(rtl ? -side : side, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: _grid(style, words, first),
            ),
          ),
        ),
      ],
    );
  }

  Widget _grid(LiquidStyle style, MaterialLocalizations words, int first) {
    final month = _month;
    final lead = (month.weekday % 7 - first) % 7;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final selected = widget.selected == null ? null : _day(widget.selected!);
    // Always six rows, so the sheet keeps its height between months.
    return Column(
      key: ValueKey(month),
      children: [
        for (var week = 0; week < 6; week++)
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: _cell(
                    style,
                    words,
                    week * 7 + i - lead + 1,
                    days,
                    month,
                    selected,
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _cell(
    LiquidStyle style,
    MaterialLocalizations words,
    int number,
    int days,
    DateTime month,
    DateTime? selected,
  ) {
    if (number < 1 || number > days) return const SizedBox(height: 42);
    final date = DateTime(month.year, month.month, number);
    final enabled =
        !date.isBefore(_day(widget.firstDate)) &&
        !date.isAfter(_day(widget.lastDate));
    final chosen = date == selected;
    final today = date == _today;
    void choose() {
      style.selectionFeedback();
      widget.onChanged(date);
    }

    return Semantics(
      container: true,
      button: true,
      selected: chosen,
      enabled: enabled,
      label: words.formatFullDate(date),
      excludeSemantics: true,
      onTap: enabled ? choose : null,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? choose : null,
          child: SizedBox(
            height: 42,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: chosen
                      ? style.prominent
                      : style.prominent.withValues(alpha: 0),
                ),
                child: Text(
                  '$number',
                  textScaler: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: 1.4),
                  style: style.text(
                    17,
                    weight: chosen || today ? FontWeight.w600 : FontWeight.w400,
                    color: chosen
                        ? const Color(0xffffffff)
                        : !enabled
                        ? style.ink.withValues(alpha: 0.28)
                        : today
                        ? style.accent
                        : style.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
