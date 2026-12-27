import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'wallpaper.dart';

/// Midnight at the start of [d].
DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

@immutable
class Task {
  const Task({
    required this.id,
    required this.title,
    this.notes = '',
    this.due,
    this.timed = false,
    this.flagged = false,
    this.done = false,
  });

  factory Task.fromJson(Map<String, dynamic> json) => Task(
    id: json['id'] as String,
    title: json['title'] as String,
    notes: json['notes'] as String? ?? '',
    due: DateTime.tryParse(json['due'] as String? ?? ''),
    timed: json['timed'] as bool? ?? false,
    flagged: json['flagged'] as bool? ?? false,
    done: json['done'] as bool? ?? false,
  );

  final String id;
  final String title;
  final String notes;

  /// Local date, with a time only if [timed].
  final DateTime? due;
  final bool timed;
  final bool flagged;
  final bool done;

  bool overdue(DateTime now) =>
      !done &&
      due != null &&
      (timed ? due!.isBefore(now) : due!.isBefore(dayOf(now)));

  Task copyWith({bool? flagged, bool? done}) => Task(
    id: id,
    title: title,
    notes: notes,
    due: due,
    timed: timed,
    flagged: flagged ?? this.flagged,
    done: done ?? this.done,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'notes': notes,
    'due': due?.toIso8601String(),
    'timed': timed,
    'flagged': flagged,
    'done': done,
  };
}

/// How the app looks.
@immutable
class Look {
  const Look({
    this.scene = Scene.plain,
    this.clear = true,
    this.frost = 1,
    this.refraction = 1,
    this.haptics = true,
  });

  final Scene scene;

  /// Thick clear glass for the cards, instead of frosted.
  final bool clear;
  final double frost;
  final double refraction;
  final bool haptics;

  Look copyWith({
    Scene? scene,
    bool? clear,
    double? frost,
    double? refraction,
    bool? haptics,
  }) => Look(
    scene: scene ?? this.scene,
    clear: clear ?? this.clear,
    frost: frost ?? this.frost,
    refraction: refraction ?? this.refraction,
    haptics: haptics ?? this.haptics,
  );
}

enum TaskFilter {
  today('Today'),
  upcoming('Upcoming'),
  all('All'),
  done('Done');

  const TaskFilter(this.title);

  final String title;

  bool accepts(Task task, DateTime now) {
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final due = task.due;
    return switch (this) {
      today => !task.done && due != null && due.isBefore(tomorrow),
      upcoming => !task.done && due != null && !due.isBefore(tomorrow),
      all => !task.done,
      done => task.done,
    };
  }
}

/// Tasks and settings, saved on every change.
class TodoStore extends ChangeNotifier {
  static const _tasksKey = 'tasks';

  final List<Task> _tasks = [];
  Look _look = const Look();
  SharedPreferences? _prefs;
  int _serial = 0;

  Look get look => _look;

  Future<void> load() async {
    try {
      final prefs = _prefs = await SharedPreferences.getInstance();
      _look = Look(
        scene: Scene.values.firstWhere(
          (s) => s.name == prefs.getString('scene'),
          orElse: () => Scene.plain,
        ),
        clear: prefs.getBool('clear') ?? true,
        frost: prefs.getDouble('frost') ?? 1,
        refraction: prefs.getDouble('refraction') ?? 1,
        haptics: prefs.getBool('haptics') ?? true,
      );
      final saved = prefs.getString(_tasksKey);
      if (saved != null) {
        final list = jsonDecode(saved) as List<dynamic>;
        _tasks.addAll(
          list.map((e) => Task.fromJson(e as Map<String, dynamic>)),
        );
        return;
      }
    } catch (error) {
      // Storage can be blocked, as in a private browser window.
      debugPrint('Tasks will not be saved: $error');
    }
    if (_tasks.isEmpty) _tasks.addAll(_samples(DateTime.now()));
  }

  /// Matching tasks. Dated ones come first, then flagged, then the newest.
  List<Task> view(TaskFilter filter, {String query = '', DateTime? now}) {
    final at = now ?? DateTime.now();
    final words = query.trim().toLowerCase();
    final found = [
      for (final t in _tasks)
        if (filter.accepts(t, at) &&
            (words.isEmpty ||
                t.title.toLowerCase().contains(words) ||
                t.notes.toLowerCase().contains(words)))
          t,
    ];
    final order = {for (final (i, t) in _tasks.indexed) t.id: i};
    found.sort((a, b) {
      final x = a.due, y = b.due;
      if (x != y) {
        if (x == null) return 1;
        if (y == null) return -1;
        return x.compareTo(y);
      }
      if (a.flagged != b.flagged) return a.flagged ? -1 : 1;
      return order[b.id]!.compareTo(order[a.id]!);
    });
    return found;
  }

  int count(TaskFilter filter) => view(filter).length;

  String newId() => '${DateTime.now().microsecondsSinceEpoch}-${_serial++}';

  /// Adds [task], or replaces the one with the same id.
  void put(Task task) {
    final i = _tasks.indexWhere((t) => t.id == task.id);
    if (i < 0) {
      _tasks.add(task);
    } else {
      _tasks[i] = task;
    }
    _save();
  }

  void remove(Task task) {
    _tasks.removeWhere((t) => t.id == task.id);
    _save();
  }

  set look(Look value) {
    _look = value;
    notifyListeners();
    _prefs
      ?..setString('scene', value.scene.name)
      ..setBool('clear', value.clear)
      ..setDouble('frost', value.frost)
      ..setDouble('refraction', value.refraction)
      ..setBool('haptics', value.haptics);
  }

  void _save() {
    notifyListeners();
    _prefs?.setString(
      _tasksKey,
      jsonEncode([for (final t in _tasks) t.toJson()]),
    );
  }

  List<Task> _samples(DateTime now) {
    DateTime at(int days, [int hour = 0, int minute = 0]) =>
        DateTime(now.year, now.month, now.day + days, hour, minute);
    return [
      Task(id: newId(), title: 'Water the plants', due: at(0)),
      Task(
        id: newId(),
        title: 'Call the dentist',
        due: at(0),
        flagged: true,
        notes: 'Ask about Thursday morning',
      ),
      Task(
        id: newId(),
        title: 'Dinner with Maya',
        due: at(0, 23, 30),
        timed: true,
      ),
      Task(id: newId(), title: 'Pick up film from the lab', due: at(0)),
      Task(
        id: newId(),
        title: 'Book train tickets',
        due: at(2, 9),
        timed: true,
        flagged: true,
      ),
      Task(id: newId(), title: 'Return library books', due: at(4)),
      Task(id: newId(), title: 'Learn to bake sourdough'),
      Task(id: newId(), title: 'Fix the squeaky door', done: true),
    ];
  }
}
