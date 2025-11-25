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

    double met = metValues[activity] ?? 4.0;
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
    if (activity == "Running") return "Great job! Stay hydrated.";
    if (activity == "Walking") return "Daily walks improve heart health.";
    if (activity == "Cycling") return "Cycling strengthens legs.";
    if (activity == "Yoga") return "Yoga improves flexibility.";
    if (activity == "Meditation") return "Meditation boosts mental clarity.";
    return "Stay consistent for lasting results!";
  }

  // Input decoration with teal border
  InputDecoration _input(String label) {
    return InputDecoration(
      labelText: label,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
      ),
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
        title: const Text("Activity Analysis"),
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
            const Text(
              "Track Your Activity 🔥",
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),

            DropdownButtonFormField<String>(
              initialValue: selectedActivity,
              decoration: _input("Choose Activity"),
              items: metValues.keys
                  .map((a) => DropdownMenuItem(value: a, child: Text(a)))
                  .toList(),
              onChanged: (value) => setState(() => selectedActivity = value),
            ),
            const SizedBox(height: 12),

            const Center(child: Text("OR", style: TextStyle(fontWeight: FontWeight.bold))),
            const SizedBox(height: 12),

            TextField(controller: customActivityController, decoration: _input("Enter Custom Activity")),
            const SizedBox(height: 12),

            TextField(keyboardType: TextInputType.number, controller: weightController, decoration: _input("Weight (kg)")),
            const SizedBox(height: 12),

            TextField(keyboardType: TextInputType.number, controller: heightController, decoration: _input("Height (cm) (optional)")),
            const SizedBox(height: 12),

            TextField(keyboardType: TextInputType.number, controller: durationController, decoration: _input("Duration (minutes)")),
            const SizedBox(height: 20),

            Center(
              child: GestureDetector(
                onTap: _performAnalysis,
                child: Container(
                  height: 56,
                  width: 200,
                  decoration: BoxDecoration(
                    color: Colors.teal,
                    borderRadius: BorderRadius.circular(40),
                  ),
                  child: const Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.analytics, color: Colors.white),
                        SizedBox(width: 10),
                        Text("Analyze", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ],
                    ),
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
                    (entry) => Container(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border(left: BorderSide(width: 6, color: Colors.teal.shade400)),
                    boxShadow: [
                      BoxShadow(color: Colors.black12.withOpacity(0.05), blurRadius: 6, offset: const Offset(0, 3))
                    ],
                  ),
                  child: ListTile(
                    leading: Icon(Icons.fitness_center, color: Colors.teal.shade400),
                    title: Text(entry.key, style: const TextStyle(fontWeight: FontWeight.bold)),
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