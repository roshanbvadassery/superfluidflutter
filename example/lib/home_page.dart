import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:superfluidflutter/superfluidflutter.dart';

import 'settings_sheet.dart';
import 'store.dart';
import 'task_sheet.dart';
import 'wallpaper.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.store});

  final TodoStore store;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _scroll = ScrollController();
  final _query = TextEditingController();
  TaskFilter _filter = TaskFilter.today;
  bool _searching = false;
  Task? _removed;
  Timer? _undo;

  TodoStore get store => widget.store;

  @override
  void dispose() {
    _undo?.cancel();
    _scroll.dispose();
    _query.dispose();
    super.dispose();
  }

  void _select(int index) {
    setState(() => _filter = TaskFilter.values[index]);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _toTop(int _) {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
    );
  }

  void _toggleSearch() => setState(() {
    _searching = !_searching;
    _query.clear();
  });

  Future<void> _edit(BuildContext context, [Task? task]) async {
    final now = DateTime.now();
    final result = await showTaskSheet(
      context,
      id: task?.id ?? store.newId(),
      task: task,
      // A task added from Today should appear there.
      due: switch (_filter) {
        TaskFilter.today => dayOf(now),
        TaskFilter.upcoming => DateTime(now.year, now.month, now.day + 1),
        _ => null,
      },
    );
    if (result != null) store.put(result);
  }

  void _remove(Task task) {
    store.remove(task);
    _undo?.cancel();
    setState(() => _removed = task);
    _undo = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _removed = null);
    });
  }

  void _restore() {
    _undo?.cancel();
    store.put(_removed!);
    setState(() => _removed = null);
  }

  @override
  Widget build(BuildContext context) {
    final tasks = store.view(_filter, query: _query.text);
    final padding = MediaQuery.paddingOf(context);
    final header = padding.top + (_searching ? 142 : 84);
    return AnnotatedRegion(
      value: store.look.scene.darkSky
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: false,
        // The inner host gives the task cards their glass. The outer host sees
        // the cards too, so the dock and header refract them as they scroll.
        body: LiquidGlassHost(
          backdrop: LiquidGlassHost(
            backdrop: Wallpaper(store.look.scene, scroll: _scroll),
            child: _TaskList(
              controller: _scroll,
              tasks: tasks,
              clear: store.look.clear,
              filter: _filter,
              searching: _query.text.trim().isNotEmpty,
              padding: EdgeInsets.fromLTRB(
                16,
                header,
                16,
                padding.bottom + 110,
              ),
              onToggle: (t) => store.put(t.copyWith(done: !t.done)),
              onFlag: (t) => store.put(t.copyWith(flagged: !t.flagged)),
              onEdit: _edit,
              onRemove: _remove,
            ),
          ),
          child: Builder(
            builder: (context) => Stack(
              children: [
                Positioned(top: 0, left: 0, right: 0, child: _header(context)),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: _removed == null
                            ? const SizedBox.shrink()
                            : _UndoBar(task: _removed!, onUndo: _restore),
                      ),
                      LiquidDock(
                        items: [
                          LiquidDockItem(
                            icon: Icons.wb_sunny_outlined,
                            selectedIcon: Icons.wb_sunny_rounded,
                            label: 'Today',
                            badge: switch (store.count(TaskFilter.today)) {
                              0 => null,
                              > 99 => '99+',
                              final n => '$n',
                            },
                          ),
                          const LiquidDockItem(
                            icon: Icons.calendar_month_outlined,
                            selectedIcon: Icons.calendar_month_rounded,
                            label: 'Upcoming',
                          ),
                          const LiquidDockItem(
                            icon: Icons.inbox_outlined,
                            selectedIcon: Icons.inbox_rounded,
                            label: 'All',
                          ),
                          const LiquidDockItem(
                            icon: Icons.check_circle_outline_rounded,
                            selectedIcon: Icons.check_circle_rounded,
                            label: 'Done',
                          ),
                        ],
                        selectedIndex: _filter.index,
                        onSelected: _select,
                        onReselect: _toTop,
                        actionIcon: Icons.add_rounded,
                        searchLabel: 'Add task',
                        onSearch: () => _edit(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final style = LiquidTheme.of(context);
    return SafeArea(
      bottom: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 652),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(
              children: [
                Row(
                  children: [
                    LiquidGlass(
                      radius: 26,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 9,
                        ),
                        child: Semantics(
                          header: true,
                          child: Text(
                            _filter.title,
                            style: style.text(26, weight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    // Fused at the top, pulled apart once the list scrolls.
                    _Splitting(
                      scroll: _scroll,
                      actions: [
                        LiquidToolbarAction(
                          icon: _searching
                              ? Icons.close_rounded
                              : Icons.search_rounded,
                          label: _searching ? 'Close search' : 'Search',
                          onPressed: _toggleSearch,
                        ),
                        LiquidToolbarAction(
                          icon: Icons.tune_rounded,
                          label: 'Appearance',
                          onPressed: () => showSettingsSheet(context, store),
                        ),
                      ],
                    ),
                  ],
                ),
                if (_searching)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: LiquidSearchField(
                      controller: _query,
                      autofocus: true,
                      placeholder: 'Search ${_filter.title.toLowerCase()}',
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lets the two header actions split like a drop as the list moves.
class _Splitting extends StatefulWidget {
  const _Splitting({required this.scroll, required this.actions});

  final ScrollController scroll;
  final List<LiquidToolbarAction> actions;

  @override
  State<_Splitting> createState() => _SplittingState();
}

class _SplittingState extends State<_Splitting> {
  bool _apart = false;

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_check);
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_check);
    super.dispose();
  }

  void _check() {
    final apart = widget.scroll.hasClients && widget.scroll.offset > 24;
    if (apart != _apart) setState(() => _apart = apart);
  }

  @override
  Widget build(BuildContext context) =>
      LiquidToolbar(actions: widget.actions, spacing: _apart ? 16 : 3);
}

class _TaskList extends StatelessWidget {
  const _TaskList({
    required this.controller,
    required this.tasks,
    required this.clear,
    required this.filter,
    required this.searching,
    required this.padding,
    required this.onToggle,
    required this.onFlag,
    required this.onEdit,
    required this.onRemove,
  });

  final ScrollController controller;
  final List<Task> tasks;
  final bool clear;
  final TaskFilter filter;
  final bool searching;
  final EdgeInsets padding;
  final ValueChanged<Task> onToggle;
  final ValueChanged<Task> onFlag;
  final void Function(BuildContext context, Task task) onEdit;
  final ValueChanged<Task> onRemove;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) return _Empty(filter: filter, searching: searching);
    return ListView.builder(
      controller: controller,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: padding,
      itemCount: tasks.length,
      itemBuilder: (context, i) {
        final task = tasks[i];
        return Center(
          key: ValueKey(task.id),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Dismissible(
                key: ValueKey(task.id),
                direction: DismissDirection.endToStart,
                background: const _DeleteHint(),
                onDismissed: (_) => onRemove(task),
                child: _TaskCard(
                  task: task,
                  clear: clear,
                  onToggle: () => onToggle(task),
                  onFlag: () => onFlag(task),
                  onEdit: () => onEdit(context, task),
                  onRemove: () => onRemove(task),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

enum _Action { edit, flag, delete }

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.clear,
    required this.onToggle,
    required this.onFlag,
    required this.onEdit,
    required this.onRemove,
  });

  final Task task;
  final bool clear;
  final VoidCallback onToggle;
  final VoidCallback onFlag;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  Future<void> _menu(BuildContext context) async {
    final action = await showLiquidMenu(
      context: context,
      items: [
        const LiquidMenuItem(
          value: _Action.edit,
          label: 'Edit',
          icon: Icons.edit_outlined,
        ),
        LiquidMenuItem(
          value: _Action.flag,
          label: task.flagged ? 'Remove flag' : 'Flag',
          icon: task.flagged ? Icons.flag_outlined : Icons.flag_rounded,
        ),
        const LiquidMenuItem(
          value: _Action.delete,
          label: 'Delete',
          icon: Icons.delete_outline_rounded,
          destructive: true,
          separated: true,
        ),
      ],
    );
    switch (action) {
      case _Action.edit:
        onEdit();
      case _Action.flag:
        onFlag();
      case _Action.delete:
        onRemove();
      case null:
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final now = DateTime.now();
    final due = task.due;
    final late = task.overdue(now);
    // Clear glass needs darker secondary text than frosted glass.
    final soft = clear ? style.ink.withValues(alpha: 0.82) : style.muted;
    return LiquidFlex(
      child: LiquidGlass(
        radius: 26,
        material: clear ? LiquidMaterial.clearLarge : LiquidMaterial.regular,
        fill: clear ? (style.dark ? 0.30 : 0.42) : null,
        interactive: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onEdit,
          child: Row(
            children: [
              Semantics(
                checked: task.done,
                enabled: true,
                label: 'Complete ${task.title}',
                excludeSemantics: true,
                onTap: onToggle,
                child: LiquidPressable(
                  onPressed: onToggle,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      14,
                      14,
                      10,
                      14,
                    ),
                    child: _Check(done: task.done),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: style
                            .text(
                              17,
                              weight: FontWeight.w500,
                              color: task.done
                                  ? style.ink.withValues(alpha: 0.72)
                                  : null,
                            )
                            .copyWith(
                              decoration: task.done
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                      ),
                      if (task.notes.isNotEmpty)
                        Text(
                          task.notes,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: style.text(14, color: soft),
                        ),
                      if (due != null)
                        Text(
                          describeDue(context, task, now),
                          style: style.text(
                            14,
                            weight: late ? FontWeight.w600 : FontWeight.w400,
                            color: late ? style.destructive : soft,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (task.flagged)
                Icon(
                  Icons.flag_rounded,
                  size: 20,
                  color: style.dark
                      ? const Color(0xffffb340)
                      : const Color(0xffb35300),
                  semanticLabel: 'Flagged',
                ),
              Builder(
                builder: (context) => LiquidPressable(
                  semanticLabel: 'More for ${task.title}',
                  onPressed: () => _menu(context),
                  child: SizedBox.square(
                    dimension: 48,
                    child: Icon(Icons.more_horiz_rounded, color: soft),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Today", "Tomorrow at 9:00 AM", "Mon, Jun 3".
String describeDue(BuildContext context, Task task, DateTime now) {
  final words = MaterialLocalizations.of(context);
  final due = task.due!;
  // Counting in UTC keeps daylight saving from shifting the answer.
  final days = DateTime.utc(
    due.year,
    due.month,
    due.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  final day = switch (days) {
    0 => 'Today',
    1 => 'Tomorrow',
    -1 => 'Yesterday',
    _ => words.formatMediumDate(due),
  };
  if (!task.timed) return day;
  final time = words.formatTimeOfDay(
    TimeOfDay.fromDateTime(due),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return '$day at $time';
}

class _Check extends StatelessWidget {
  const _Check({required this.done});

  final bool done;

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done
            ? const Color(0xff248a3d)
            : style.ink.withValues(alpha: 0.04),
        border: Border.all(
          width: 2,
          color: done
              ? const Color(0xff248a3d)
              : style.ink.withValues(alpha: 0.5),
        ),
      ),
      child: AnimatedScale(
        scale: done ? 1 : 0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutBack,
        child: const Icon(Icons.check_rounded, size: 18, color: Colors.white),
      ),
    );
  }
}

class _DeleteHint extends StatelessWidget {
  const _DeleteHint();

  @override
  Widget build(BuildContext context) => Container(
    alignment: AlignmentDirectional.centerEnd,
    padding: const EdgeInsetsDirectional.only(end: 24),
    decoration: BoxDecoration(
      color: const Color(0xffc51e28),
      borderRadius: BorderRadius.circular(24),
    ),
    child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
  );
}

class _UndoBar extends StatelessWidget {
  const _UndoBar({required this.task, required this.onUndo});

  final Task task;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: LiquidGlass(
          radius: 24,
          child: Row(
            children: [
              const SizedBox(width: 20),
              Expanded(
                child: Text(
                  'Deleted “${task.title}”',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style.text(15),
                ),
              ),
              LiquidPressable(
                semanticLabel: 'Undo',
                onPressed: onUndo,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'Undo',
                    style: style.text(
                      15,
                      weight: FontWeight.w600,
                      color: style.accent,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.filter, required this.searching});

  final TaskFilter filter;
  final bool searching;

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    final (title, hint) = searching
        ? ('No matches', 'Try a shorter word.')
        : switch (filter) {
            TaskFilter.today => ('Nothing due today', 'Tap + to add a task.'),
            TaskFilter.upcoming => ('Nothing planned', 'Tap + to plan ahead.'),
            TaskFilter.all => ('All clear', 'Tap + to add a task.'),
            TaskFilter.done => (
              'Nothing finished yet',
              'Completed tasks appear here.',
            ),
          };
    return Center(
      child: LiquidPane(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: style.text(19, weight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(hint, style: style.text(15, color: style.muted)),
          ],
        ),
      ),
    );
  }
}
