import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_ai_toolkit/flutter_ai_toolkit.dart';
import 'package:http/http.dart' as http;

import 'agent_tools.dart';

/// The same contract as [LocalAgent], but the thinking happens in the Genkit
/// server (`server/bin/server.dart`).
///
/// The wire format is deliberately small: the app posts the prompt plus a task
/// snapshot, and the server answers with a reply and a list of tool operations
/// to apply. That is enough to show a server-side agent driving app state
/// without inventing a protocol.
class ServerAgent extends LlmProvider with ChangeNotifier {
  ServerAgent(this._tools, this._baseUrl);

  final AgentTools _tools;
  final String _baseUrl;
  final List<ChatMessage> _history = [];
  final _client = http.Client();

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
  }) => _stream(prompt);

  @override
  Stream<String> sendMessageStream(
    String prompt, {
    Iterable<Attachment> attachments = const [],
  }) {
    _history.add(ChatMessage(origin: MessageOrigin.user, text: prompt, attachments: const []));
    notifyListeners();
    return _stream(prompt);
  }

  Stream<String> _stream(String prompt) async* {
    final response = await _client.post(
      Uri.parse('$_baseUrl/chat'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({
        'prompt': prompt,
        'tasks': jsonDecode(_tools.summaryJson()),
      }),
    );

    if (response.statusCode != 200) {
      yield 'Server answered ${response.statusCode}. Is `dart run bin/server.dart` up?';
      return;
    }

    final body = jsonDecode(response.body) as Map<String, Object?>;
    final ops = (body['ops'] as List? ?? const []).cast<Map<String, Object?>>();
    final applied = <String>[];
    for (final op in ops) {
      final result = _apply(op);
      if (result != null) applied.add(result);
    }

    final reply = (body['reply'] as String? ?? '').trim();
    final full = [
      reply,
      if (applied.isNotEmpty) applied.join('\n'),
    ].where((s) => s.isNotEmpty).join('\n\n');

    for (final word in full.split(' ')) {
      yield ' ';
      yield word;
    }

    _history.add(ChatMessage(origin: MessageOrigin.llm, text: full, attachments: const []));
    notifyListeners();
  }

  String? _apply(Map<String, Object?> op) => switch (op['op']) {
    'add' => _tools.addTask(op['title']! as String, priority: op['priority'] as String?),
    'complete' => _tools.completeTask(op['title']! as String),
    'delete' => _tools.deleteTask(op['title']! as String),
    _ => null,
  };

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }
}
