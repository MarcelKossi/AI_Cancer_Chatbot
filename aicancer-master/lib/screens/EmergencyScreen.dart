// EmergencyScreen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_tts/flutter_tts.dart'; // 🗣️ new import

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

  final FlutterTts _tts = FlutterTts(); // 🗣️ new TTS instance

  final Map<String, List<String>> emergencyNumbers = {
    'US': ['911'],
    'IN': ['112', '108'],
    'GB': ['999', '112'],
    'MW': ['997', '999', '112'],
    'KE': ['999', '112'],
    'ZA': ['10111', '112'],
    'TZ': ['112', '999'],
    'ZW': ['999', '112'],
    'DEFAULT': ['112', '911']
  };

  @override
  void initState() {
    super.initState();
    _initEverything();
  }

  Future<void> _initEverything() async {
    await _requestPermissions();
    await _initTTS(); // 🗣️ initialize TTS first
    await _getLocationAndCountry();
    await _initSpeech();
    setState(() => _loading = false);
  }

  Future<void> _requestPermissions() async {
    await Permission.location.request();
    await Permission.microphone.request();
  }

  Future<void> _initTTS() async {
    await _tts.setLanguage("en-US");
    await _tts.setPitch(1.0);
    await _tts.setSpeechRate(0.4);
    await _tts.setVolume(1.0);
  }

  Future<void> _getLocationAndCountry() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _country = null;
          _position = null;
        });
        return;
      }

      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever || perm == LocationPermission.denied) {
        setState(() {
          _country = null;
          _position = null;
        });
        return;
      }

      Position pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.best);
      setState(() => _position = pos);

      List<Placemark> placemarks = await placemarkFromCoordinates(pos.latitude, pos.longitude);
      if (placemarks.isNotEmpty) {
        final iso = placemarks.first.isoCountryCode;
        setState(() {
          _country = iso;
          _selectedNumber = _findNumberForCountry(iso);
        });
      } else {
        setState(() => _country = null);
      }
    } catch (e) {
      setState(() {
        _country = null;
        _position = null;
      });
    }
  }

  String? _findNumberForCountry(String? iso) {
    if (iso == null) return emergencyNumbers['DEFAULT']!.first;
    if (emergencyNumbers.containsKey(iso)) {
      return emergencyNumbers[iso]!.first;
    }
    return emergencyNumbers['DEFAULT']!.first;
  }

  Future<void> _initSpeech() async {
    bool available = await _speech.initialize(
      onStatus: (status) {
        debugPrint('speech status: $status');
        if (status == 'done' && mounted) {
          _startListening();
        }
      },
      onError: (err) => debugPrint('speech error: $err'),
    );

    if (!mounted) return;

    if (available) {
      _startListening();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Speech recognition unavailable")),
      );
    }
  }

  Future<void> _startListening() async {
    bool has = await _speech.initialize();
    if (!has) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Speech recognition unavailable")));
      return;
    }
    setState(() => _listening = true);
    _speech.listen(onResult: (result) {
      setState(() => _lastWords = result.recognizedWords.toLowerCase());
      _checkForTrigger(_lastWords);
    }, listenFor: const Duration(seconds: 10));
  }

  Future<void> _stopListening() async {
    await _speech.stop();
    setState(() => _listening = false);
  }

  // 🧠 Updated: with contextual TTS + call logic
  void _checkForTrigger(String words) async {
    final triggers = {
      'help': 'Calling emergency now. Please stay calm.',
      'emergency': 'Emergency detected. Calling for help now.',
      'call emergency': 'Calling emergency services.',
      'call ambulance': 'Calling an ambulance now.',
      'ambulance': 'Calling an ambulance now.',
      'hospital': 'Calling hospital emergency now.',
      'please help': 'Calling for help now.',
      'need help': 'Calling emergency services immediately.'
    };

    for (final entry in triggers.entries) {
      if (words.contains(entry.key)) {
        debugPrint('🚨 Voice trigger detected: ${entry.key}');
        await _tts.speak(entry.value);
        await _tts.awaitSpeakCompletion(true); // ⏳ wait for TTS to finish
        _makeCall(_selectedNumber ?? emergencyNumbers['DEFAULT']!.first);
        _stopListening();
        Future.delayed(const Duration(seconds: 5), _startListening);
        break;
      }
    }
  }

  Future<void> _makeCall(String number) async {
    final uri = Uri.parse('tel:$number');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Cannot place call on this device.")));
    }
  }

  @override
  void dispose() {
    _speech.stop();
    _tts.stop();
    super.dispose();
  }

  Widget _buildNumberRow(String label, String number) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        leading: const Icon(Icons.phone, color: Colors.red),
        title: Text(label),
        subtitle: Text(number, style: const TextStyle(fontWeight: FontWeight.bold)),
        trailing: ElevatedButton.icon(
          onPressed: () => _makeCall(number),
          icon: const Icon(Icons.call),
          label: const Text("Call"),
          style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Emergency"),
        backgroundColor: Colors.red,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack ?? () => Navigator.pop(context),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  'Your location: ${_position != null ? '${_position!.latitude.toStringAsFixed(4)}, ${_position!.longitude.toStringAsFixed(4)}' : 'Unavailable'}',
                  style: const TextStyle(fontSize: 14)),
              const SizedBox(height: 8),
              Text('Detected country: ${_country ?? 'Unknown'}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              if (_selectedNumber != null)
                _buildNumberRow('Local Emergency', _selectedNumber!),
              const SizedBox(height: 6),
              ...(emergencyNumbers[_country] ??
                  emergencyNumbers['DEFAULT']!)
                  .map((num) => _buildNumberRow('Emergency', num))
                  .toList(),
              const SizedBox(height: 12),
              Center(
                child: Column(children: [
                  Text('Voice assistant: ${_listening ? "listening…" : "tap to listen"}'),
                  const SizedBox(height: 8),
                  Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ElevatedButton.icon(
                          onPressed:
                          _listening ? _stopListening : _startListening,
                          icon: Icon(_listening ? Icons.mic_off : Icons.mic),
                          label: Text(_listening ? 'Stop' : 'Listen'),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.deepOrange),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          onPressed: () => _makeCall(
                              _selectedNumber ??
                                  emergencyNumbers['DEFAULT']!.first),
                          icon: const Icon(Icons.sos),
                          label: const Text('SOS'),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              minimumSize: const Size(140, 48)),
                        ),
                      ]),
                  if (_lastWords.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text('Heard: $_lastWords',
                          style:
                          const TextStyle(color: Colors.black54)),
                    ),
                ]),
              )
            ]),
      ),
    );
  }
}
