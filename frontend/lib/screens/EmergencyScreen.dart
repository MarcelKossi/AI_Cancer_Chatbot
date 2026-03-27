import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_tts/flutter_tts.dart';

class EmergencyScreen extends StatefulWidget {
  final VoidCallback? onBack;
  const EmergencyScreen({super.key, this.onBack});

  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen> {
  bool _loading = true;
  String? _country;
  Position? _position;
  String? _selectedNumber;
  stt.SpeechToText _speech = stt.SpeechToText();
  bool _listening = false;
  String _lastWords = '';

  final FlutterTts _tts = FlutterTts();

  final Color softRed = const Color(0xFFFF6B6B);

  final Map<String, List<String>> emergencyNumbers = {
    'US': ['911'],
    'IN': ['112', '108'],
    'GB': ['999', '112'],
    'MW': ['997', '999', '112'],
    'DEFAULT': ['112', '911']
  };

  @override
  void initState() {
    super.initState();
    _setup();
  }

  Future<void> _setup() async {
    await Permission.location.request();
    await Permission.microphone.request();
    await _initTTS();
    await _getLocation();
    await _initSpeech();
    setState(() => _loading = false);
  }

  Future<void> _initTTS() async {
    await _tts.setLanguage("en-US");
    await _tts.setSpeechRate(0.4);
  }

  Future<void> _getLocation() async {
    try {
      bool enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return;

      LocationPermission perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.deniedForever || perm == LocationPermission.denied) return;

      Position pos = await Geolocator.getCurrentPosition();
      setState(() => _position = pos);

      List<Placemark> placemark = await placemarkFromCoordinates(pos.latitude, pos.longitude);
      if (placemark.isNotEmpty) {
        final iso = placemark.first.isoCountryCode;
        setState(() {
          _country = iso;
          _selectedNumber = emergencyNumbers[iso]?.first ?? emergencyNumbers['DEFAULT']!.first;
        });
      }
    } catch (_) {}
  }

  Future<void> _initSpeech() async {
    bool ok = await _speech.initialize();
    if (ok) _start();
  }

  void _start() {
    setState(() => _listening = true);
    _speech.listen(onResult: (res) {
      _lastWords = res.recognizedWords.toLowerCase();
      _checkVoiceTrigger(_lastWords);
      setState(() {});
    });
  }

  void _stop() {
    _speech.stop();
    setState(() => _listening = false);
  }

  void _checkVoiceTrigger(String w) async {
    final keywords = ["help", "emergency", "ambulance", "hospital", "sos"];

    for (final k in keywords) {
      if (w.contains(k)) {
        await _tts.speak("Calling emergency services now.");
        await _makeCall(_selectedNumber ?? emergencyNumbers['DEFAULT']!.first);
        break;
      }
    }
  }

  Future<void> _makeCall(String n) async {
    final uri = Uri.parse("tel:$n");
    if (await canLaunchUrl(uri)) launchUrl(uri);
  }

  Widget _numTile(String label, String number) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(width: 6, color: softRed)),
        boxShadow: [
          BoxShadow(color: Colors.black12.withOpacity(0.05), blurRadius: 6, offset: const Offset(0, 3)),
        ],
      ),
      child: ListTile(
        leading: Icon(Icons.phone, color: softRed),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(number, style: const TextStyle(fontSize: 16)),
        trailing: ElevatedButton.icon(
          onPressed: () => _makeCall(number),
          icon: const Icon(Icons.call),
          label: const Text("Call"),
          style: ElevatedButton.styleFrom(backgroundColor: softRed),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5FAFA),
      appBar: AppBar(
        title: const Text("Emergency"),
        backgroundColor: Colors.teal,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack ?? () => Navigator.pop(context),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            Text(
              'Your location: ${_position != null ? "${_position!.latitude}, ${_position!.longitude}" : "Unavailable"}',
            ),
            const SizedBox(height: 8),
            Text(
              'Detected Country: ${_country ?? "Unknown"}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),

            if (_selectedNumber != null) _numTile("Primary Emergency", _selectedNumber!),

            const SizedBox(height: 10),
            const Text("Other Numbers:", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),

            ...((emergencyNumbers[_country] ?? emergencyNumbers['DEFAULT']!) as List<String>)
                .map((n) => _numTile("Emergency", n)),

            const SizedBox(height: 16),

            Center(
              child: GestureDetector(
                onTap: _listening ? _stop : _start,
                child: Container(
                  height: 56,
                  width: 170,
                  decoration: BoxDecoration(
                    color: softRed,
                    borderRadius: BorderRadius.circular(40),
                  ),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_listening ? Icons.mic_off : Icons.mic, color: Colors.white),
                        const SizedBox(width: 10),
                        Text(
                          _listening ? "Stop Listening" : "Voice SOS",
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            if (_lastWords.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text("Heard: $_lastWords"),
              )
          ],
        ),
      ),
    );
  }
}
