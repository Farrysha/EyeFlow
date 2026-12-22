// Runs only the chatbot
// flutter run -t lib/ai_preview.dart --dart-define=OPENROUTER_API_KEY=...
import 'package:flutter/material.dart';

import 'pages/ai_assistant.dart';

void main() => runApp(
  const MaterialApp(debugShowCheckedModeBanner: false, home: AiAssistantPage()),
);
