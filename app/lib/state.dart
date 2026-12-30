import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/tasks.dart';

/// The one piece of app state both tabs share.
class TasksNotifier extends Notifier<TaskStore> {
  @override
  TaskStore build() => TaskStore();

  /// Read-only view for the tool layer and the UI.
  List<Task> get tasks => state.tasks;

  String get summaryJson => state.summaryJson();

  Task add(String title, {String? priority, String? due, String? note}) {
    final task = state.add(title: title, priority: priority, due: due, note: note);
    _bump();
    return task;
  }

  bool complete(String id) {
    final ok = state.complete(id);
    if (ok) _bump();
    return ok;
  }

  bool reopen(String id) {
    final ok = state.reopen(id);
    if (ok) _bump();
    return ok;
  }

  bool remove(String id) {
    final ok = state.remove(id);
    if (ok) _bump();
    return ok;
  }

  void seed() {
    if (state.tasks.isNotEmpty) return;
    state
      ..add(title: 'Review the GenUI spec', priority: 'high')
      ..add(title: 'Wire the tool-calling loop', priority: 'medium')
      ..add(title: 'Try an on-device model', priority: 'low');
    _bump();
  }

  // The store is mutable, so a new identity is what makes listeners rebuild.
  void _bump() => state = state;
}

final tasksProvider = NotifierProvider<TasksNotifier, TaskStore>(TasksNotifier.new);

/// Base URL of the Genkit server. Empty means "no server, use the local agent".
class ServerUrl extends Notifier<String> {
  @override
  String build() => const String.fromEnvironment('SERVER', defaultValue: '');

  void set(String value) => state = value;
}

final serverUrlProvider = NotifierProvider<ServerUrl, String>(ServerUrl.new);
