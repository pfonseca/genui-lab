import '../core/tasks.dart';
import '../state.dart';

/// The functions the model is allowed to call.
///
/// Both the local agent and the server-backed agent go through here, so the
/// tool contract is one file instead of two prompt dialects.
class AgentTools {
  AgentTools(this._tasks);

  final TasksNotifier _tasks;

  /// Read access to the store, for prompts and tool results.
  List<Task> get tasks => _tasks.tasks;

  /// The snapshot posted to the server, identical to what the local agent reads.
  String summaryJson() => _tasks.summaryJson;

  static const definitions = [
    {'name': 'addTask', 'args': {'title': 'string', 'priority': 'low|medium|high?'}},
    {'name': 'completeTask', 'args': {'query': 'string'}},
    {'name': 'deleteTask', 'args': {'query': 'string'}},
    {'name': 'listTasks', 'args': <String, String>{}},
  ];

  String addTask(String title, {String? priority}) {
    final task = _tasks.add(title, priority: priority);
    return 'Added "${task.title}" (${task.priority.name}).';
  }

  String completeTask(String query) {
    final task = _find(query);
    if (task == null) return 'No task matches "$query".';
    _tasks.complete(task.id);
    return 'Completed "${task.title}".';
  }

  String deleteTask(String query) {
    final task = _find(query);
    if (task == null) return 'No task matches "$query".';
    _tasks.remove(task.id);
    return 'Deleted "${task.title}".';
  }

  String listTasks() {
    final tasks = _tasks.tasks;
    if (tasks.isEmpty) return 'Nothing on the list yet.';
    final open = tasks.where((t) => !t.done).length;
    final lines = tasks.map((t) => '${t.done ? '✓' : '•'} ${t.title}').join('\n');
    return '$open open of ${tasks.length}:\n$lines';
  }

  Task? _find(String query) {
    final q = query.toLowerCase().trim();
    for (final t in _tasks.tasks) {
      if (t.title.toLowerCase() == q) return t;
    }
    for (final t in _tasks.tasks) {
      if (t.title.toLowerCase().contains(q)) return t;
    }
    return null;
  }

  static Priority? parsePriority(String? raw) => switch (raw) {
    'high' => Priority.high,
    'low' => Priority.low,
    'medium' => Priority.medium,
    _ => null,
  };
}
