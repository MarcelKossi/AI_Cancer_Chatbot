import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;

class CancerAnalysisScreenForm extends StatefulWidget {
  final VoidCallback onPredictionComplete;

  const CancerAnalysisScreenForm({super.key, required this.onPredictionComplete});

  @override
  State<CancerAnalysisScreenForm> createState() => _CancerAnalysisScreenFormState();
}

class _CancerAnalysisScreenFormState extends State<CancerAnalysisScreenForm> {
  final _formKey = GlobalKey<FormState>();
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;

  // Form State Variables (Simplified for demonstration)
  int? age;
  bool familyHistory = false;
  String? biopsyResult;
  double? bmi;
  bool highDensity = false;
  String predictionResult = '';
  bool _isPredicting = false;

  // Mock data for fields based on common risk factors
  final List<String> biopsyOptions = ['Normal', 'Atypical Hyperplasia', 'LCIS/DCIS'];

  @override
  void initState() {
    super.initState();
    // Initialize BMI if needed (optional)
    bmi = 25.0;
  }

  // --- Gemini API Integration ---

  Future<void> _makePrediction() async {
    // Save here to populate age, biopsyResult (for fields that support onSaved)
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    final user = _auth.currentUser;
    if (user == null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please sign in.')));
      return;
    }

    setState(() {
      _isPredicting = true;
      predictionResult = 'Analyzing data...';
    });

    // 1. Construct the detailed prompt for the LLM
    final userQuery = """
      Act as a specialized Breast Cancer Risk Assessment Model (based on Gail/Tyrer-Cuzick models, but simplified).
      Analyze the following patient data to estimate a risk level (Low, Medium, or High) and provide corresponding advice.

      Patient Data:
      - Age: $age
      - Family History (Breast/Ovarian Cancer): ${familyHistory ? 'Yes' : 'No'}
      - Biopsy History: ${biopsyResult ?? 'None'}
      - BMI: ${bmi?.toStringAsFixed(1)}
      - Mammographic Density: ${highDensity ? 'High Density' : 'Average/Low Density'}

      Your response MUST be a single JSON object. Do not include any text outside the JSON object.
    """;

    // 2. Define the structured response schema (CRITICAL for data consistency)
    final responseSchema = {
      "type": "OBJECT",
      "properties": {
        "riskLevel": {
          "type": "STRING",
          "description": "The determined risk level: 'Low', 'Medium', or 'High'."
        },
        "confidence": {
          "type": "NUMBER",
          "description": "A decimal value (0.0 to 1.0) indicating the certainty of the risk assessment."
        },
        "advice": {
          "type": "STRING",
          "description": "Concise medical advice based on the risk level."
        },
        "cancerType": {
          "type": "STRING",
          "description": "Always 'Breast Cancer'."
        }
      },
      "required": ["riskLevel", "confidence", "advice", "cancerType"]
    };

    // 3. API Request Configuration
    const apiKey = ""; // Canvas provides this at runtime
    const apiUrl = 'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-preview-09-2025:generateContent';

    final payload = {
      "contents": [{"parts": [{"text": userQuery}]}],
      "generationConfig": {
        "responseMimeType": "application/json",
        "responseSchema": responseSchema
      },
      "systemInstruction": {"parts": [{"text": "You are a professional medical risk analyst."}]}
    };

    dynamic jsonResponse;

    try {
      // Use exponential backoff for retries
      int retries = 0;
      const maxRetries = 3;
      while (retries < maxRetries) {
        final response = await http.post(
          Uri.parse('$apiUrl?key=$apiKey'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        );

        if (response.statusCode == 200) {
          final result = jsonDecode(response.body);
          final textPart = result['candidates']?[0]?['content']?['parts']?[0]?['text'];
          if (textPart != null) {
            jsonResponse = jsonDecode(textPart); // Parse the LLM's JSON output
            break;
          }
        }
        retries++;
        if (retries < maxRetries) await Future.delayed(Duration(seconds: 1 << retries));
      }

      if (jsonResponse == null) {
        throw Exception('Failed to get valid JSON response from the model.');
      }

      // 4. Extract and Save Prediction
      final finalPrediction = {
        'uid': user.uid,
        'riskLevel': jsonResponse['riskLevel'] ?? 'Unknown',
        'confidence': jsonResponse['confidence'] ?? 0.0,
        'advice': jsonResponse['advice'] ?? 'Consult a doctor.',
        'cancerType': jsonResponse['cancerType'] ?? 'Breast Cancer',
        'date': DateTime.now(), // Use 'date' for consistency with your existing index
        'input': {
          'age': age,
          'familyHistory': familyHistory,
          'biopsyResult': biopsyResult,
          'bmi': bmi,
          'highDensity': highDensity,
        }
      };

      await _firestore.collection('predictions').add(finalPrediction);

      if (mounted) {
        setState(() {
          predictionResult = 'Result: ${finalPrediction['riskLevel']}. Confidence: ${((finalPrediction['confidence'] as num) * 100).toStringAsFixed(1)}%';
        });
        widget.onPredictionComplete(); // Notify the parent to refresh/rebuild
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Prediction saved successfully!')));
      }

    } catch (e) {
      debugPrint('Prediction error: $e');
      if (mounted) {
        setState(() {
          predictionResult = 'Prediction failed. Check console for details.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isPredicting = false);
      }
    }
  }

  // --- UI Build Methods ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Breast Cancer Risk Assessment"),
        centerTitle: true,
        backgroundColor: Colors.teal,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context), // Pop to go back to Reports/Home
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Enter your details for a structured risk analysis. This data will be sent to the Gemini AI model for assessment.',
                style: TextStyle(fontSize: 14, color: Colors.grey),
              ),
              const SizedBox(height: 20),

              // 1. Age Input
              TextFormField(
                decoration: const InputDecoration(labelText: 'Age'),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || int.tryParse(value) == null || int.parse(value) < 18 || int.parse(value) > 100) {
                    return 'Please enter a valid age (18-100)';
                  }
                  return null;
                },
                onSaved: (value) => age = int.parse(value!),
              ),
              const SizedBox(height: 15),

              // 2. Family History
              SwitchListTile(
                title: const Text('Family History (First-degree relative)'),
                value: familyHistory,
                onChanged: (bool value) {
                  setState(() {
                    familyHistory = value;
                  });
                },
              ),
              const SizedBox(height: 15),

              // 3. Biopsy Result (Dropdown)
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: 'Previous Biopsy Result'),
                value: biopsyResult,
                items: [
                  const DropdownMenuItem<String>(
                    value: null,
                    child: Text('No previous biopsy / Normal'),
                  ),
                  ...biopsyOptions.map((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text(value),
                    );
                  }).toList(),
                ],
                onChanged: (String? newValue) {
                  setState(() {
                    biopsyResult = newValue;
                  });
                },
                onSaved: (value) => biopsyResult = value,
              ),
              const SizedBox(height: 15),

              // 4. BMI Slider
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Body Mass Index (BMI): ${bmi?.toStringAsFixed(1) ?? 'N/A'}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    Slider(
                      value: bmi ?? 25.0,
                      min: 15,
                      max: 50,
                      divisions: 70,
                      label: bmi?.toStringAsFixed(1),
                      onChanged: (double value) {
                        setState(() {
                          bmi = value;
                        });
                      },
                      // FIX: Removed the invalid 'onSaved' parameter from the Slider widget.
                      // onSaved: (value) => bmi = value,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 15),

              // 5. Mammographic Density
              SwitchListTile(
                title: const Text('High Mammographic Density'),
                subtitle: const Text('Often requires separate screening consideration.'),
                value: highDensity,
                onChanged: (bool value) {
                  setState(() {
                    highDensity = value;
                  });
                },
              ),
              const SizedBox(height: 30),

              // Submit Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isPredicting ? null : _makePrediction,
                  icon: _isPredicting
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.analytics_outlined),
                  label: Text(_isPredicting ? 'Analyzing...' : 'Get Risk Prediction'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: const TextStyle(fontSize: 18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Prediction Result Display
              if (predictionResult.isNotEmpty)
                Center(
                  child: Text(predictionResult,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.teal)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}