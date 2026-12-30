import 'package:a2ui_flutter/basic_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:genui_lab/core/tasks.dart';
import 'package:genui_lab/surface/spec.dart';

void main() {
  test('spec advertises the catalog the package actually registers', () {
    // If a2ui_flutter moves the basic catalog id, every surface would fail to
    // render with an unknown-catalog error at runtime — catch it here instead.
    expect(A2uiSpec.todoSurface(const []).first['createSurface'],
        containsPair('catalogId', basicCatalogId));
    expect(basicCatalogId, basicCatalog().id);
  });

  test('every child id in the tree resolves to a component', () {
    final store = TaskStore()
      ..add(title: 'one')
      ..add(title: 'two', priority: 'high');
    store.complete(store.tasks.last.id);

    final messages = A2uiSpec.todoSurface(store.tasks);
    final components = (messages.last['updateComponents'] as Map)['components'] as List;
    final ids = components.map((c) => (c as Map)['id']).toSet();

    final referenced = <String>{};
    for (final c in components) {
      final map = c as Map;
      for (final key in ['child', 'children']) {
        final value = map[key];
        if (value is String) referenced.add(value);
        if (value is List) referenced.addAll(value.cast<String>());
      }
    }

    expect(referenced, isNotEmpty);
    expect(ids.containsAll(referenced), isTrue,
        reason: 'dangling child ids: ${referenced.difference(ids)}');
    expect(ids.contains('root'), isTrue);
  });

  test('surface text survives a completed task', () {
    final store = TaskStore();
    final t = store.add(title: 'ship it');
    store.complete(t.id);
    final messages = A2uiSpec.todoSurface(store.tasks);
    final texts = ((messages.last['updateComponents'] as Map)['components'] as List)
        .cast<Map>()
        .map((c) => c['text'])
        .whereType<String>()
        .join('\n');
    expect(texts, contains('1 done'));
    expect(texts, contains('✓ ship it'));
  });
}
