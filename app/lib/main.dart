import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'assistant/chat_tab.dart';
import 'core/theme.dart';
import 'state.dart';
import 'surface/surface_tab.dart';

void main() => runApp(const ProviderScope(child: GenUiLabApp()));

class GenUiLabApp extends ConsumerStatefulWidget {
  const GenUiLabApp({super.key});

  @override
  ConsumerState<GenUiLabApp> createState() => _GenUiLabAppState();
}

class _GenUiLabAppState extends ConsumerState<GenUiLabApp> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // Something to look at on first run.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(tasksProvider.notifier).seed();
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GenUI Lab',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: Scaffold(
        body: IndexedStack(
          index: _index,
          children: const [ChatTab(), SurfaceTab()],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline),
              selectedIcon: Icon(Icons.chat_bubble),
              label: 'Assistant',
            ),
            NavigationDestination(
              icon: Icon(Icons.dashboard_customize_outlined),
              selectedIcon: Icon(Icons.dashboard_customize),
              label: 'Surface',
            ),
          ],
        ),
      ),
    );
  }
}
