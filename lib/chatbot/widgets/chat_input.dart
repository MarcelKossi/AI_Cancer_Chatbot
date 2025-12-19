// lib/chatbot/widgets/chat_input.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';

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
  Future<void> _sendImage(ImageSource source) async {
    if (widget.onSendFile == null) return;

    if (source == ImageSource.gallery) {
      final status = await Permission.photos.request();
      if (!status.isGranted) return;
    }

    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      imageQuality: 85,
    );

    if (picked == null) return;

    final file = File(picked.path);
    await widget.onSendFile!(file, 'image/jpeg');
  }

  void _showImageOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text("Take photo"),
              onTap: () {
                Navigator.pop(context);
                _sendImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo),
              title: const Text("Choose from gallery"),
              onTap: () {
                Navigator.pop(context);
                _sendImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text("Cancel"),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  // ================= AUDIO =================
  Future<void> _pickAudioFile() async {
    if (widget.onSendAudio == null) return;

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['m4a', 'mp3', 'wav', 'aac', 'ogg'],
      allowMultiple: false,
    );

    if (result == null || result.files.single.path == null) return;

    final file = File(result.files.single.path!);
    final ext = result.files.single.extension ?? 'm4a';

    await widget.onSendAudio!(file, 'audio/$ext');
  }

  Future<void> _recordAudio() async {
    if (widget.onSendAudio == null) return;

    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) return;

    // 👉 Placeholder: hook your recorder here later
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Audio recording not yet implemented")),
    );
  }

  void _showAudioOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.mic),
              title: const Text("Record voice"),
              onTap: () {
                Navigator.pop(context);
                _recordAudio();
              },
            ),
            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text("Upload audio file"),
              onTap: () {
                Navigator.pop(context);
                _pickAudioFile();
              },
            ),
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text("Cancel"),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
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
              tooltip: 'Image',
              onPressed: _showImageOptions,
              icon: const Icon(Icons.photo, color: Colors.teal),
            ),
            IconButton(
              tooltip: 'Voice',
              onPressed: _showAudioOptions,
              icon: const Icon(Icons.mic, color: Colors.teal),
            ),
            Expanded(
              child: TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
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
                    valueColor:
                    AlwaysStoppedAnimation<Color>(Colors.white),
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
