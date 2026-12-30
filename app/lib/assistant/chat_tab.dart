import 'package:material_ui/material_ui.dart';
import 'package:flutter_ai_toolkit/flutter_ai_toolkit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state.dart';
import 'agent_tools.dart';
import 'local_agent.dart';
import 'server_agent.dart';

/// The AI Toolkit tab: `LlmChatView` is the whole chat surface — streaming,
/// multi-turn history, attachments, voice. The only thing this app contributes
/// is the provider, which is exactly the seam the toolkit advertises.
class ChatTab extends ConsumerStatefulWidget {
  const ChatTab({super.key});

  @override
  ConsumerState<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends ConsumerState<ChatTab> {
  LlmProvider? _provider;
  ChangeNotifier? _disposable;
  String? _key;

  @override
  void dispose() {
    _close();
    super.dispose();
  }

  void _close() {
    // LlmProvider declares no dispose; our implementations are ChangeNotifiers,
    // so closing one is a cast, not a new abstraction.
    _disposable?.dispose();
    _disposable = null;
    _provider = null;
  }

  LlmProvider _resolve(WidgetRef ref) {
    final server = ref.watch(serverUrlProvider);
    if (_provider != null && _key == server) return _provider!;
    _close();
    _key = server;
    final tools = AgentTools(ref.read(tasksProvider.notifier));
    final LlmProvider created = server.isEmpty
        ? LocalAgent(tools)
        : ServerAgent(tools, server);
    _disposable = created as ChangeNotifier;
    return _provider = created;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final provider = _resolve(ref);
    final server = ref.watch(serverUrlProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Assistant'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Chip(
                visualDensity: VisualDensity.compact,
                avatar: Icon(
                  server.isEmpty ? Icons.memory : Icons.cloud_outlined,
                  size: 16,
                  color: scheme.primary,
                ),
                label: Text(
                  server.isEmpty ? 'local agent' : 'genkit server',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ),
        ],
      ),
      body: LlmChatView(
        provider: provider,
        welcomeMessage:
            'I can drive the task list.\n\nTry "add buy oat milk", '
            '"what is left?" or "plan my day".',
        suggestions: const [
          'add buy oat milk',
          'what is left?',
          'plan my day',
        ],
        style: LlmChatViewStyle(
          userMessageStyle: UserMessageStyle(
            textStyle: TextStyle(color: scheme.onPrimary, fontSize: 15),
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          llmMessageStyle: LlmMessageStyle(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
      ),
    );
  }
}
