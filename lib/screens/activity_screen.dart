import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:pedometer/pedometer.dart';
import 'package:hive/hive.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class ActivityScreen extends StatefulWidget {
  final VoidCallback? onBack;
  const ActivityScreen({super.key, this.onBack});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {

  final TextEditingController weightController = TextEditingController();
  final TextEditingController heightController = TextEditingController();

  StreamSubscription? accelSub;
  StreamSubscription? stepSub;

  bool isTracking = false;
  bool stepSupported = true;

  DateTime? startTime;
  Timer? uiTimer;
  int elapsedSeconds = 0;

  int stepsStart = -1;
  int stepsEnd = 0;
  double motionScore = 0;

  String selectedActivity = "Walking";

  Map<String, dynamic>? analysisData;

  final List<String> activities = ["Walking", "Running", "Gym Workout"];

  final Map<String, double> metValues = {
    "Walking": 3.8,
    "Running": 8.5,
    "Gym Workout": 7.0,
  };

  //──────────── PERMISSION ────────────
  Future<bool> _requestPermission() async {
    final status = await Permission.activityRecognition.request();
    return status.isGranted;
  }

  //──────────── START ────────────
  Future<void> _startTracking() async {
    if (weightController.text.isEmpty) {
      _showSnack("Enter weight");
      return;
    }

    if (!await _requestPermission()) {
      _showSnack("Activity permission required");
      return;
    }

    await WakelockPlus.enable();

    startTime = DateTime.now();
    elapsedSeconds = 0;
    stepsStart = -1;
    stepsEnd = 0;
    motionScore = 0;
    stepSupported = true;
    analysisData = null;

    // STEP SENSOR
    stepSub = Pedometer.stepCountStream.listen(
          (event) {
        if (stepsStart == -1) stepsStart = event.steps;
        stepsEnd = event.steps;
      },
      onError: (_) => stepSupported = false,
    );

    // ACCELEROMETER
    accelSub = accelerometerEvents.listen((event) {
      motionScore += sqrt(event.x * event.x +
          event.y * event.y +
          event.z * event.z);
    });

    // TIMER
    uiTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => elapsedSeconds++);
    });

    setState(() => isTracking = true);
  }

  //──────────── STOP ────────────
  void _stopTracking() {
    accelSub?.cancel();
    stepSub?.cancel();
    uiTimer?.cancel();
    WakelockPlus.disable();

    final steps = stepsEnd - (stepsStart < 0 ? stepsEnd : stepsStart);

    if (selectedActivity != "Gym Workout") {
      _analyze(elapsedSeconds, steps);
    }

    setState(() => isTracking = false);
  }

  //──────────── ANALYSIS ────────────
  void _analyze(int seconds, int steps) {
    if (seconds < 10) {
      _showSnack("Track at least 10 seconds");
      return;
    }

    final weight = double.parse(weightController.text);
    final height = double.tryParse(heightController.text);

    final met = metValues[selectedActivity] ?? 4;
    final calories = (met * 3.5 * weight / 200) * (seconds / 60);

    double? bmi;
    if (height != null && height > 0) {
      bmi = weight / pow(height / 100, 2);
    }

    Hive.box("activity_reports").add({
      "activity": selectedActivity,
      "calories": calories,
      "seconds": seconds,
      "steps": steps,
      "bmi": bmi,
      "time": DateTime.now().toIso8601String()
    });

    setState(() {
      analysisData = {
        "Activity": selectedActivity,
        "Duration": _formatTime(seconds),
        "Steps": stepSupported ? steps : "Not supported",
        "Calories": "${calories.toStringAsFixed(2)} kcal",
        "BMI": bmi?.toStringAsFixed(1) ?? "N/A",
      };
    });
  }

  String _formatTime(int s) =>
      "${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}";

  void _showSnack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  InputDecoration _input(String label) => InputDecoration(
    labelText: label,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
  );

  @override
  void dispose() {
    accelSub?.cancel();
    stepSub?.cancel();
    uiTimer?.cancel();
    weightController.dispose();
    heightController.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  //──────────── UI ────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar:
      AppBar(title: const Text("Activity Tracker"), backgroundColor: Colors.teal),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(children: [

          DropdownButtonFormField<String>(
            value: selectedActivity,
            items: activities
                .map((String a) =>
                DropdownMenuItem<String>(value: a, child: Text(a)))
                .toList(),
            onChanged: isTracking
                ? null
                : (String? v) => setState(() => selectedActivity = v!),
            decoration: _input("Activity"),
          ),

          const SizedBox(height: 10),

          // ✅ WEIGHT FIELD RESTORED
          TextField(
            controller: weightController,
            enabled: !isTracking,
            keyboardType: TextInputType.number,
            decoration: _input("Weight (kg)"),
          ),

          const SizedBox(height: 10),

          TextField(
            controller: heightController,
            enabled: !isTracking,
            keyboardType: TextInputType.number,
            decoration: _input("Height (cm)"),
          ),

          const SizedBox(height: 20),

          Text(_formatTime(elapsedSeconds),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),

          const SizedBox(height: 16),

          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isTracking ? Colors.red : Colors.teal,
              minimumSize: const Size(200, 55),
            ),
            onPressed: () => isTracking ? _stopTracking() : _startTracking(),
            child: Text(isTracking ? "STOP" : "START"),
          ),

          const SizedBox(height: 10),

          if (selectedActivity == "Gym Workout" && !isTracking)
            ElevatedButton(
              onPressed: () {
                final steps = stepsEnd -
                    (stepsStart < 0 ? stepsEnd : stepsStart);
                _analyze(elapsedSeconds, steps);
              },
              child: const Text("ANALYZE GYM SESSION"),
            ),

          const SizedBox(height: 30),

          if (analysisData != null)
            ...analysisData!.entries.map((e) => ListTile(
              title: Text(e.key,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(e.value.toString()),
            )),
        ]),
      ),
    );
  }
}
