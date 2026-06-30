import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class SearchBarWidget extends StatefulWidget {
  final String query;
  final ValueChanged<String> onSubmitted;
  final bool searchAll;
  final ValueChanged<bool> onToggleSearchAll;

  const SearchBarWidget({
    super.key,
    required this.query,
    required this.onSubmitted,
    required this.searchAll,
    required this.onToggleSearchAll,
  });

  @override
  State<SearchBarWidget> createState() => _SearchBarWidgetState();
}

class _SearchBarWidgetState extends State<SearchBarWidget> {
  late stt.SpeechToText _speech;
  bool _isListening = false;
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();
    _controller = TextEditingController(text: widget.query);
  }

  @override
  void didUpdateWidget(SearchBarWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != oldWidget.query && widget.query != _controller.text) {
      _controller.text = widget.query;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _listen() async {
    if (!_isListening) {
      bool available = await _speech.initialize(
        onStatus: (val) {
          if (val == 'done' || val == 'notListening') {
            setState(() => _isListening = false);
            if (_controller.text.isNotEmpty) {
              widget.onSubmitted(_controller.text);
            }
          }
        },
        onError: (val) => setState(() => _isListening = false),
      );
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          onResult: (val) {
            setState(() {
              _controller.text = val.recognizedWords;
            });
          },
        );
      }
    } else {
      setState(() => _isListening = false);
      _speech.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ChoiceChip(
              label: const Text('Nguồn hiện tại'),
              selected: !widget.searchAll,
              onSelected: (val) {
                if (val) widget.onToggleSearchAll(false);
              },
            ),
            const SizedBox(width: 16),
            ChoiceChip(
              label: const Text('Tất cả nguồn'),
              selected: widget.searchAll,
              onSelected: (val) {
                if (val) widget.onToggleSearchAll(true);
              },
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _controller,
          decoration: InputDecoration(
            hintText: 'Nhập tên phim cần tìm...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              icon: Icon(_isListening ? Icons.mic : Icons.mic_none, color: _isListening ? Colors.red : Colors.white),
              onPressed: _listen,
              tooltip: 'Tìm kiếm bằng giọng nói',
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            filled: true,
            fillColor: Colors.white10,
          ),
          textInputAction: TextInputAction.search,
          onSubmitted: widget.onSubmitted,
        ),
      ],
    );
  }
}
