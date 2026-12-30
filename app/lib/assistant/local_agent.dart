import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_ai_toolkit/flutter_ai_toolkit.dart';

import 'agent_tools.dart';

/// A deterministic stand-in for a model.
///
/// The point is that the *loop* is real: prompt → intent → tool call → tool
/// result → reply. Swap this class for a real provider and nothing else in the
/// app changes.
class LocalAgent extends LlmProvider with ChangeNotifier {
  LocalAgent(this._tools);

  final AgentTools _tools;
  final List<ChatMessage> _history = [];

  @override
  Iterable<ChatMessage> get history => List.unmodifiable(_history);

  @override
  set history(Iterable<ChatMessage> value) {
    _history
      ..clear()
      ..addAll(value);
    notifyListeners();
  }

  @override
  Stream<String> generateStream(
    String prompt, {
    Iterable<Attachment> attachments = const [],
  }) => _respond(prompt);

  @override
  Stream<String> sendMessageStream(
    String prompt, {
    Iterable<Attachment> attachments = const [],
  }) {
    _history.add(ChatMessage(origin: MessageOrigin.user, text: prompt, attachments: const []));
    notifyListeners();
    return _respond(prompt);
  }

  /// Rule-based intent routing. This is the seam a real model replaces.
  Stream<String> _respond(String prompt) async* {
    final text = prompt.trim();
    final lower = text.toLowerCase();

    final (String reply, String trace) = switch (lower) {
      _ when lower.startsWith('add ') => _add(text.substring(4)),
      _ when lower.startsWith('complete ') || lower.startsWith('done ') =>
        _complete(text.substring(text.indexOf(' ') + 1)),
      _ when lower.startsWith('delete ') || lower.startsWith('remove ') =>
        _delete(text.substring(text.indexOf(' ') + 1)),
      _ when lower.contains('what') && (lower.contains('left') || lower.contains('list')) =>
        (tools.listTasks(), 'listTasks()'),
      _ when lower.contains('plan') => _plan(),
      _ => (
        'I can add, complete, delete and list tasks — try "add buy milk" or '
            '"what is left?". Point me at a Genkit server for real language.',
        'no tool call',
      ),
    };

    // Stream it like a model would, so the chat UI's streaming path is exercised.
    final full = reply;
    for (final chunk in _chunks(full)) {
      await Future<void>.delayed(const Duration(milliseconds: 12));
      yield chunk;
    }
    yield '\n\n_tool: ';
    yield trace;
    _history.add(ChatMessage(origin: MessageOrigin.llm, text: full, attachments: const []));
    notifyListeners();
  }

  AgentTools get tools => _tools;

  (String, String) _add(String raw) {
    final priority = RegExp(r'\b(high|low|medium)\b').firstMatch(raw)?.group(1);
    final title = raw
        .replaceAll(RegExp(r'\b(high|low|medium) priority\b'), '')
        .replaceAll(RegExp(r'\[(high|low|medium)\]'), '')
        .trim();
    if (title.isEmpty) return ('What should I add?', 'no tool call');
    return (tools.addTask(title, priority: priority), 'addTask("$title", ${priority ?? 'medium'})');
  }

  (String, String) _complete(String raw) =>
      (tools.completeTask(raw.trim()), 'completeTask("${raw.trim()}")');

  (String, String) _delete(String raw) =>
      (tools.deleteTask(raw.trim()), 'deleteTask("${raw.trim()}")');

  (String, String) _plan() {
    final open = tools.tasks.where((t) => !t.done).toList();
    if (open.isEmpty) return ('Nothing to plan — the list is empty.', 'listTasks()');
    final first = open.first;
    tools.completeTask(first.title);
    return (
      'Start with "${first.title}". I marked it done so you have no excuse. '
          '${open.length - 1} left after that.',
      'completeTask("${first.title}")',
    );
  }

  static Iterable<String> _chunks(String text) sync* {
    final words = text.split(' ');
    for (var i = 0; i < words.length; i++) {
      yield i == 0 ? words[i] : ' ${words[i]}';
    }
  }
}
