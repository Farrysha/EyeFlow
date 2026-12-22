import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ChatTurn {
  const ChatTurn(this.text, {required this.fromUser});
  final String text;
  final bool fromUser;
}

/// A message that is safe to show to the user.
class AiException implements Exception {
  const AiException(this.message);
  final String message;
}

// Implementation from OpenRouter
abstract class AiService {
  Future<String> reply(String systemPrompt, List<ChatTurn> history);
}

/// TESTING ONLY. A key passed with --dart-define ends up inside the app,
class OpenRouterService implements AiService {
  static const _key = String.fromEnvironment('OPENROUTER_API_KEY');
  static const _model = String.fromEnvironment(
    'OPENROUTER_MODEL',
    defaultValue: 'google/gemma-4-31b-it:free',
  );

  @override
  Future<String> reply(String systemPrompt, List<ChatTurn> history) async {
    if (kReleaseMode) {
      throw const AiException('The assistant is not set up for release yet.');
    }
    if (_key.isEmpty) {
      throw const AiException(
        'No API key. Run with --dart-define=OPENROUTER_API_KEY=...',
      );
    }
    final http.Response res;
    try {
      res = await http
          .post(
            Uri.parse('https://openrouter.ai/api/v1/chat/completions'),
            headers: {
              'Authorization': 'Bearer $_key',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              // OpenRouter tries these in order.
              'models': <String>{_model, 'openrouter/free'}.toList(),
              'messages': [
                {'role': 'system', 'content': systemPrompt},
                for (final t in history)
                  {
                    'role': t.fromUser ? 'user' : 'assistant',
                    'content': t.text,
                  },
              ],
            }),
          )
          .timeout(const Duration(seconds: 45));
    } catch (_) {
      throw const AiException(
        'Could not reach the assistant. Check your connection and try again.',
      );
    }
    if (res.statusCode == 429) {
      throw const AiException(
        'Free model limit reached. Wait a minute and try again.',
      );
    }
    if (res.statusCode != 200) {
      throw AiException('The assistant returned error ${res.statusCode}.');
    }
    try {
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      final text = (data['choices'][0]['message']['content'] as String).trim();
      if (text.isNotEmpty) return text;
    } catch (_) {}
    throw const AiException('The assistant sent an empty reply. Try again.');
  }
}
