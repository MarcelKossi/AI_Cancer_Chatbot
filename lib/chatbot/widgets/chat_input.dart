// lib/chatbot/widgets/chat_input.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

typedef SendCallback = Future<void> Function(String text);
typedef SendFileCallback = Future<void> Function(File file, String mimeType);

class ChatInput extends StatefulWidget {
  final SendCallback onSend;
  final SendFileCallback? onSendFile;
  final SendFileCallback? onSendAudio;
  final String? backendBaseUrl;

  const ChatInput({
    Key? key,
    required this.onSend,
    this.onSendFile,
    this.onSendAudio,
    this.backendBaseUrl,
  }) : super(key: key);

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  final TextEditingController _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleSendPressed() async {
    final txt = _controller.text.trim();
    if (txt.isEmpty) return;
    setState(() => _sending = true);
    try {
      await widget.onSend(txt);
      _controller.clear();
    } catch (e) {
      // bubble up error via ScaffoldMessenger where used
      rethrow;
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickImage() async {
    if (widget.onSendFile == null) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return;
      final path = result.files.single.path;
      if (path == null) return;
      final file = File(path);
      final ext = result.files.single.extension ?? '';
      final mime = 'image/${ext.isNotEmpty ? ext : 'jpeg'}';
      await widget.onSendFile!(file, mime);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> _pickAudio() async {
    if (widget.onSendAudio == null) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['m4a', 'mp3', 'wav', 'aac', 'ogg'],
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return;
      final path = result.files.single.path;
      if (path == null) return;
      final file = File(path);
      final ext = result.files.single.extension ?? '';
      final mime = 'audio/${ext.isNotEmpty ? ext : 'mpeg'}';
      await widget.onSendAudio!(file, mime);
    } catch (e) {
      rethrow;
    }
  }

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
              tooltip: 'Attach voice note',
              onPressed: _pickAudio,
              icon: const Icon(Icons.mic, color: Colors.teal),
            ),
            Expanded(
              child: TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  hintText: 'Type a message...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade100,
                ),
                onSubmitted: (_) {
                  if (!_sending) _handleSendPressed();
                },
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _sending ? null : _handleSendPressed,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _sending ? Colors.grey : Colors.teal,
                  shape: BoxShape.circle,
                ),
                child: _sending
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                    : const Icon(Icons.send, color: Colors.white, size: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
