import 'package:flutter/material.dart';

class OnboardScreen extends StatefulWidget {
  const OnboardScreen({super.key});

  @override
  State<OnboardScreen> createState() => _OnboardScreenState();
}

class _OnboardScreenState extends State<OnboardScreen> {
  final PageController _controller = PageController();
  int _currentPage = 0;

  final List<Map<String, dynamic>> _onboardData = [
    {
      "title": "Check Your Health Data",
      "desc": "Monitor vital health metrics easily with insightful reports.",
      "icon": Icons.favorite_outline,
      "color": Colors.redAccent,
    },
    {
      "title": "Manage Your Info",
      "desc":
      "Rest assured your information is not shared with other users only you can share if you want.",
      "icon": Icons.supervised_user_circle_outlined,
      "color": Colors.blueAccent,
    },
    {
      "title": "Predict Recurrence",
      "desc": "Use AI-powered prediction to assess cancer recurrence risks.",
      "icon": Icons.analytics_outlined,
      "color": Colors.teal,
    },
  ];

  void _nextPage() {
    if (_currentPage < _onboardData.length - 1) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: _onboardData.length,
              onPageChanged: (index) {
                setState(() => _currentPage = index);
              },
              itemBuilder: (context, index) {
                final item = _onboardData[index];
                return Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        radius: 70,
                        backgroundColor: item["color"].withOpacity(0.1),
                        child: Icon(
                          item["icon"],
                          color: item["color"],
                          size: 80,
                        ),
                      ),
                      const SizedBox(height: 40),
                      Text(
                        item["title"],
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: item["color"],
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        item["desc"],
                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.black54,
                        ),
                        textAlign: TextAlign.center,
                      ),

                      // 👇 ADD THIS SECTION (only shows for the "Predict Recurrence" page)
                      if (item["title"] == "Predict Recurrence") ...[
                        const SizedBox(height: 16),
                        const Text(
                          "⚕️ Note: The AI model in this application has been trained specifically on data related to Lung Cancer, Prostate Cancer, and Breast Cancer.",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                            height: 1.4,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: () {
                    Navigator.pushReplacementNamed(context, '/login');
                  },
                  child: const Text(
                    'Skip',
                    style: TextStyle(color: Colors.teal),
                  ),
                ),
                Row(
                  children: List.generate(
                    _onboardData.length,
                        (index) => AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      height: 8,
                      width: _currentPage == index ? 24 : 8,
                      decoration: BoxDecoration(
                        color: _currentPage == index
                            ? Colors.teal
                            : Colors.teal.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  onPressed: _nextPage,
                  child: Text(
                    _currentPage == _onboardData.length - 1
                        ? "Get Started"
                        : "Next",
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
