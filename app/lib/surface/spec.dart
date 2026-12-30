/// A2UI v1.0 message builders.
///
/// One shape, three producers: the in-app local agent, the Genkit server, and
/// the tests. Keeping the JSON here is what makes the surface tab deterministic
/// with no model and no network.
library;

import '../core/tasks.dart';

/// Component ids must be valid UAX #31 identifiers — no hyphens, no dots.
/// `task_1` and `task1` both pass; `task-1` throws A2uiValidationError.
const surfaceId = 'todoSurface';

/// `basicCatalog().id` from a2ui_flutter. A test pins this against the package,
/// because a wrong id renders nothing and says nothing.
const basicCatalogId = 'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json';

class A2uiSpec {
  A2uiSpec._();

  /// Two messages: create the surface, then fill it.
  static List<Map<String, Object?>> todoSurface(List<Task> tasks) => [
    {
      'version': '1.0',
      'createSurface': {'surfaceId': surfaceId, 'catalogId': basicCatalogId},
    },
    {
      'version': '1.0',
      'updateComponents': {
        'surfaceId': surfaceId,
        'components': _components(tasks),
      },
    },
  ];

  static List<Map<String, Object?>> _components(List<Task> tasks) {
    final open = tasks.where((t) => !t.done).toList();
    final done = tasks.where((t) => t.done).toList();

    return [
      {
        'id': 'root',
        'component': 'Column',
        'children': [
          'header',
          'stats',
          'divider',
          'openTitle',
          ...open.map((t) => 'task${t.id}'),
          if (open.isEmpty) 'empty',
          if (done.isNotEmpty) 'doneTitle',
          ...done.map((t) => 'task${t.id}'),
          'actions',
        ],
      },
      {'id': 'header', 'component': 'Text', 'text': 'Today'},
      {
        'id': 'stats',
        'component': 'Text',
        'text': '${open.length} open · ${done.length} done',
      },
      {'id': 'divider', 'component': 'Divider'},
      {'id': 'openTitle', 'component': 'Text', 'text': 'Open'},
      if (open.isEmpty)
        {
          'id': 'empty',
          'component': 'Text',
          'text': 'Nothing open. Ask the assistant to add one.',
        },
      if (done.isNotEmpty) {'id': 'doneTitle', 'component': 'Text', 'text': 'Completed'},
      for (final task in tasks)
        {'id': 'task${task.id}', 'component': 'Card', 'child': 'row${task.id}'},
      for (final task in tasks)
        {
          'id': 'row${task.id}',
          'component': 'Row',
          'justify': 'spaceBetween',
          'align': 'center',
          'children': ['label${task.id}', 'toggle${task.id}'],
        },
      for (final task in tasks)
        {'id': 'label${task.id}', 'component': 'Text', 'text': _label(task)},
      for (final task in tasks)
        {
          'id': 'toggle${task.id}',
          'component': 'Button',
          'child': 'toggleLabel${task.id}',
          'action': {
            'event': {
              'name': task.done ? 'reopen' : 'complete',
              'context': {'id': task.id},
            },
          },
        },
      for (final task in tasks)
        {
          'id': 'toggleLabel${task.id}',
          'component': 'Text',
          'text': task.done ? 'Reopen' : 'Done',
        },
      {
        'id': 'actions',
        'component': 'Row',
        'justify': 'start',
        'children': ['actionSuggest', if (done.isNotEmpty) 'actionClear'],
      },
      {
        'id': 'actionSuggest',
        'component': 'Button',
        'child': 'actionSuggestLabel',
        'action': {
          'event': {'name': 'suggest'},
        },
      },
      {'id': 'actionSuggestLabel', 'component': 'Text', 'text': 'Plan my day'},
      {
        'id': 'actionClear',
        'component': 'Button',
        'child': 'actionClearLabel',
        'action': {
          'event': {'name': 'clear-done'},
        },
      },
      {'id': 'actionClearLabel', 'component': 'Text', 'text': 'Clear completed'},
    ];
  }

  static String _label(Task t) {
    final mark = t.done ? '✓' : '•';
    final due = t.due == null ? '' : ' · ${t.due!.toIso8601String().split('T').first}';
    return '$mark ${t.title} · ${t.priority.name}$due';
  }
}
