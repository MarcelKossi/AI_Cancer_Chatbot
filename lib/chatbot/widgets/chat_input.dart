// lib/chatbot/widgets/chat_input.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

typedef SendCallback = Future<void> Function(String text);
typedef SendFileCallback = Future<void> Function(File file, String mimeType);

class ChatInput extends StatefulWidget {
  final SendCallback onSend;
  final SendFileCallback? onSendFile;
  final SendFileCallback? onSendAudio;

  const ChatInput({
    Key? key,
    required this.onSend,
    this.onSendFile,
    this.onSendAudio,
  }) : super(key: key);

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  final TextEditingController _controller = TextEditingController();
  final Record _recorder = Record();

  bool _sending = false;
  bool _recording = false;

  @override
  void dispose() {
    _controller.dispose();
    _recorder.dispose();
    super.dispose();
  }

  // ================= TEXT =================
  Future<void> _handleSendPressed() async {
    final txt = _controller.text.trim();
    if (txt.isEmpty) return;

    setState(() => _sending = true);
    try {
      await widget.onSend(txt);
      _controller.clear();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // ================= IMAGE =================
  Future<void> _pickImage() async {
    if (widget.onSendFile == null) return;

    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );

    if (picked == null) return;

    final file = File(picked.path);
    await widget.onSendFile!(file, 'image/jpeg');
  }

  // ================= AUDIO =================
  Future<void> _toggleRecording() async {
    if (widget.onSendAudio == null) return;

    if (_recording) {
      final path = await _recorder.stop();
      setState(() => _recording = false);

      if (path != null) {
        await widget.onSendAudio!(File(path), 'audio/aac');
      }
    } else {
      if (!await _recorder.hasPermission()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Microphone permission denied")),
        );
        return;
      }

      final dir = await getTemporaryDirectory();
      final filePath =
          '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.aac';

      await _recorder.start(
        path: filePath,
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        samplingRate: 44100,
      );

      setState(() => _recording = true);
    }
  }

  // ================= UI =================
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        color: Colors.white,
        child: Row(
          children: [
            IconButton(
              tooltip: 'Attach image',
              onPressed: _pickImage,
              icon: const Icon(Icons.photo, color: Colors.teal),
            ),

            IconButton(
              tooltip: _recording ? 'Stop recording' : 'Record voice',
              onPressed: _toggleRecording,
              icon: Icon(
                _recording ? Icons.stop_circle : Icons.mic,
                color: _recording ? Colors.redAccent : Colors.teal,
              ),
            ),

            Expanded(
              child: TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: _recording
                      ? 'Recording voice...'
                      : 'Type a message...',
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                onSubmitted: (_) {
                  if (!_sending && !_recording) {
                    _handleSendPressed();
                  }
                },
              ),
            ),

            const SizedBox(width: 8),

            GestureDetector(
              onTap:
              _sending || _recording ? null : _handleSendPressed,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _sending || _recording
                      ? Colors.grey
                      : Colors.teal,
                  shape: BoxShape.circle,
                ),
                child: _sending
                    ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor:
                    AlwaysStoppedAnimation(Colors.white),
                  ),
                )
                    : const Icon(Icons.send,
                    color: Colors.white, size: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
