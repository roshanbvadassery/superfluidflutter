import 'package:material_ui/material_ui.dart';
import 'package:superfluidflutter/superfluidflutter.dart';

import 'home_page.dart';
import 'store.dart';
import 'wallpaper.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = TodoStore();
  // Load these first, so the first frame already has glass and tasks.
  await Future.wait([
    SuperfluidFlutter.ensureInitialized(),
    store.load(),
    Wallpaper.load(),
  ]);
  runApp(TodoApp(store: store));
}

class TodoApp extends StatelessWidget {
  const TodoApp({super.key, required this.store});

  final TodoStore store;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final look = store.look;
      final dark = look.scene.dark;
      return MaterialApp(
        title: 'Liquid Todo',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: dark ? Brightness.dark : Brightness.light,
          colorSchemeSeed: const Color(0xff086ae8),
        ),
        builder: (context, child) => LiquidTheme(
          data: LiquidThemeData(
            brightness: dark ? Brightness.dark : Brightness.light,
            haptics: look.haptics,
            diffusion: look.frost,
            refraction: look.refraction,
          ),
          child: child!,
        ),
        home: HomePage(store: store),
      );
    },
  );
}
