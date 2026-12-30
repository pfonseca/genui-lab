// Runnable self-check for the offline planner: `dart run tool/check.dart`.
// ponytail: asserts instead of a test package — the server has four code paths
// and one dependency budget.
import '../lib/planner.dart';

void main() {
  final tasks = <Map<String, Object?>>[
    {'id': 't1', 'title': 'write the spec', 'done': false},
    {'id': 't2', 'title': 'ship it', 'done': true},
  ];

  final add = offlineReply('add buy oat milk high priority', tasks);
  assert(add.ops.length == 1, 'add should emit one op');
  assert(add.ops.first['op'] == 'add');
  assert(add.ops.first['title'] == 'buy oat milk', 'priority must not leak into the title: ${add.ops.first['title']}');
  assert(add.ops.first['priority'] == 'high');

  final complete = offlineReply('complete spec', tasks);
  assert(complete.ops.single['title'] == 'write the spec', 'fuzzy match failed');

  final missing = offlineReply('complete nothing-like-this', tasks);
  assert(missing.ops.isEmpty, 'unknown title must not emit an op');
  assert(missing.reply.contains('No task'), missing.reply);

  final list = offlineReply('what is left?', tasks);
  assert(list.ops.isEmpty, 'reading must not mutate');
  assert(list.reply.contains('1 open of 2'), list.reply);

  final plan = offlineReply('plan my day', tasks);
  assert(plan.ops.single['op'] == 'complete', 'plan closes the first open task');
  assert(plan.ops.single['title'] == 'write the spec');

  final empty = offlineReply('plan my day', const []);
  assert(empty.ops.isEmpty && empty.reply.contains('empty'), empty.reply);

  print('planner self-check ok');
}
