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

class _ActivityScreenState extends State<ActivityScreen>
    with WidgetsBindingObserver {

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

  final List<String> activities = [
    "Walking",
    "Running",
    "Gym Workout",
  ];

  final Map<String, double> metValues = {
    "Walking": 3.8,
    "Running": 8.5,
    "Gym Workout": 7.0,
  };

  //──────────────── PERMISSION ────────────────
  Future<bool> _requestPermission() async {
    final status = await Permission.activityRecognition.request();
    return status.isGranted;
  }

  //──────────────── START ────────────────
  Future<void> _startTracking() async {
    if (weightController.text.isEmpty) {
      _showSnack("Enter weight");
      return;
    }

    if (!await _requestPermission()) {
      _showSnack("Activity permission required");
      return;
    }

    // Prevent screen sleep
    await WakelockPlus.enable();

    startTime = DateTime.now();
    elapsedSeconds = 0;
    stepsStart = -1;
    stepsEnd = 0;
    motionScore = 0;
    analysisData = null;
    stepSupported = true;

    // STEP SENSOR
    stepSub = Pedometer.stepCountStream.listen(
          (event) {
        if (stepsStart == -1) stepsStart = event.steps;
        stepsEnd = event.steps;
      },
      onError: (e) {
        stepSupported = false;
      },
    );

    // MOTION
    accelSub = accelerometerEvents.listen((event) {
      final m = sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
      motionScore += m;
    });

    // UI TIMER
    uiTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => elapsedSeconds++);
    });

    setState(() => isTracking = true);
  }

  //──────────────── STOP ────────────────
  void _stopTracking() {
    accelSub?.cancel();
    stepSub?.cancel();
    uiTimer?.cancel();

    // Allow screen sleep
    WakelockPlus.disable();

    final int duration = elapsedSeconds;
    final steps = stepsEnd - (stepsStart < 0 ? stepsEnd : stepsStart);

    // Auto analyze for walking/running
    if (selectedActivity != "Gym Workout") {
      _analyze(duration, steps);
    }

    setState(() => isTracking = false);
  }

  //──────────────── ANALYSIS ────────────────
  void _analyze(int seconds, int steps) {
    if (seconds < 10) {
      _showSnack("Track at least 10 seconds");
      return;
    }

    double weight = double.parse(weightController.text);
    double? height = double.tryParse(heightController.text);

    double met = metValues[selectedActivity] ?? 4;
    double minutes = seconds / 60;
    double calories = (met * 3.5 * weight / 200) * minutes;

    double? bmi;
    if (height != null && height > 0) {
      bmi = weight / pow(height / 100, 2);
    }

    _save(selectedActivity, calories, seconds, bmi, steps);

    setState(() {
      analysisData = {
        "Activity": selectedActivity,
        "Time": _formatTime(seconds),
        "Steps": stepSupported ? steps : "Not supported",
        "Calories": "${calories.toStringAsFixed(2)} kcal",
        "BMI": bmi?.toStringAsFixed(1) ?? "N/A"
      };
    });
  }

  //──────────────── SAVE ────────────────
  void _save(String activity, double calories, int seconds,
      double? bmi, int steps) {
    Hive.box("activity_reports").add({
      "activity": activity,
      "calories": calories,
      "seconds": seconds,
      "steps": steps,
      "bmi": bmi,
      "time": DateTime.now().toIso8601String()
    });
  }

  String _formatTime(int s) {
    int m = s ~/ 60;
    int sec = s % 60;
    return "${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}";
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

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

  //──────────────── UI ────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Activity Tracker"), backgroundColor: Colors.teal),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(children: [

          DropdownButtonFormField(
            value: selectedActivity,
            items: activities
                .map((a) => DropdownMenuItem(value: a, child: Text(a)))
                .toList(),
            onChanged: isTracking ? null : (v) => setState(() => selectedActivity = v!),
            decoration: _input("Activity"),
          ),

          const SizedBox(height: 10),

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

          Text(
            _formatTime(elapsedSeconds),
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),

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
              onPressed: () => _analyze(elapsedSeconds,
                  stepsEnd - (stepsStart < 0 ? stepsEnd : stepsStart)),
              child: const Text("ANALYZE GYM SESSION"),
            ),

          const SizedBox(height: 30),

          if (analysisData != null)
            ...analysisData!.entries.map((e) => ListTile(
              title: Text(e.key, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(e.value.toString()),
            )),
        ]),
      ),
    );
  }
}
