// lib/chatbot/widgets/chat_input.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';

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
  final AudioRecorder _recorder = AudioRecorder();

  bool _sending = false;
  bool _isRecording = false;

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

    await widget.onSendFile!(
      File(picked.path),
      'image/jpeg',
    );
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
  Future<void> _startRecording() async {
    if (widget.onSendAudio == null) return;

    final mic = await Permission.microphone.request();
    if (!mic.isGranted) return;

    final dir = await getApplicationDocumentsDirectory();
    final path =
        '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
      ),
      path: path,
    );

    setState(() => _isRecording = true);
  }

  Future<void> _stopRecording() async {
    final path = await _recorder.stop();
    setState(() => _isRecording = false);

    if (path == null || widget.onSendAudio == null) return;

    await widget.onSendAudio!(
      File(path),
      'audio/m4a',
    );
  }

  Future<void> _pickAudioFile() async {
    if (widget.onSendAudio == null) return;

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['m4a', 'mp3', 'wav', 'aac', 'ogg'],
    );

    if (result == null || result.files.single.path == null) return;

    final file = File(result.files.single.path!);
    final ext = result.files.single.extension ?? 'm4a';

    await widget.onSendAudio!(file, 'audio/$ext');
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
              leading:
              Icon(_isRecording ? Icons.stop : Icons.mic, color: Colors.teal),
              title: Text(_isRecording ? "Stop recording" : "Record voice"),
              onTap: () {
                Navigator.pop(context);
                _isRecording ? _stopRecording() : _startRecording();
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
              icon: Icon(
                Icons.mic,
                color: _isRecording ? Colors.red : Colors.teal,
              ),
            ),
            Expanded(
              child: TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 6,
                decoration: InputDecoration(
                  hintText:
                  _isRecording ? 'Recording…' : 'Type a message...',
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                ),
                enabled: !_isRecording,
                onSubmitted: (_) {
                  if (!_sending) _handleSendPressed();
                },
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _sending || _isRecording ? null : _handleSendPressed,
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
