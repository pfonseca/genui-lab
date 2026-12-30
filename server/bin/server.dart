import 'dart:convert';
import 'dart:io';

import 'package:genui_lab_server/planner.dart';

/// Two endpoints, no framework:
///
///   POST /chat    {prompt, tasks} -> {reply, ops}
///   POST /surface {tasks}         -> A2UI v1.0 messages
///
/// `--live` routes /chat through Genkit + Gemini (needs GEMINI_API_KEY);
/// without it the deterministic planner answers, which is what the app's
/// screenshots are taken against.
Future<void> main(List<String> args) async {
  final port = int.tryParse(_flag(args, '--port') ?? '8080') ?? 8080;
  final live = args.contains('--live') && Platform.environment['GEMINI_API_KEY'] != null;

  final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  stdout.writeln(
    'genui-lab server on :$port  (${live ? 'genkit + gemini' : 'offline planner'})',
  );

  await for (final request in server) {
    _cors(request.response);
    if (request.method == 'OPTIONS') {
      await request.response.close();
      continue;
    }

    try {
      switch (request.uri.path) {
        case '/health':
          await _json(request.response, 200, {'ok': true, 'live': live});
        case '/chat':
          final body = await _body(request);
          final tasks = _tasks(body);
          final prompt = body['prompt'] as String? ?? '';
          final reply = live
              ? await liveReply(prompt, tasks)
              : offlineReply(prompt, tasks);
          await _json(request.response, 200, reply.toJson());
        case '/surface':
          final body = await _body(request);
          await _json(request.response, 200, _surface(_tasks(body)));
        default:
          await _json(request.response, 404, {'error': 'no route ${request.uri.path}'});
      }
    } on FormatException catch (e) {
      await _json(request.response, 502, {'error': '${e.message}'});
    } catch (e) {
      await _json(request.response, 500, {'error': '$e'});
    }
  }
}

/// A2UI v1.0: create the surface, then hand it a flat component list whose
/// `root` names its children by id.
List<Map<String, Object?>> _surface(List<Map<String, Object?>> tasks) {
  const surfaceId = 'todoSurface';
  final open = tasks.where((t) => t['done'] != true).toList();
  final done = tasks.where((t) => t['done'] == true).toList();

  return [
    {
      'version': '1.0',
      'createSurface': {'surfaceId': surfaceId, 'catalogId': basicCatalogId},
    },
    {
      'version': '1.0',
      'updateComponents': {
        'surfaceId': surfaceId,
        'components': [
          {
            'id': 'root',
            'component': 'Column',
            'children': ['header', 'stats', 'divider', ...tasks.map(_rowId)],
          },
          {'id': 'header', 'component': 'Text', 'text': 'Today'},
          {
            'id': 'stats',
            'component': 'Text',
            'text': '${open.length} open · ${done.length} done',
          },
          {'id': 'divider', 'component': 'Divider'},
          for (final task in tasks)
            {
              'id': _rowId(task),
              'component': 'Text',
              'text': '${task['done'] == true ? '✓' : '•'} ${task['title']}',
            },
        ],
      },
    },
  ];
}

const basicCatalogId = 'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json';

String _rowId(Map<String, Object?> task) =>
    'task${task['id'] ?? task['title'] ?? 'x'}';

List<Map<String, Object?>> _tasks(Map<String, Object?> body) {
  final t = body['tasks'];
  if (t is Map && t['tasks'] is List) {
    return (t['tasks']! as List).cast<Map<String, Object?>>();
  }
  if (t is List) return t.cast<Map<String, Object?>>();
  return const [];
}

Future<Map<String, Object?>> _body(HttpRequest request) async {
  final raw = await utf8.decoder.bind(request).join();
  if (raw.trim().isEmpty) return const {};
  return jsonDecode(raw) as Map<String, Object?>;
}

Future<void> _json(HttpResponse response, int status, Object? payload) async {
  response
    ..statusCode = status
    ..headers.contentType = ContentType.json
    ..write(jsonEncode(payload));
  await response.close();
}

void _cors(HttpResponse response) => response.headers
  ..set('access-control-allow-origin', '*')
  ..set('access-control-allow-headers', 'content-type')
  ..set('access-control-allow-methods', 'POST, GET, OPTIONS');

String? _flag(List<String> args, String name) {
  final i = args.indexOf(name);
  return i == -1 || i + 1 >= args.length ? null : args[i + 1];
}
