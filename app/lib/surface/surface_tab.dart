import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_flutter/basic_catalog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state.dart';
import 'spec.dart';

/// The GenUI tab.
///
/// Nothing here knows what a task looks like: the agent sends A2UI messages,
/// the processor applies them to a surface, and the app renders that surface
/// with widgets from the basic catalog. Every button in the surface comes back
/// through `onAction`, which is where the app re-enters.
class SurfaceTab extends ConsumerStatefulWidget {
  const SurfaceTab({super.key});

  @override
  ConsumerState<SurfaceTab> createState() => _SurfaceTabState();
}

class _SurfaceTabState extends ConsumerState<SurfaceTab> {
  late final MessageProcessor<ComponentImplementation> _processor;
  SurfaceModel<ComponentImplementation>? _surface;

  @override
  void initState() {
    super.initState();
    _processor = MessageProcessor<ComponentImplementation>(
      catalogs: [basicCatalog()],
    );
    _processor.model.onSurfaceCreated.subscribe((created) {
      if (!mounted) return;
      setState(() => _surface = created);
    });
    _processor.model.onAction.subscribe(_onAction);
    WidgetsBinding.instance.addPostFrameCallback((_) => _render());
  }

  @override
  void dispose() {
    _processor.dispose();
    super.dispose();
  }

  /// Ask the agent for a fresh surface. Here the agent is local and
  /// deterministic; against a server this is one HTTP call returning the same
  /// JSON.
  void _render() {
    if (!mounted) return;
    final tasks = ref.read(tasksProvider).tasks;
    _processor.processMessages(A2uiSpec.todoSurface(tasks));
  }

  void _onAction(A2uiRendererAction action) {
    final notifier = ref.read(tasksProvider.notifier);

    switch (action.name) {
      case 'complete':
        final id = action.context['id'] as String?;
        if (id != null) notifier.complete(id);
      case 'reopen':
        final id = action.context['id'] as String?;
        if (id != null) notifier.reopen(id);
      case 'suggest':
        final open = ref.read(tasksProvider).tasks.where((t) => !t.done).toList();
        if (open.isNotEmpty) notifier.complete(open.first.id);
      case 'clear-done':
        for (final t in ref.read(tasksProvider).tasks.where((t) => t.done).toList()) {
          notifier.remove(t.id);
        }
    }

    if (!mounted) return;
    setState(() => _surface = null);
    _render();
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksProvider);
    final surface = _surface;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Surface'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Center(
              child: Chip(
                visualDensity: VisualDensity.compact,
                avatar: const Icon(Icons.auto_awesome_outlined, size: 16),
                label: Text(
                  '${tasks.tasks.length} tasks',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Regenerate surface',
            onPressed: () {
              setState(() => _surface = null);
              _render();
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: surface == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              child: A2uiSurface(
                key: ObjectKey(surface),
                surface: surface,
                fallbacks: A2uiFallbacks(
                  pending: (context, info) => info.parentComponentType == null
                      ? const Center(child: CircularProgressIndicator())
                      : null,
                ),
              ),
            ),
    );
  }
}
