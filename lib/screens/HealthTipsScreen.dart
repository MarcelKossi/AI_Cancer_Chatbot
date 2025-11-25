import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class HealthTipsScreen extends StatefulWidget {
  final VoidCallback? onBack;
  const HealthTipsScreen({super.key, this.onBack});

  @override
  State<HealthTipsScreen> createState() => _HealthTipsScreenState();
}

class _HealthTipsScreenState extends State<HealthTipsScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  bool _loading = true;
  int? _age;
  List<Map<String, dynamic>> _tips = [];
  int _currentTip = 0;
  final Set<int> _expanded = {};

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  Future<void> _fetchUserData() async {
    final user = _auth.currentUser;
    if (user == null) {
      setState(() {
        _age = null;
        _loading = false;
      });
      return;
    }

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    if (!doc.exists) {
      setState(() {
        _age = null;
        _loading = false;
      });
      return;
    }

    final data = doc.data();
    final ageVal = data?['age'];

    setState(() {
      _age = (ageVal is int) ? ageVal : null;
      _loading = false;
      _tips = _selectTipsForAge(_age);
    });
  }

  // -------------------------------------------------------------
  //   SELECT TIPS BASED ON AGE
  // -------------------------------------------------------------
  List<Map<String, dynamic>> _selectTipsForAge(int? age) {
    if (age == null) {
      return [
        {
          "title": "Profile Update Needed",
          "icon": Icons.error_outline,
          "short": "We couldn't determine your age.",
          "details":
          "Please update your profile information so that we can provide accurate "
              "and personalized health recommendations tailored to you.",
        }
      ];
    }

    // ----------------------- AGE < 30 ---------------------------------
    if (age < 30) {
      return [
        {
          "title": "Stay Active",
          "icon": Icons.fitness_center,
          "short": "Build lifelong strength and stamina.",
          "details":
          "Regular physical activity boosts heart health, builds strong bones, improves "
              "mental focus, and reduces early risks of chronic diseases. Engage in at least "
              "150 minutes of moderate exercise weekly: jogging, brisk walking, cycling, dance, "
              "or sports. Include muscle-strengthening activities 2–3 times weekly to enhance "
              "posture, balance, and metabolism.",
        },
        {
          "title": "Eat Whole Foods",
          "icon": Icons.restaurant,
          "short": "Choose foods that nourish your body.",
          "details":
          "Fuel your body with natural, nutrient-dense foods. Prioritize vegetables, "
              "fruits, whole grains, nuts, beans, and lean proteins. Reduce sugary drinks, "
              "processed meats, and fast foods. Whole foods help maintain a healthy weight, "
              "stabilize blood sugar, improve digestion, and keep your skin healthy.",
        },
        {
          "title": "Protect Your Skin",
          "icon": Icons.wb_sunny,
          "short": "Prevent long-term skin damage early.",
          "details":
          "Daily sunscreen (SPF 30+) helps prevent skin cancer, hyperpigmentation, and "
              "premature aging. UV damage starts young — even before you see it. Apply sunscreen "
              "every morning, reapply outdoors, and avoid excessive sun between 10 AM and 4 PM. "
              "Hydrate your skin and consider wearing hats or sunglasses for added protection.",
        },
      ];
    }

    // ----------------------- AGE 30 – 49 ---------------------------------
    if (age < 50) {
      return [
        {
          "title": "Maintain a Healthy Weight",
          "icon": Icons.monitor_weight,
          "short": "Metabolism slows — lifestyle matters more.",
          "details":
          "Around this age, metabolism begins to decline. Focus on balancing calorie intake "
              "with physical activity. Track your waist circumference — fat stored around the "
              "abdomen increases risk of diabetes, high blood pressure, stroke, and heart disease. "
              "Adopt mindful eating and stay consistent with exercise to maintain long-term health.",
        },
        {
          "title": "Manage Stress & Improve Sleep",
          "icon": Icons.self_improvement,
          "short": "Your mind affects your entire body.",
          "details":
          "Chronic stress increases inflammation, weakens immunity, elevates blood pressure, "
              "and affects digestion. Practice mindfulness, deep breathing, yoga, or journaling. "
              "Aim for 7–8 hours of quality sleep nightly — it improves focus, mood, metabolism, "
              "and reduces long-term disease risks.",
        },
        {
          "title": "Healthy Eating & Portion Control",
          "icon": Icons.local_dining,
          "short": "Your diet becomes even more important.",
          "details":
          "Reduce processed foods, salt, and added sugars. Increase fiber intake for heart "
              "health and digestion. Choose lean proteins, whole grains, and healthy fats like "
              "avocado and olive oil. Staying hydrated and limiting alcohol supports healthy "
              "liver and kidney function.",
        },
      ];
    }

    // ----------------------- AGE 50+ ---------------------------------
    return [
      {
        "title": "Stay Active & Flexible",
        "icon": Icons.directions_walk,
        "short": "Movement prevents stiffness and decline.",
        "details":
        "Regular activity maintains bone density, muscle mass, coordination, and balance. "
            "Try light aerobic activity (walking, swimming), resistance exercises, and stretching. "
            "Staying active reduces risk of falls, arthritis pain, and chronic health conditions.",
      },
      {
        "title": "Bone & Joint Health",
        "icon": Icons.medical_information,
        "short": "Your bones need more care now.",
        "details":
        "Consume calcium-rich foods (milk, yogurt, fish, leafy greens). Ensure adequate "
            "Vitamin D from sunlight or supplements. Consider bone density screening. "
            "Strength training and weight-bearing exercises greatly improve bone strength.",
      },
      {
        "title": "Regular Medical Check-ups",
        "icon": Icons.health_and_safety,
        "short": "Detect issues early for better outcomes.",
        "details":
        "At this age, routine check-ups are essential: blood pressure, cholesterol, diabetes "
            "screening, eye exams, prostate/breast screening, and cancer screenings. Early detection "
            "means easier, more effective treatment and longer, healthier living.",
      },
    ];
  }

  // -------------------------------------------------------------
  //   BUILD UI
  // -------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Health Tips"),
        backgroundColor: Colors.teal,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack ?? () => Navigator.pop(context),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _age == null
          ? const Center(
        child: Text("Could not load your age. Please update your profile."),
      )
          : Column(
        children: [
          const SizedBox(height: 16),
          Text(
            "Recommended for age: $_age",
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 16),

          // ----------------------- PAGE VIEW -----------------------
          Expanded(
            child: PageView.builder(
              controller:
              PageController(viewportFraction: 0.9, initialPage: 0),
              itemCount: _tips.length,
              onPageChanged: (index) =>
                  setState(() => _currentTip = index),
              itemBuilder: (context, index) {
                final tip = _tips[index];
                final expanded = _expanded.contains(index);

                return AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.all(18),
                  margin: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        expanded
                            ? _expanded.remove(index)
                            : _expanded.add(index);
                      });
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Icon(
                            tip["icon"],
                            size: 55,
                            color: Colors.teal,
                          ),
                        ),
                        const SizedBox(height: 14),

                        Text(
                          tip["title"],
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.teal,
                          ),
                        ),
                        const SizedBox(height: 10),

                        Text(
                          tip["short"],
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                          ),
                        ),

                        if (!expanded)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              "Tap to see more...",
                              style: TextStyle(
                                fontSize: 14,
                                fontStyle: FontStyle.italic,
                                color: Colors.grey,
                              ),
                            ),
                          ),

                        AnimatedCrossFade(
                          firstChild: const SizedBox.shrink(),
                          secondChild: Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              tip["details"],
                              style: const TextStyle(
                                fontSize: 16,
                                height: 1.4,
                              ),
                            ),
                          ),
                          crossFadeState: expanded
                              ? CrossFadeState.showSecond
                              : CrossFadeState.showFirst,
                          duration:
                          const Duration(milliseconds: 350),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 10),

          // ----------------------- INDICATORS -----------------------
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              _tips.length,
                  (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: _currentTip == i ? 18 : 8,
                height: 8,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: _currentTip == i
                      ? Colors.teal
                      : Colors.teal.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
