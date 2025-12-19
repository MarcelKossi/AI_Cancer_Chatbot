// lib/chatbot/widgets/chat_input.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_sound_record/flutter_sound_record.dart';
import 'package:permission_handler/permission_handler.dart';

typedef SendCallback = Future<void> Function(String text);
typedef SendFileCallback = Future<void> Function(File file, String mimeType);

class ChatInput extends StatefulWidget {
  final SendCallback onSend;
  final SendFileCallback? onSendFile;
  final SendFileCallback? onSendAudio;

  const ChatInput({
    super.key,
    required this.onSend,
    this.onSendFile,
    this.onSendAudio,
  });

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  final TextEditingController _controller = TextEditingController();
  final FlutterSoundRecord _recorder = FlutterSoundRecord();

  bool _sending = false;
  bool _recording = false;
  String? _recordPath;

  @override
  void dispose() {
    _controller.dispose();
    _recorder.dispose();
    super.dispose();
  }

  // ================= TEXT =================
  Future<void> _sendText() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    setState(() => _sending = true);
    try {
      await widget.onSend(text);
      _controller.clear();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // ================= IMAGE =================
  Future<void> _pickImage(ImageSource source) async {
    if (widget.onSendFile == null) return;

    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      imageQuality: 85,
    );

    if (picked == null) return;

    await widget.onSendFile!(
      File(picked.path),
      'image/jpeg',
    );
  }

  void _showImageOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take photo'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  // ================= AUDIO RECORD =================
  Future<void> _toggleRecording() async {
    if (widget.onSendAudio == null) return;

    if (_recording) {
      await _recorder.stop();
      setState(() => _recording = false);

      if (_recordPath != null) {
        await widget.onSendAudio!(
          File(_recordPath!),
          'audio/wav',
        );
      }
      return;
    }

    final mic = await Permission.microphone.request();
    if (!mic.isGranted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Microphone permission denied')),
      );
      return;
    }

    final dir = await getTemporaryDirectory();
    _recordPath =
    '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.wav';

    await _recorder.start(path: _recordPath!);
    setState(() => _recording = true);
  }

  // ================= AUDIO FILE =================
  Future<void> _pickAudioFile() async {
    if (widget.onSendAudio == null) return;

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['mp3', 'wav', 'm4a', 'aac', 'ogg'],
    );

    if (result == null || result.files.single.path == null) return;

    final file = File(result.files.single.path!);
    final ext = result.files.single.extension ?? 'mpeg';

    await widget.onSendAudio!(
      file,
      'audio/$ext',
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
              tooltip: 'Send image',
              icon: const Icon(Icons.photo, color: Colors.teal),
              onPressed: _showImageOptions,
            ),

            IconButton(
              tooltip: _recording ? 'Stop recording' : 'Record voice',
              icon: Icon(
                _recording ? Icons.stop : Icons.mic,
                color: _recording ? Colors.red : Colors.teal,
              ),
              onPressed: _toggleRecording,
            ),

            IconButton(
              tooltip: 'Upload audio file',
              icon: const Icon(Icons.attach_file, color: Colors.teal),
              onPressed: _pickAudioFile,
            ),

            Expanded(
              child: TextField(
                controller: _controller,
                decoration: InputDecoration(
                  hintText:
                  _recording ? 'Recording voice…' : 'Type a message…',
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
                  if (!_sending && !_recording) _sendText();
                },
              ),
            ),

            const SizedBox(width: 8),

            GestureDetector(
              onTap: _sending || _recording ? null : _sendText,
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
                    AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
                    : const Icon(
                  Icons.send,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
