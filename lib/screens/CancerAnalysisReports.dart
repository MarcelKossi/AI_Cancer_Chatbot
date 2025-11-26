import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'CancerAnalysisScreenForm.dart'; // keep your form import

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
      if (mounted) setState(() => predictions = []);
      return;
    }

    if (mounted) setState(() => _isLoading = true);

    try {
      // Query predictions created by this user, ordering by createdAt asc
      final snapshot = await FirebaseFirestore.instance
          .collection('predictions')
          .where('userId', isEqualTo: user.uid) // backend uses "userId"
          .orderBy('createdAt', descending: false)
          .get();

      // Map docs -> typed maps and normalize fields
      final docs = snapshot.docs.map((d) {
        final data = d.data();
        data['__id'] = d.id;
        return data;
      }).toList();

      // Ensure list is sorted by createdAt (defensive)
      docs.sort((a, b) {
        final ta = a['createdAt'];
        final tb = b['createdAt'];
        DateTime da = _tsToDate(ta) ?? DateTime.fromMillisecondsSinceEpoch(0);
        DateTime db = _tsToDate(tb) ?? DateTime.fromMillisecondsSinceEpoch(0);
        return da.compareTo(db);
      });

      if (mounted) setState(() => predictions = docs);
    } catch (e) {
      debugPrint('Error fetching predictions: $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error loading reports: $e')));
        setState(() => predictions = []);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Helper to open the form screen
  void _openPredictionForm() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => CancerAnalysisScreenForm(
          onPredictionComplete: () {
            Navigator.pop(context);
            _fetchPredictions();
          },
        ),
      ),
    );
  }

  // Convert Firestore timestamp-like values to DateTime safely
  static DateTime? _tsToDate(dynamic ts) {
    if (ts == null) return null;
    if (ts is Timestamp) return ts.toDate();
    if (ts is DateTime) return ts;
    if (ts is int) return DateTime.fromMillisecondsSinceEpoch(ts);
    if (ts is String) {
      try {
        return DateTime.parse(ts);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  // Extract risk score as double (0..1 or absolute)
  static double _parseRiskScore(dynamic raw) {
    if (raw == null) return 0.0;
    if (raw is num) return raw.toDouble();
    if (raw is String) {
      final d = double.tryParse(raw);
      return d ?? 0.0;
    }
    // If the backend sometimes stores prediction as a nested map
    if (raw is Map) {
      final r = raw['risk_score'] ?? raw['score'] ?? 0.0;
      return _parseRiskScore(r);
    }
    return 0.0;
  }

  // Extract risk label robustly
  static String _parseRiskLabel(dynamic raw) {
    if (raw == null) return 'Unknown';
    if (raw is String) return raw;
    if (raw is Map) {
      return (raw['risk_label'] ?? raw['label'] ?? 'Unknown').toString();
    }
    return raw.toString();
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
            if (widget.onBack != null) {
              widget.onBack!();
            } else {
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
                  padding: const EdgeInsets.symmetric(
                      vertical: 12, horizontal: 20),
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
    // Build list of (date, percent) pairs
    final entries = <Map<String, dynamic>>[];

    for (var doc in predictions) {
      final created = _tsToDate(doc['createdAt']);
      // prediction field may be a map or 'prediction' top-level
      final pred = doc['prediction'] ?? doc['prediction'] ?? {};
      final rawScore = _parseRiskScore(pred);
      double percent;
      // If the score is in 0..1 range convert to percentage
      if (rawScore >= 0.0 && rawScore <= 1.0) {
        percent = rawScore * 100.0;
      } else {
        percent = rawScore; // already a percent-like number
      }
      entries.add({'date': created, 'percent': percent});
    }

    // Filter out invalid dates and sort
    final valid = entries.where((e) => e['date'] != null).toList()
      ..sort((a, b) => (a['date'] as DateTime).compareTo(b['date'] as DateTime));

    if (valid.isEmpty) {
      // fallback: map by index from predictions and use createdAt if available
      final backupSpots = predictions.asMap().entries.map((entry) {
        final idx = entry.key.toDouble();
        final raw = _parseRiskScore(entry.value['prediction']);
        final percent = (raw >= 0.0 && raw <= 1.0) ? raw * 100.0 : raw;
        return FlSpot(idx, percent);
      }).toList();

      return SizedBox(
        height: 250,
        child: LineChart(
          LineChartData(
            minY: 0,
            maxY: 100,
            lineBarsData: [
              LineChartBarData(
                spots: backupSpots,
                isCurved: true,
                color: Colors.teal,
                barWidth: 3,
                dotData: const FlDotData(show: false),
                belowBarData:
                BarAreaData(show: true, color: Colors.teal.withOpacity(0.2)),
              )
            ],
            titlesData: const FlTitlesData(show: false),
            gridData: FlGridData(show: true),
            borderData: FlBorderData(show: true),
          ),
        ),
      );
    }

    final spots = <FlSpot>[];
    for (var i = 0; i < valid.length; i++) {
      final percent = (valid[i]['percent'] as double?) ?? 0.0;
      spots.add(FlSpot(i.toDouble(), percent));
    }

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
                  final idx = value.toInt();
                  if (idx < 0 || idx >= valid.length) return const Text('');
                  // only display every Nth label to avoid crowding
                  if (valid.length > 6 && idx % 2 != 0) return const Text('');
                  final date = valid[idx]['date'] as DateTime;
                  final label = '${date.month}/${date.day}';
                  return SideTitleWidget(
                    axisSide: meta.axisSide,
                    space: 6.0,
                    child: Text(label, style: const TextStyle(fontSize: 10)),
                  );
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(showTitles: true, reservedSize: 40, getTitlesWidget:
                  (value, meta) {
                return Text('${value.toInt()}%', style: const TextStyle(fontSize: 10));
              }),
            ),
          ),
          gridData: FlGridData(
            show: true,
            drawHorizontalLine: true,
            getDrawingVerticalLine: (v) => const FlLine(color: Colors.grey, strokeWidth: 0.2),
            getDrawingHorizontalLine: (v) => const FlLine(color: Colors.grey, strokeWidth: 0.2),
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
    final riskCounts = <String, int>{'Low': 0, 'Medium': 0, 'High': 0};

    for (var p in predictions) {
      final pred = p['prediction'];
      String label = 'Unknown';

      // Many possible shapes - handle robustly:
      if (pred is Map) {
        label = _parseRiskLabel(pred['risk_label'] ?? pred['riskLabel'] ?? pred['label']);
      } else if (p['riskLevel'] != null) {
        label = p['riskLevel'].toString();
      } else if (p['prediction'] is String) {
        label = p['prediction'];
      }

      final lc = label.toLowerCase();
      if (lc.contains('high')) {
        riskCounts['High'] = (riskCounts['High'] ?? 0) + 1;
      } else if (lc.contains('med') || lc.contains('moderate')) {
        riskCounts['Medium'] = (riskCounts['Medium'] ?? 0) + 1;
      } else {
        riskCounts['Low'] = (riskCounts['Low'] ?? 0) + 1;
      }
    }

    final totalCount = riskCounts.values.fold<int>(0, (a, b) => a + b);
    if (totalCount == 0) return const SizedBox.shrink();

    final sections = <PieChartSectionData>[];

    if (riskCounts['Low']! > 0) {
      sections.add(PieChartSectionData(
        value: riskCounts['Low']!.toDouble(),
        color: Colors.green,
        title:
        '${(riskCounts['Low']! / totalCount * 100).toStringAsFixed(0)}%',
        radius: 60,
        titleStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
      ));
    }
    if (riskCounts['Medium']! > 0) {
      sections.add(PieChartSectionData(
        value: riskCounts['Medium']!.toDouble(),
        color: Colors.orange,
        title:
        '${(riskCounts['Medium']! / totalCount * 100).toStringAsFixed(0)}%',
        radius: 60,
        titleStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
      ));
    }
    if (riskCounts['High']! > 0) {
      sections.add(PieChartSectionData(
        value: riskCounts['High']!.toDouble(),
        color: Colors.redAccent,
        title:
        '${(riskCounts['High']! / totalCount * 100).toStringAsFixed(0)}%',
        radius: 60,
        titleStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
      ));
    }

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
    if (predictions.isEmpty) return const SizedBox.shrink();

    final latest = predictions.last;

    // prediction object may be nested; try multiple keys
    final pred = latest['prediction'] ?? latest['prediction'] ?? latest;

    final rawScore = _parseRiskScore(pred);
    double percent = (rawScore >= 0.0 && rawScore <= 1.0) ? rawScore * 100.0 : rawScore;
    final confidencePercent = percent.toStringAsFixed(1);

    final riskLabel = _parseRiskLabel(pred);
    Color riskColor;
    if (riskLabel.toLowerCase().contains('high')) {
      riskColor = Colors.red;
    } else if (riskLabel.toLowerCase().contains('med')) {
      riskColor = Colors.orange;
    } else {
      riskColor = Colors.green;
    }

    final created = _tsToDate(latest['createdAt']);
    final timeText = created != null ? '${created.month}/${created.day} ${created.hour.toString().padLeft(2,'0')}:${created.minute.toString().padLeft(2,'0')}' : 'Unknown';

    // cancerType/advice may not be present; attempt to read common keys
    final cancerType = latest['cancerType'] ?? pred['cancerType'] ?? pred['cancer'] ?? 'N/A';
    final advice = latest['advice'] ?? pred['advice'] ?? pred['recommendation'] ?? 'Please consult your healthcare provider for a detailed diagnosis.';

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
                    Text("Risk Level: $riskLabel",
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: riskColor)),
                    const SizedBox(height: 4),
                    Text("Confidence: $confidencePercent%"),
                    const SizedBox(height: 4),
                    Text("Cancer Type: $cancerType"),
                    const SizedBox(height: 4),
                    Text("Evaluated: $timeText", style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 25),
          const Text("Recommended Advice:", style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          Text(advice, style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }
}
