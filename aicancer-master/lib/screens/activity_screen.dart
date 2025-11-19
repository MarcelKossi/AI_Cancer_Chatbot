import 'package:flutter/material.dart';
import 'dart:math';

class ActivityScreen extends StatefulWidget {
  final VoidCallback? onBack;
  const ActivityScreen({super.key, this.onBack});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  String? selectedActivity;
  final TextEditingController customActivityController = TextEditingController();
  final TextEditingController weightController = TextEditingController();
  final TextEditingController heightController = TextEditingController();
  final TextEditingController durationController = TextEditingController();
  Map<String, dynamic>? analysisData;

  final Map<String, double> metValues = {
    "Walking": 3.5,
    "Running": 7.5,
    "Cycling": 6.8,
    "Yoga": 2.5,
    "Swimming": 6.0,
    "Dancing": 5.5,
    "Gym Workout": 8.0,
    "Meditation": 1.5,
  };

  void _performAnalysis() {
    final activity = selectedActivity ??
        (customActivityController.text.isNotEmpty
            ? customActivityController.text
            : "");

    if (activity.isEmpty) {
      _showSnack("Please select or enter an activity");
      return;
    }

    if (weightController.text.isEmpty || durationController.text.isEmpty) {
      _showSnack("Please enter weight and duration");
      return;
    }

    final double? weight = double.tryParse(weightController.text);
    final double? height = double.tryParse(heightController.text);
    final double? duration = double.tryParse(durationController.text);

    if (weight == null || duration == null) {
      _showSnack("Invalid number format");
      return;
    }

    double met = metValues[activity] ?? 4.0; // default moderate activity
    double caloriesPerMin = (met * 3.5 * weight) / 200;
    double totalCalories = caloriesPerMin * duration;

    double? bmi;
    if (height != null && height > 0) {
      bmi = weight / pow(height / 100, 2);
    }

    setState(() {
      analysisData = {
        "Activity": activity,
        "Calories Burned": "${totalCalories.toStringAsFixed(1)} kcal",
        "Duration": "$duration min",
        "BMI": bmi != null ? bmi.toStringAsFixed(1) : "N/A",
        "Health Tip": _getHealthTip(activity, totalCalories)
      };
    });
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String _getHealthTip(String activity, double calories) {
    if (activity == "Running") {
      return "Great job! Stay hydrated and stretch afterward.";
    } else if (activity == "Walking") {
      return "Daily walks help improve heart health and endurance.";
    } else if (activity == "Cycling") {
      return "Cycling strengthens legs and improves stamina.";
    } else if (activity == "Yoga") {
      return "Yoga helps improve flexibility and reduce stress.";
    } else if (activity == "Gym Workout") {
      return "Remember to maintain proper form during exercises.";
    } else if (activity == "Meditation") {
      return "Meditation improves focus and mental clarity.";
    }
    return "Keep moving! Consistency brings lasting health results.";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Activity Analysis"),
        backgroundColor: Colors.blueAccent,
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
            const Text(
              "Track Your Activity 🔥",
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: selectedActivity,
              decoration: InputDecoration(
                labelText: "Choose Activity",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              items: metValues.keys
                  .map((a) => DropdownMenuItem(
                value: a,
                child: Text(a),
              ))
                  .toList(),
              onChanged: (value) {
                setState(() {
                  selectedActivity = value;
                });
              },
            ),
            const SizedBox(height: 12),
            const Center(child: Text("OR")),
            const SizedBox(height: 12),
            TextField(
              controller: customActivityController,
              decoration: InputDecoration(
                labelText: "Enter Custom Activity",
                hintText: "e.g., Skipping, Hiking",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: weightController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: "Weight (kg)",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: heightController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: "Height (cm) (optional)",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: durationController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: "Duration (minutes)",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: ElevatedButton.icon(
                onPressed: _performAnalysis,
                icon: const Icon(Icons.analytics),
                label: const Text("Analyze Activity"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  padding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 30),
            if (analysisData != null) ...[
              const Text(
                "Activity Insights 🔍",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              ...analysisData!.entries.map(
                    (entry) => Card(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  elevation: 2,
                  child: ListTile(
                    leading:
                    const Icon(Icons.fitness_center, color: Colors.blueAccent),
                    title: Text(entry.key,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(entry.value.toString()),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
