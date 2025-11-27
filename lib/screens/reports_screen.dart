import 'dart:io';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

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

          final List records = box.values.toList();
          final Map latest = records.last as Map;

          final double? latestBmi =
          latest["bmi"] != null ? (latest["bmi"] as num).toDouble() : null;

          final DateTime lastTime =
              DateTime.tryParse(latest["time"] ?? "") ?? DateTime.now();

          double totalCalories = 0;
          for (final r in records) {
            final map = r as Map;
            final num? cal = map["calories"] as num?;
            if (cal != null) totalCalories += cal.toDouble();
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

              _buildReportCard(
                title: "BMI Report",
                subtitle: latestBmi == null
                    ? "No BMI data yet"
                    : _bmiLabel(latestBmi),
              ),
              _buildReportCard(
                title: "Activity Sessions",
                subtitle: "Total sessions: ${records.length}",
              ),
              _buildReportCard(
                title: "Calories Burned",
                subtitle:
                "Total: ${totalCalories.toStringAsFixed(1)} kcal",
              ),
              _buildReportCard(
                title: "Last Activity",
                subtitle: "Date: ${_formatDate(lastTime)}",
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    await _exportPdf(context, records);
                  },
                  icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                  label: const Text("Export Reports (PDF)"),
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

  // ----------------------------------------------------------------
  // PDF EXPORT
  // ----------------------------------------------------------------
  Future<void> _exportPdf(BuildContext context, List records) async {
    final pdf = pw.Document();

    final latest = records.last as Map;
    final double? latestBmi =
    latest["bmi"] != null ? (latest["bmi"] as num).toDouble() : null;

    double totalCalories = 0;
    for (final r in records) {
      final map = r as Map;
      final num? cal = map["calories"] as num?;
      if (cal != null) totalCalories += cal.toDouble();
    }

    final tableData = records.map((r) {
      final m = r as Map;
      return [
        (m["activity"] ?? "").toString(),
        _secondsToMMSS(m["seconds"] ?? 0),
        (m["steps"] ?? "").toString(),
        ((m["calories"] ?? 0) as num).toStringAsFixed(1),
        (m["bmi"] == null ? "N/A" : (m["bmi"] as num).toStringAsFixed(1)),
        _formatDate(DateTime.tryParse(m["time"] ?? "") ?? DateTime.now()),
      ];
    }).toList();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Text("Health Activity Report",
              style:
              pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 12),

          pw.Text("Summary",
              style:
              pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),

          pw.Bullet(text: "Sessions: ${records.length}"),
          pw.Bullet(
              text:
              "Total calories: ${totalCalories.toStringAsFixed(1)} kcal"),
          pw.Bullet(
              text: latestBmi == null
                  ? "BMI: N/A"
                  : "BMI: ${_bmiLabel(latestBmi)}"),
          pw.SizedBox(height: 12),

          pw.Text("Activity History",
              style:
              pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),

          pw.Table.fromTextArray(
            headers: const [
              "Activity",
              "Duration",
              "Steps",
              "Calories",
              "BMI",
              "Date"
            ],
            data: tableData,
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headerDecoration:
            const pw.BoxDecoration(color: PdfColors.grey300),
            cellAlignment: pw.Alignment.centerLeft,
            columnWidths: {
              0: const pw.FlexColumnWidth(2),
              1: const pw.FlexColumnWidth(1),
              2: const pw.FlexColumnWidth(1),
              3: const pw.FlexColumnWidth(1),
              4: const pw.FlexColumnWidth(1),
              5: const pw.FlexColumnWidth(2),
            },
          ),
        ],
      ),
    );

    // Save to file
    final dir = await getApplicationDocumentsDirectory();
    final file = File("${dir.path}/health_report.pdf");
    await file.writeAsBytes(await pdf.save());

    // Show preview / share
    await Printing.layoutPdf(onLayout: (_) => pdf.save());

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("PDF exported: ${file.path}")),
    );
  }

  // ----------------------------------------------------------------
  // UI card
  // ----------------------------------------------------------------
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
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 4),
                Text(subtitle,
                    style:
                    TextStyle(color: Colors.grey.shade600, fontSize: 14)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: Colors.grey),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------
  // helpers
  // ----------------------------------------------------------------
  static String _bmiLabel(double bmi) {
    if (bmi < 18.5) return "Underweight (${bmi.toStringAsFixed(1)})";
    if (bmi < 25) return "Normal (${bmi.toStringAsFixed(1)})";
    if (bmi < 30) return "Overweight (${bmi.toStringAsFixed(1)})";
    return "Obese (${bmi.toStringAsFixed(1)})";
  }

  static String _formatDate(DateTime dt) {
    return "${dt.day.toString().padLeft(2, '0')}/"
        "${dt.month.toString().padLeft(2, '0')}/"
        "${dt.year}";
  }

  static String _secondsToMMSS(dynamic seconds) {
    final int s = (seconds is int) ? seconds : int.tryParse("$seconds") ?? 0;
    final m = s ~/ 60;
    final sec = s % 60;
    return "${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}";
  }
}
