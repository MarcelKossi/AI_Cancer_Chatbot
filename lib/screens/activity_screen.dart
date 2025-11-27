import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:pedometer/pedometer.dart';
import 'package:hive/hive.dart';
import 'package:permission_handler/permission_handler.dart';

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

  //──────────── PERMISSION HANDLING ────────────
  Future<bool> _requestActivityPermission() async {
    final status = await Permission.activityRecognition.request();
    return status.isGranted;
  }

  //──────────── START TRACKING ────────────
  Future<void> _startTracking() async {
    if (weightController.text.isEmpty) {
      _showSnack("Enter weight first");
      return;
    }

    bool granted = await _requestActivityPermission();
    if (!granted) {
      _showSnack("Activity permission required for step counting");
      return;
    }

    // Always start NEW session
    startTime = DateTime.now();
    motionScore = 0;
    stepsStart = -1;
    stepsEnd = 0;
    analysisData = null;
    stepSupported = true;

    stepSub = Pedometer.stepCountStream.listen(
          (event) {
        if (stepsStart == -1) stepsStart = event.steps;
        stepsEnd = event.steps;
      },
      onError: (e) {
        stepSupported = false;
      },
    );

    accelSub = accelerometerEvents.listen((event) {
      final magnitude =
      sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
      motionScore += magnitude;
    });

    setState(() => isTracking = true);
  }

  //──────────── STOP TRACKING ────────────
  void _stopTracking() {
    accelSub?.cancel();
    stepSub?.cancel();

    final duration = DateTime.now().difference(startTime!).inMinutes;
    final steps = stepsEnd - (stepsStart < 0 ? stepsEnd : stepsStart);

    // Walking & Running auto analyze
    if (selectedActivity == "Walking" || selectedActivity == "Running") {
      _performAnalysis(duration, steps);
    }

    setState(() => isTracking = false);
  }

  //──────────── ANALYSIS ────────────
  void _performAnalysis(int duration, int steps) {
    if (duration < 1) {
      _showSnack("Track activity for at least 1 minute");
      return;
    }

    final double weight = double.parse(weightController.text);
    final double? height = double.tryParse(heightController.text);

    final met = metValues[selectedActivity] ?? 4;
    final calories = (met * 3.5 * weight / 200) * duration;

    double? bmi;
    if (height != null && height > 0) {
      bmi = weight / pow(height / 100, 2);
    }

    _saveResult(selectedActivity, calories, duration, bmi, steps);

    setState(() {
      analysisData = {
        "Activity": selectedActivity,
        "Duration": "$duration min",
        "Steps": stepSupported ? steps : "Not supported",
        "Calories Burned": "${calories.toStringAsFixed(1)} kcal",
        "BMI": bmi?.toStringAsFixed(1) ?? "N/A",
      };
    });
  }

  //──────────── SAVE ────────────
  void _saveResult(
      String activity, double calories, int duration, double? bmi, int steps) {
    Hive.box("activity_reports").add({
      "activity": activity,
      "calories": calories,
      "duration": duration,
      "bmi": bmi,
      "steps": steps,
      "timestamp": DateTime.now().toIso8601String()
    });
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  InputDecoration _input(String label) {
    return InputDecoration(
      labelText: label,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: Colors.teal.shade400, width: 2),
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }

  @override
  void dispose() {
    accelSub?.cancel();
    stepSub?.cancel();
    weightController.dispose();
    heightController.dispose();
    super.dispose();
  }

  //──────────── UI ────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5FAFA),
      appBar: AppBar(
        title: const Text("Activity Tracker"),
        backgroundColor: Colors.teal,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack ?? () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [

            DropdownButtonFormField<String>(
              value: selectedActivity,
              decoration: _input("Select Activity"),
              items: activities
                  .map(
                    (a) => DropdownMenuItem(value: a, child: Text(a)),
              )
                  .toList(),
              onChanged: isTracking ? null : (val) {
                setState(() => selectedActivity = val!);
              },
            ),
            const SizedBox(height: 12),

            TextField(
              controller: weightController,
              enabled: !isTracking,
              keyboardType: TextInputType.number,
              decoration: _input("Weight (kg)"),
            ),
            const SizedBox(height: 12),

            TextField(
              controller: heightController,
              enabled: !isTracking,
              keyboardType: TextInputType.number,
              decoration: _input("Height (cm)"),
            ),
            const SizedBox(height: 20),

            GestureDetector(
              onTap: () => isTracking ? _stopTracking() : _startTracking(),
              child: Container(
                height: 56,
                width: 240,
                decoration: BoxDecoration(
                  color: isTracking ? Colors.red : Colors.teal,
                  borderRadius: BorderRadius.circular(40),
                ),
                child: Center(
                  child: Text(
                    isTracking ? "STOP" : "START",
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Gym manual analyze
            if (selectedActivity == "Gym Workout" && !isTracking)
              ElevatedButton(
                onPressed: () {
                  final duration =
                      DateTime.now().difference(startTime!).inMinutes;
                  final steps =
                      stepsEnd - (stepsStart < 0 ? stepsEnd : stepsStart);
                  _performAnalysis(duration, steps);
                },
                child: const Text("ANALYZE GYM SESSION"),
              ),

            const SizedBox(height: 30),

            if (analysisData != null) ...[
              const Text("Results",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ...analysisData!.entries.map(
                    (e) => Card(
                  child: ListTile(
                    leading:
                    const Icon(Icons.fitness_center, color: Colors.teal),
                    title: Text(e.key,
                        style:
                        const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(e.value.toString()),
                  ),
                ),
              ),
            ]
          ],
        ),
      ),
    );
  }
}
