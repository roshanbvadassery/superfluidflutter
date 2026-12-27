import 'package:material_ui/material_ui.dart';
import 'package:superfluidflutter/superfluidflutter.dart';

import 'store.dart';

/// Edits [task], or a new one due on [due]. Completes with null on cancel.
Future<Task?> showTaskSheet(
  BuildContext context, {
  required String id,
  Task? task,
  DateTime? due,
}) => showLiquidSheet<Task>(
  context: context,
  builder: (_) => _TaskForm(id: id, task: task, due: due),
);

class _TaskForm extends StatefulWidget {
  const _TaskForm({required this.id, this.task, this.due});

  final String id;
  final Task? task;
  final DateTime? due;

  @override
  State<_TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends State<_TaskForm> {
  late final _title = TextEditingController(text: widget.task?.title);
  late final _notes = TextEditingController(text: widget.task?.notes);
  late DateTime? _date = _initial == null ? null : dayOf(_initial!);
  late TimeOfDay? _time = widget.task?.timed ?? false
      ? TimeOfDay.fromDateTime(_initial!)
      : null;
  late bool _flagged = widget.task?.flagged ?? false;

  DateTime? get _initial => widget.task == null ? widget.due : widget.task!.due;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    final date = _date, time = _time;
    Navigator.of(context).pop(
      Task(
        id: widget.id,
        title: title,
        notes: _notes.text.trim(),
        due: date == null
            ? null
            : DateTime(
                date.year,
                date.month,
                date.day,
                time?.hour ?? 0,
                time?.minute ?? 0,
              ),
        timed: date != null && time != null,
        flagged: _flagged,
        done: widget.task?.done ?? false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.task == null ? 'New task' : 'Edit task',
          style: style.text(22, weight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        LiquidTextField(
          controller: _title,
          autofocus: widget.task == null,
          placeholder: 'What needs doing?',
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 10),
        LiquidTextField(
          controller: _notes,
          placeholder: 'Notes',
          maxLines: 3,
          minLines: 1,
        ),
        const SizedBox(height: 8),
        SettingRow(
          label: 'Flag',
          child: LiquidSwitch(
            value: _flagged,
            semanticLabel: 'Flag',
            activeColor: const Color(0xffff9500),
            onChanged: (v) => setState(() => _flagged = v),
          ),
        ),
        SettingRow(
          label: 'Due date',
          child: LiquidSwitch(
            value: _date != null,
            semanticLabel: 'Due date',
            onChanged: (v) => setState(() {
              _date = v ? dayOf(DateTime.now()) : null;
              if (!v) _time = null;
            }),
          ),
        ),
        _Reveal(
          visible: _date != null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LiquidCalendar(
                selected: _date,
                onChanged: (d) => setState(() => _date = d),
              ),
              SettingRow(
                label: 'Time',
                child: LiquidSwitch(
                  value: _time != null,
                  semanticLabel: 'Time',
                  onChanged: (v) => setState(
                    () =>
                        _time = v ? const TimeOfDay(hour: 9, minute: 0) : null,
                  ),
                ),
              ),
              _Reveal(
                visible: _time != null,
                child: LiquidTimePicker(
                  value: _time ?? const TimeOfDay(hour: 9, minute: 0),
                  onChanged: (t) => setState(() => _time = t),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ValueListenableBuilder(
          valueListenable: _title,
          builder: (context, value, _) => LiquidButton(
            label: widget.task == null ? 'Add task' : 'Save',
            emphasis: LiquidEmphasis.prominent,
            expand: true,
            onPressed: value.text.trim().isEmpty ? null : _save,
          ),
        ),
      ],
    );
  }
}

/// A label with a control at the end.
class SettingRow extends StatelessWidget {
  const SettingRow({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: ExcludeSemantics(
          child: Text(label, style: LiquidTheme.of(context).text(17)),
        ),
      ),
      child,
    ],
  );
}

class _Reveal extends StatelessWidget {
  const _Reveal({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: const Duration(milliseconds: 280),
    curve: Curves.easeOutCubic,
    alignment: Alignment.topCenter,
    child: visible ? child : const SizedBox(width: double.infinity),
  );
}
