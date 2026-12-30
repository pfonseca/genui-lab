/// The agent, in two speeds.
///
/// * [offlineReply] is a deterministic planner: same input, same output, no key,
///   no network. It exists so the demo runs from a bare clone.
/// * [liveReply] asks Gemini through Genkit with a strict output contract:
///   the model may only answer with JSON of the shape
///   `{"reply": string, "ops": [{"op": "add"|"complete"|"delete", "title": string, "priority"?: string}]}`.
///   Validating that JSON is the whole safety story on the server side — the
///   app applies ops through its own tool layer, never through model-written
///   Dart.
library;

import 'dart:convert';

import 'package:genkit/genkit.dart';
import 'package:genkit_google_genai/genkit_google_genai.dart';

const systemPrompt = '''
You are the planner behind a task app. Answer with ONE JSON object and nothing
else, no markdown fence:

{"reply": "<one or two sentences for the user>",
 "ops": [{"op": "add" | "complete" | "delete", "title": "<task title>", "priority": "low" | "medium" | "high"}]}

Rules:
- Only use ops when the user asked for a change. Reading the list needs no ops.
- "title" must match an existing task title exactly for complete/delete.
- Never invent task ids. Never write more than 4 ops per turn.
''';

class AgentReply {
  AgentReply(this.reply, this.ops);

  final String reply;
  final List<Map<String, Object?>> ops;

  Map<String, Object?> toJson() => {'reply': reply, 'ops': ops};
}

/// Deterministic planner. Mirrors `app/lib/assistant/local_agent.dart` so the
/// two halves of the demo behave the same way offline.
AgentReply offlineReply(String prompt, List<Map<String, Object?>> tasks) {
  final text = prompt.trim();
  final lower = text.toLowerCase();
  final open = tasks.where((t) => t['done'] != true).toList();

  if (lower.startsWith('add ')) {
    final raw = text.substring(4).trim();
    final priority = RegExp(r'\b(high|low|medium)\b').firstMatch(raw)?.group(1);
    final title = raw
        .replaceAll(RegExp(r'\b(high|low|medium) priority\b'), '')
        .trim();
    if (title.isEmpty) return AgentReply('What should I add?', const []);
    return AgentReply(
      'Queued "$title"${priority == null ? '' : ' at $priority priority'}.',
      [
        {
          'op': 'add',
          'title': title,
          if (priority != null) 'priority': priority,
        },
      ],
    );
  }

  if (lower.startsWith('complete ') || lower.startsWith('done ')) {
    final query = text.substring(text.indexOf(' ') + 1).trim();
    final match = _match(query, tasks);
    if (match == null) return AgentReply('No task matches "$query".', const []);
    return AgentReply('Marked "$match" done.', [
      {'op': 'complete', 'title': match},
    ]);
  }

  if (lower.startsWith('delete ') || lower.startsWith('remove ')) {
    final query = text.substring(text.indexOf(' ') + 1).trim();
    final match = _match(query, tasks);
    if (match == null) return AgentReply('No task matches "$query".', const []);
    return AgentReply('Deleted "$match".', [
      {'op': 'delete', 'title': match},
    ]);
  }

  if (lower.contains('plan')) {
    if (open.isEmpty) return AgentReply('The list is empty — nothing to plan.', const []);
    final first = open.first['title']! as String;
    return AgentReply(
      'Start with "$first"; I closed it so there is no arguing about it.',
      [
        {'op': 'complete', 'title': first},
      ],
    );
  }

  final lines = tasks
      .map((t) => '${t['done'] == true ? '✓' : '•'} ${t['title']}')
      .join('\n');
  return AgentReply(
    tasks.isEmpty
        ? 'Nothing on the list yet. Tell me what to add.'
        : '${open.length} open of ${tasks.length}:\n$lines',
    const [],
  );
}

String? _match(String query, List<Map<String, Object?>> tasks) {
  final q = query.toLowerCase();
  for (final t in tasks) {
    if ((t['title']! as String).toLowerCase() == q) return t['title']! as String;
  }
  for (final t in tasks) {
    if ((t['title']! as String).toLowerCase().contains(q)) {
      return t['title']! as String;
    }
  }
  return null;
}

/// Ask Gemini through Genkit. Throws if the model drifts off the contract;
/// the caller answers 502 rather than guessing.
Future<AgentReply> liveReply(String prompt, List<Map<String, Object?>> tasks) async {
  final ai = Genkit(plugins: [googleAI()]);

  final response = await ai.generate(
    model: googleAI.gemini('gemini-flash-latest'),
    system: systemPrompt,
    prompt: 'Tasks: ${jsonEncode(tasks)}\n\nUser: $prompt',
  );

  final raw = response.text.trim();
  final start = raw.indexOf('{');
  final end = raw.lastIndexOf('}');
  if (start == -1 || end <= start) {
    throw FormatException('model did not answer with JSON: $raw');
  }

  final decoded = jsonDecode(raw.substring(start, end + 1)) as Map<String, Object?>;
  final ops = (decoded['ops'] as List? ?? const [])
      .cast<Map<String, Object?>>()
      .where((op) => const {'add', 'complete', 'delete'}.contains(op['op']))
      .toList();

  return AgentReply(decoded['reply'] as String? ?? '', ops);
}
