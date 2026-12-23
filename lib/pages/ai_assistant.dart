import 'package:flutter/material.dart';

import '../services/ai_service.dart';
import '../theme/app_theme.dart';

const _red = AppPalette.brand;
const _grey = AppPalette.muted;
const _greeting =
    'Hi! I am your EyeFlow assistant. Ask me about batches, stock levels or costs.';
const _prompt =
    'You are the EyeFlow assistant for a bakery. '
    'Answer in short plain text, no Markdown. Get every figure from the tools, '
    'never guess. If the tools do not return it, say you do not have it.';

class AiAssistantPage extends StatefulWidget {
  const AiAssistantPage({super.key, this.service});

  final AiService? service;

  @override
  State<AiAssistantPage> createState() => _AiAssistantPageState();
}

class _AiAssistantPageState extends State<AiAssistantPage> {
  late final AiService _ai = widget.service ?? EdgeAiService();
  final _input = TextEditingController();
  final List<ChatTurn> _turns = [];
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _ask([String? question]) async {
    final text = (question ?? _input.text).trim();
    if (text.isEmpty || _busy) return;
    _input.clear();
    _turns.add(ChatTurn(text, fromUser: true));
    await _send();
  }

  /// Also used by Retry, so a failed question is not typed twice.
  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final answer = await _ai.reply(_prompt, List.of(_turns));
      _turns.add(ChatTurn(answer.text, fromUser: false, card: answer.card));
    } on AiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Something went wrong. Try again.';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      const _Bubble(ChatTurn(_greeting, fromUser: false)),
      for (final t in _turns) _Bubble(t),
      if (_busy) const _Bubble(ChatTurn('Thinking...', fromUser: false)),
      if (_error != null)
        Row(
          children: [
            Expanded(
              child: Text(_error!, style: const TextStyle(color: _red)),
            ),
            TextButton(onPressed: _send, child: const Text('Retry')),
          ],
        ),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: AppPalette.shell,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.maybePop(context),
          icon: Transform.flip(
            flipX: true,
            child: const Icon(Icons.play_arrow, color: _red, size: 30),
          ),
        ),
        title: const _Wordmark(size: 22, base: Colors.white),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 12),
            const _Wordmark(size: 28, base: Colors.black, suffix: ' AI'),
            const Text(
              'Ask about batches, stock & costs',
              style: TextStyle(color: _grey),
            ),
            // Reversed so the newest message stays in view.
            Expanded(
              child: ListView(
                reverse: true,
                padding: const EdgeInsets.all(14),
                children: items.reversed.toList(),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  for (final q in [
                    'Low stock items',
                    'Todays batches',
                    'Highest wastage',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: OutlinedButton(
                        onPressed: _busy ? null : () => _ask(q),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _red,
                          minimumSize: const Size(0, 54),
                          side: const BorderSide(color: _red),
                          shape: const RoundedRectangleBorder(),
                        ),
                        child: Text(q),
                      ),
                    ),
                ],
              ),
            ),
            _inputBar(),
          ],
        ),
      ),
    );
  }

  Widget _inputBar() {
    return Container(
      height: 52,
      margin: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      decoration: BoxDecoration(border: Border.all(color: _red, width: 2)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 58,
            color: _red,
            alignment: Alignment.center,
            child: const Text(
              'ASK',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: _input,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _ask(),
              decoration: const InputDecoration(
                hintText: 'Type your question...',
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
              ),
            ),
          ),
          Material(
            color: Colors.black,
            child: IconButton(
              tooltip: 'Send',
              onPressed: _busy ? null : () => _ask(),
              icon: const Icon(Icons.play_arrow, color: _red, size: 30),
            ),
          ),
        ],
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.size, required this.base, this.suffix = ''});
  final double size;
  final Color base;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w900,
          color: base,
        ),
        children: [
          const TextSpan(text: 'EYE '),
          TextSpan(
            text: 'FLOW$suffix',
            style: const TextStyle(color: _red),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.turn);
  final ChatTurn turn;

  @override
  Widget build(BuildContext context) {
    final batch = turn.card;

    return Align(
      alignment: turn.fromUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        color: turn.fromUser ? _red : Colors.black,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(turn.text, style: const TextStyle(color: Colors.white)),
            if (batch != null)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: _red, width: 2),
                ),
                child: Column(
                  children: [
                    for (final e in batch.entries)
                      Row(
                        children: [
                          SizedBox(
                            width: 90,
                            child: Text(
                              e.key,
                              style: const TextStyle(
                                fontSize: 11,
                                color: _grey,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              e.value,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
