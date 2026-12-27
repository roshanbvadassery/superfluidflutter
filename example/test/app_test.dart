import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_todo/main.dart';
import 'package:liquid_todo/store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:superfluidflutter/superfluidflutter.dart';

void main() {
  late TodoStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'tasks': '[]'});
    store = TodoStore();
    await store.load();
  });

  Future<void> start(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(402, 874)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TodoApp(store: store));
    await tester.pumpAndSettle();
  }

  testWidgets('add, complete, delete and undo', (tester) async {
    await start(tester);
    expect(find.text('Nothing due today'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Buy milk');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add task'));
    await tester.tap(find.text('Add task'));
    await tester.pumpAndSettle();
    expect(find.text('Buy milk'), findsOneWidget);

    await tester.drag(find.text('Buy milk'), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(store.count(TaskFilter.all), 0);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Buy milk'), findsOneWidget);

    store.put(store.view(TaskFilter.today).single.copyWith(done: true));
    await tester.pumpAndSettle();
    expect(find.text('Buy milk'), findsNothing);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Buy milk'), findsOneWidget);
  });

  testWidgets('the row menu flags a task', (tester) async {
    store.put(Task(id: '1', title: 'Call', due: dayOf(DateTime.now())));
    await start(tester);
    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Flag'));
    await tester.pumpAndSettle();
    expect(store.view(TaskFilter.all).single.flagged, isTrue);
  });

  testWidgets('the checkbox announces that it is enabled', (tester) async {
    final handle = tester.ensureSemantics();
    store.put(Task(id: '1', title: 'Call', due: dayOf(DateTime.now())));
    await start(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Complete Call')),
      isSemantics(isChecked: false, isEnabled: true, hasTapAction: true),
    );
    handle.dispose();
  });

  test('filters split on the calendar day', () {
    final now = DateTime(2024, 3, 9, 23, 30);
    Task due(DateTime? d) => Task(id: '$d', title: 't', due: d);
    expect(TaskFilter.today.accepts(due(DateTime(2024, 3, 9)), now), isTrue);
    expect(TaskFilter.today.accepts(due(DateTime(2024, 3, 1)), now), isTrue);
    expect(TaskFilter.today.accepts(due(DateTime(2024, 3, 10)), now), isFalse);
    expect(
      TaskFilter.upcoming.accepts(due(DateTime(2024, 3, 10)), now),
      isTrue,
    );
    expect(TaskFilter.upcoming.accepts(due(null), now), isFalse);
    expect(due(DateTime(2024, 3, 9)).overdue(now), isFalse);
    expect(due(DateTime(2024, 3, 8)).overdue(now), isTrue);
  });

  test('tasks and settings survive a restart', () async {
    store
      ..put(
        Task(
          id: '1',
          title: 'Keep me',
          due: DateTime(2024, 3, 9, 8),
          timed: true,
        ),
      )
      ..look = store.look.copyWith(frost: 0.5);
    final next = TodoStore();
    await next.load();
    final task = next.view(TaskFilter.all).single;
    expect(
      (task.title, task.due, task.timed),
      ('Keep me', DateTime(2024, 3, 9, 8), true),
    );
    expect(next.look.frost, 0.5);
  });

  testWidgets('settings change the glass', (tester) async {
    await start(tester);
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Night'));
    await tester.pumpAndSettle();
    expect(store.look.scene.dark, isTrue);
    expect(find.byType(LiquidSlider), findsNWidgets(2));
  });
}
