import 'dart:convert';

/// A single task the agent can read and mutate.
class Task {
  Task({
    required this.id,
    required this.title,
    this.done = false,
    this.priority = Priority.medium,
    this.due,
    this.note,
  });

  final String id;
  final String title;
  final bool done;
  final Priority priority;
  final DateTime? due;
  final String? note;

  Task copyWith({
    String? title,
    bool? done,
    Priority? priority,
    DateTime? due,
    String? note,
  }) => Task(
    id: id,
    title: title ?? this.title,
    done: done ?? this.done,
    priority: priority ?? this.priority,
    due: due ?? this.due,
    note: note ?? this.note,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'done': done,
    'priority': priority.name,
    'due': due?.toIso8601String(),
    'note': note,
  };

  static Task fromJson(Map<String, Object?> json) => Task(
    id: json['id']! as String,
    title: json['title']! as String,
    done: json['done'] as bool? ?? false,
    priority: Priority.values.byName(json['priority'] as String? ?? 'medium'),
    due: json['due'] == null ? null : DateTime.tryParse(json['due']! as String),
    note: json['note'] as String?,
  );

  @override
  String toString() => 'Task($id, $title, done: $done, ${priority.name})';
}

enum Priority { low, medium, high }

/// The tool-calling surface the assistant can drive.
///
/// This is deliberately a plain in-memory store: the point of the POC is the
/// contract between the LLM and the app, not persistence.
class TaskStore {
  final List<Task> _tasks = [];
  int _seq = 0;

  List<Task> get tasks => List.unmodifiable(_tasks);

  Task add({required String title, String? priority, String? due, String? note}) {
    final task = Task(
      id: 't${++_seq}',
      title: title.trim(),
      priority: _parsePriority(priority),
      due: due == null ? null : DateTime.tryParse(due),
      note: note,
    );
    _tasks.add(task);
    return task;
  }

  bool complete(String id) => _setDone(id, true);

  bool reopen(String id) => _setDone(id, false);

  bool remove(String id) {
    final before = _tasks.length;
    _tasks.removeWhere((t) => t.id == id);
    return _tasks.length != before;
  }

  bool _setDone(String id, bool done) {
    final i = _tasks.indexWhere((t) => t.id == id);
    if (i == -1) return false;
    _tasks[i] = _tasks[i].copyWith(done: done);
    return true;
  }

  /// Compact snapshot handed to the model as tool output / prompt context.
  String summaryJson([TaskFilter filter = TaskFilter.all]) {
    final visible = tasks.where(filter.matches);
    return jsonEncode({
      'tasks': visible.map((t) => {
        'id': t.id,
        'title': t.title,
        'done': t.done,
        'priority': t.priority.name,
        'due': t.due?.toIso8601String().split('T').first,
      }).toList(),
      'open': tasks.where((t) => !t.done).length,
      'done': tasks.where((t) => t.done).length,
    });
  }

  static Priority _parsePriority(String? raw) => switch (raw?.toLowerCase()) {
    'low' => Priority.low,
    'high' || 'urgent' => Priority.high,
    _ => Priority.medium,
  };
}

enum TaskFilter {
  all,
  open,
  done;

  bool matches(Task t) => switch (this) {
    TaskFilter.all => true,
    TaskFilter.open => !t.done,
    TaskFilter.done => t.done,
  };
}
