import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'CancerAnalysisScreenForm.dart'; // Import the new form

class CancerAnalysisReports extends StatefulWidget {
  final VoidCallback? onBack;
  const CancerAnalysisReports({super.key, this.onBack});

  @override
  State<CancerAnalysisReports> createState() => _CancerAnalysisReportsState();
}

class _CancerAnalysisReportsState extends State<CancerAnalysisReports> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  List<Map<String, dynamic>> predictions = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchPredictions();
  }

  Future<void> _fetchPredictions() async {
    final user = _auth.currentUser;
    if (user == null) {
      setState(() => predictions = []);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('predictions')
          .where('uid', isEqualTo: user.uid) // Corrected from 'userId' to 'uid'
          .orderBy('date', descending: false)
          .get();

      setState(() {
        predictions = snapshot.docs.map((doc) => doc.data() as Map<String, dynamic>).toList();
      });
    } catch (e) {
      debugPrint('Error fetching predictions: $e');
      if(mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error loading reports: $e')));
      }
      setState(() {
        predictions = [];
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // Helper to open the form screen
  void _openPredictionForm() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => CancerAnalysisScreenForm(
          onPredictionComplete: () {
            // After prediction is complete and saved, pop the form and refresh reports
            Navigator.pop(context);
            _fetchPredictions();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("My Cancer Analysis Reports"),
        centerTitle: true,
        backgroundColor: Colors.teal,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if(widget.onBack != null){
              widget.onBack!();
            }else{
              Navigator.pop(context);
            }
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: _openPredictionForm,
            tooltip: 'New Assessment',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchPredictions,
            tooltip: 'Refresh Reports',
          ),
        ],
      ),

      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : predictions.isEmpty
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                "No historical analysis data available yet.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _openPredictionForm,
                icon: const Icon(Icons.medical_services),
                label: const Text("Start New Assessment"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
                ),
              ),
            ],
          ),
        ),
      )
          : Padding(
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Prediction Trend Over Time",
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              _buildLineChart(),
              const SizedBox(height: 30),

              const Text("Risk Level Distribution",
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              _buildPieChart(),
              const SizedBox(height: 30),

              const Text("Latest Prediction Summary",
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              _buildLatestPredictionCard(),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------- Charts -----------------

  Widget _buildLineChart() {
    final spots = predictions.asMap().entries.map((entry) {
      final index = entry.key.toDouble();

      // FIX: Robustly handles data that might be stored as 'String' or 'num' in Firestore
      dynamic confidenceRaw = entry.value['confidence'];
      double confidenceValue = 0.0;

      if (confidenceRaw is num) {
        confidenceValue = confidenceRaw.toDouble();
      } else if (confidenceRaw is String) {
        // Try parsing the string to a double, or default to 0.0 if parsing fails
        confidenceValue = double.tryParse(confidenceRaw) ?? 0.0;
      }

      final confidence = confidenceValue * 100;
      return FlSpot(index, confidence);
    }).toList();

    return SizedBox(
      height: 250,
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: 100,
          titlesData: FlTitlesData(
            show: true,
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  // Display date for every 3rd or 4th point
                  if (value.toInt() % 3 != 0) return const Text('');
                  if (value.toInt() < predictions.length) {
                    final date = (predictions[value.toInt()]['date'] as Timestamp).toDate();
                    return SideTitleWidget(
                      axisSide: meta.axisSide,
                      space: 8.0,
                      child: Text(
                        '${date.month}/${date.day}',
                        style: const TextStyle(fontSize: 10),
                      ),
                    );
                  }
                  return const Text('');
                },
              ),
            ),
          ),
          gridData: FlGridData(
            show: true,
            drawHorizontalLine: true,
            getDrawingVerticalLine: (value) => const FlLine(color: Colors.grey, strokeWidth: 0.2),
            getDrawingHorizontalLine: (value) => const FlLine(color: Colors.grey, strokeWidth: 0.2),
          ),
          borderData: FlBorderData(show: true, border: Border.all(color: Colors.black12)),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: Colors.teal,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: false),
              belowBarData:
              BarAreaData(show: true, color: Colors.teal.withOpacity(0.2)),
            ),
          ],
          lineTouchData: const LineTouchData(enabled: false),
        ),
      ),
    );
  }

  Widget _buildPieChart() {
    final riskCounts = {'Low': 0, 'Medium': 0, 'High': 0};

    for (var p in predictions) {
      // The Gemini API will return 'Low', 'Medium', or 'High'
      final risk = p['riskLevel'] ?? 'Unknown';
      if (riskCounts.containsKey(risk)) {
        riskCounts[risk] = riskCounts[risk]! + 1;
      } else if (risk.toLowerCase().contains('moderate')) {
        riskCounts['Medium'] = riskCounts['Medium']! + 1;
      } else if (risk.toLowerCase().contains('high')) {
        riskCounts['High'] = riskCounts['High']! + 1;
      } else {
        riskCounts['Low'] = riskCounts['Low']! + 1;
      }
    }

    final totalCount = riskCounts.values.reduce((a, b) => a + b);
    if (totalCount == 0) return const SizedBox.shrink();

    final sections = [
      if (riskCounts['Low']! > 0)
        PieChartSectionData(
          value: riskCounts['Low']!.toDouble(),
          color: Colors.green,
          title: '${(riskCounts['Low']! / totalCount * 100).toStringAsFixed(0)}%',
          radius: 60,
          titleStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      if (riskCounts['Medium']! > 0)
        PieChartSectionData(
          value: riskCounts['Medium']!.toDouble(),
          color: Colors.orange,
          title: '${(riskCounts['Medium']! / totalCount * 100).toStringAsFixed(0)}%',
          radius: 60,
          titleStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      if (riskCounts['High']! > 0)
        PieChartSectionData(
          value: riskCounts['High']!.toDouble(),
          color: Colors.redAccent,
          title: '${(riskCounts['High']! / totalCount * 100).toStringAsFixed(0)}%',
          radius: 60,
          titleStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
        ),
    ];

    return SizedBox(
      height: 250,
      child: PieChart(
        PieChartData(
          sections: sections,
          centerSpaceRadius: 50,
          sectionsSpace: 2,
        ),
      ),
    );
  }

  Widget _buildLatestPredictionCard() {
    // Only proceed if predictions is not empty
    if (predictions.isEmpty) return const SizedBox.shrink();

    final latest = predictions.last;

    // FIX (Applied the same robust parsing here):
    dynamic confidenceRaw = latest['confidence'];
    double confidenceValue = 0.0;
    if (confidenceRaw is num) {
      confidenceValue = confidenceRaw.toDouble();
    } else if (confidenceRaw is String) {
      confidenceValue = double.tryParse(confidenceRaw) ?? 0.0;
    }
    final confidencePercent = (confidenceValue * 100).toStringAsFixed(1);
    // END FIX

    Color riskColor;
    final riskLevel = (latest['riskLevel'] ?? 'Unknown').toString();
    if (riskLevel == 'High') {
      riskColor = Colors.red;
    } else if (riskLevel == 'Medium') {
      riskColor = Colors.orange;
    } else {
      riskColor = Colors.green;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: riskColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: riskColor.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.monitor_heart, color: riskColor, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Risk Level: $riskLevel",
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: riskColor)),
                    Text(
                        "Confidence: $confidencePercent%"), // Using the fixed value
                    Text("Cancer Type: ${latest['cancerType'] ?? 'N/A'}"),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 25),
          const Text("Recommended Advice:", style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          Text(latest['advice'] ?? 'Please consult your doctor for a detailed diagnosis.', style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }
}