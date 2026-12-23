import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'assistant_tools.dart';

class AiReply {
  const AiReply(this.text, {this.card});
  final String text;
  final Map<String, String>? card;
}

class ChatTurn {
  const ChatTurn(this.text, {required this.fromUser, this.card});
  final Map<String, String>? card;
  final String text;
  final bool fromUser;
}

/// A message that is safe to show to the user.
class AiException implements Exception {
  const AiException(this.message);
  final String message;
}

/// Swap the implementation for tests or another backend.
abstract class AiService {
  Future<AiReply> reply(String systemPrompt, List<ChatTurn> history);
}

/// Calls the `ai-chat` Edge Function, which holds the API key (NFR-02).
class EdgeAiService implements AiService {
  @override
  Future<AiReply> reply(String systemPrompt, List<ChatTurn> history) async {
    final messages = <Map<String, dynamic>>[
      {'role': 'system', 'content': systemPrompt},
      // Only the recent turns, to keep requests small.
      for (final t in history.skip(history.length > 11 ? history.length - 11 : 0))
        {'role': t.fromUser ? 'user' : 'assistant', 'content': t.text},
    ];
    Map<String, String>? card;

    for (var round = 0; round < 4; round++) {
      final msg = await _complete(messages);
      final calls = msg['tool_calls'] as List?;
      if (calls == null || calls.isEmpty) {
        final text = (msg['content'] as String? ?? '').trim();
        if (text.isEmpty && card == null) {
          throw const AiException('The assistant sent an empty reply. Try again.');
        }
        return AiReply(text.isEmpty ? 'Here is the batch:' : text, card: card);
      }
      messages.add(msg);
      for (final c in calls) {
        Object result;
        try {
          final raw = c['function']['arguments'] as String?;
          final out = await runTool(
            c['function']['name'] as String,
            raw == null || raw.isEmpty
                ? {}
                : jsonDecode(raw) as Map<String, dynamic>,
          );
          result = out.data;
          card = out.card ?? card;
        } catch (e) {
          debugPrint('Assistant tool failed: $e');
          result = {'error': 'Query failed'};
        }
        messages.add({
          'role': 'tool',
          'tool_call_id': c['id'],
          'content': jsonEncode(result),
        });
      }
    }
    throw const AiException('Could not finish that question. Try rephrasing it.');
  }

  Future<Map<String, dynamic>> _complete(List<Map<String, dynamic>> messages) async {
    try {
      final res = await Supabase.instance.client.functions
          .invoke('ai-chat', body: {'messages': messages, 'tools': assistantTools})
          .timeout(const Duration(seconds: 45));
      return res.data['choices'][0]['message'] as Map<String, dynamic>;
    } on FunctionException catch (e) {
      debugPrint('ai-chat failed: ${e.status} ${e.details}');
      if (e.status == 401) throw const AiException('Please log in again.');
      if (e.status == 429) {
        throw const AiException('AI limit reached. Wait a moment and try again.');
      }
      throw AiException('The assistant returned error ${e.status}.');
    } catch (e) {
      debugPrint('ai-chat failed: $e');
      throw const AiException('Could not reach the assistant. Try again.');
    }
  }
}
