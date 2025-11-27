import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

class ReportsScreen extends StatelessWidget {
  final VoidCallback onBack;

  const ReportsScreen({super.key, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final Box activityBox = Hive.box("activity_reports");

    return Scaffold(
      backgroundColor: const Color(0xFFF5FAFA),
      appBar: AppBar(
        title: const Text("Reports"),
        backgroundColor: Colors.teal,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: onBack,
        ),
      ),
      body: ValueListenableBuilder(
        valueListenable: activityBox.listenable(),
        builder: (context, Box box, _) {
          if (box.isEmpty) {
            return const Center(
              child: Text(
                "No activity data yet.\nDo an activity to see reports.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
            );
          }

          // Collect all records (each is a Map saved from ActivityScreen)
          final List records = box.values.toList();

          // Latest record (last one added)
          final Map latest = records.last as Map;

          final double? latestBmi =
          latest["bmi"] != null ? latest["bmi"] as double : null;

          final DateTime lastTime =
              DateTime.tryParse(latest["time"] ?? "") ?? DateTime.now();

          // Sum calories
          double totalCalories = 0;
          for (final r in records) {
            final map = r as Map;
            final num? cal = map["calories"] as num?;
            if (cal != null) {
              totalCalories += cal.toDouble();
            }
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                "Your Health Reports 📊",
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 18),

              // BMI Report
              _buildReportCard(
                title: "BMI Report",
                subtitle: latestBmi == null
                    ? "No BMI data yet"
                    : _bmiLabel(latestBmi),
              ),

              // Activity count
              _buildReportCard(
                title: "Activity Sessions",
                subtitle: "Total sessions: ${records.length}",
              ),

              // Total calories
              _buildReportCard(
                title: "Calories Burned",
                subtitle:
                "Total: ${totalCalories.toStringAsFixed(1)} kcal",
              ),

              // Last activity time
              _buildReportCard(
                title: "Last Activity",
                subtitle: "Date: ${_formatDate(lastTime)}",
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Export to PDF coming soon..."),
                      ),
                    );
                  },
                  icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                  label: const Text("Export Reports"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ----------------- Card UI -----------------

  Widget _buildReportCard({
    required String title,
    required String subtitle,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border(
          left: BorderSide(color: Colors.teal.shade400, width: 6),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black12.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.analytics, color: Colors.teal.shade600, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: Colors.grey),
        ],
      ),
    );
  }

  // ----------------- Helpers -----------------

  String _bmiLabel(double bmi) {
    if (bmi < 18.5) return "Underweight (${bmi.toStringAsFixed(1)})";
    if (bmi < 25) return "Normal (${bmi.toStringAsFixed(1)}) ✅";
    if (bmi < 30) return "Overweight (${bmi.toStringAsFixed(1)}) ⚠️";
    return "Obese (${bmi.toStringAsFixed(1)}) ❌";
  }

  String _formatDate(DateTime dt) {
    return "${dt.day.toString().padLeft(2, '0')}/"
        "${dt.month.toString().padLeft(2, '0')}/"
        "${dt.year}";
  }
}
