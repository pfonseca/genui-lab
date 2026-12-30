import 'package:flutter_test/flutter_test.dart';
import 'package:genui_lab/core/tasks.dart';

void main() {
  group('TaskStore', () {
    test('add parses priority aliases and normalises the title', () {
      final store = TaskStore();
      final t = store.add(title: '  Ship POC  ', priority: 'urgent');
      expect(t.title, 'Ship POC');
      expect(t.priority, Priority.high);
      expect(store.add(title: 'a', priority: 'low').priority, Priority.low);
      expect(store.add(title: 'b', priority: 'nonsense').priority, Priority.medium);
    });

    test('complete / reopen / remove are id-addressed and report success', () {
      final store = TaskStore();
      final a = store.add(title: 'a');
      expect(store.complete('nope'), isFalse);
      expect(store.complete(a.id), isTrue);
      expect(store.tasks.single.done, isTrue);
      expect(store.reopen(a.id), isTrue);
      expect(store.tasks.single.done, isFalse);
      expect(store.remove(a.id), isTrue);
      expect(store.remove(a.id), isFalse);
      expect(store.tasks, isEmpty);
    });

    test('filters and the summary count only what they claim', () {
      final store = TaskStore();
      store.add(title: 'open one');
      final done = store.add(title: 'done one');
      store.complete(done.id);

      expect(store.tasks.where(TaskFilter.open.matches).length, 1);
      expect(store.tasks.where(TaskFilter.done.matches).length, 1);
      expect(store.tasks.where(TaskFilter.all.matches).length, 2);

      final summary = store.summaryJson(TaskFilter.open);
      expect(summary, contains('"open":1'));
      expect(summary, contains('"done":1'));
      expect(summary, contains('open one'));
      expect(summary, isNot(contains('done one')));
    });
  });
}
