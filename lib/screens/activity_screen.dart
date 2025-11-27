import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:pedometer/pedometer.dart';
import 'package:hive/hive.dart';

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
  DateTime? startTime;

  int stepsStart = 0;
  int stepsEnd = 0;
  double motionScore = 0;

  Map<String, dynamic>? analysisData;

  final Map<String, double> metValues = {
    "Walking": 3.5,
    "Running": 7.5,
    "Gym Workout": 8.0,
    "Low Activity": 2.0,
  };

  //–––––––––– START TRACKING ––––––––––
  void _startTracking() {
    if (weightController.text.isEmpty) {
      _showSnack("Enter weight first");
      return;
    }

    startTime = DateTime.now();
    motionScore = 0;
    stepsStart = 0;
    stepsEnd = 0;

    stepSub = Pedometer.stepCountStream.listen((event) {
      if (stepsStart == 0) stepsStart = event.steps;
      stepsEnd = event.steps;
    });

    accelSub = accelerometerEventStream().listen((event) {
      final magnitude = sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
      motionScore += magnitude;
    });

    setState(() => isTracking = true);
  }

  //–––––––––– STOP + ANALYZE ––––––––––
  void _stopTracking() {
    accelSub?.cancel();
    stepSub?.cancel();

    final duration = DateTime.now().difference(startTime!).inMinutes;
    final steps = stepsEnd - stepsStart;

    _performRealAnalysis(duration, steps, motionScore);

    setState(() => isTracking = false);
  }

  //–––––––––– PROCESS ANALYSIS ––––––––––
  void _performRealAnalysis(int duration, int steps, double motion) {

    if (duration == 0) {
      _showSnack("Track activity for at least 1 minute");
      return;
    }

    final weight = double.parse(weightController.text);
    final height = double.tryParse(heightController.text);

    final double intensity = motion / duration;
    final String detected = _detectActivity(steps, intensity);

    final met = metValues[detected] ?? 4;
    final calories = (met * 3.5 * weight / 200) * duration;

    double? bmi;
    if (height != null && height > 0) {
      bmi = weight / pow(height / 100, 2);
    }

    _saveResult(detected, calories, duration, bmi, steps);

    setState(() {
      analysisData = {
        "Detected Activity": detected,
        "Steps": steps,
        "Duration": "$duration min",
        "Calories Burned": "${calories.toStringAsFixed(1)} kcal",
        "BMI": bmi?.toStringAsFixed(1) ?? "N/A",
      };
    });
  }

  //–––––––––– ACTIVITY DETECTION RULES ––––––––––
  String _detectActivity(int steps, double intensity) {
    if (steps > 140) return "Running";
    if (steps > 70) return "Walking";
    if (intensity > 30) return "Gym Workout";
    return "Low Activity";
  }

  //–––––––––– SAVE LOCALLY ––––––––––
  void _saveResult(String activity, double calories, int duration, double? bmi, int steps) {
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
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5FAFA),
      appBar: AppBar(
        title: const Text("Smart Activity Tracking"),
        backgroundColor: Colors.teal,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack ?? () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            const Text("Enter Your Details", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),

            TextField(controller: weightController, keyboardType: TextInputType.number, decoration: _input("Weight (kg)")),
            const SizedBox(height: 12),
            TextField(controller: heightController, keyboardType: TextInputType.number, decoration: _input("Height (cm) (optional)")),
            const SizedBox(height: 20),

            Center(
              child: GestureDetector(
                onTap: () => isTracking ? _stopTracking() : _startTracking(),
                child: Container(
                  height: 56,
                  width: 220,
                  decoration: BoxDecoration(
                    color: isTracking ? Colors.redAccent : Colors.teal,
                    borderRadius: BorderRadius.circular(40),
                  ),
                  child: Center(
                    child: Text(
                      isTracking ? "STOP & ANALYZE" : "START ACTIVITY",
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 30),

            if (analysisData != null) ...[
              const Text("Activity Results", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),

              ...analysisData!.entries.map((e) => Card(
                child: ListTile(
                  leading: const Icon(Icons.analytics, color: Colors.teal),
                  title: Text(e.key, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(e.value.toString()),
                ),
              )),
            ]
          ],
        ),
      ),
    );
  }
}