import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

class OnboardScreen extends StatefulWidget {
  const OnboardScreen({super.key});

  @override
  State<OnboardScreen> createState() => _OnboardScreenState();
}

class _OnboardScreenState extends State<OnboardScreen>
    with SingleTickerProviderStateMixin {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  // ========================= PAGE DATA ==============================
  final List<Map<String, dynamic>> _pages = [
    {
      "title": "Check Your Health Data",
      "sections": [
        {
          "lottie": "assets/lottie/Doctor and health symbols.json",
          "text": "Monitor and track your medical and recurrence information easily."
        },
        {
          "lottie": "assets/lottie/Medicine.json",
          "text": "View medicine-related guidance for cancer recurrence monitoring."
        },
        {
          "lottie": "assets/lottie/Doctor.json",
          "text": "Consult and compare your health progress visually."
        },
      ],
    },

    {
      "title": "Info Management",
      "sections": [
        {
          "lottie": "assets/lottie/OTP Verification.json",
          "text":
          "After signing up, a verification email is sent to ensure your account security."
        },
        {
          "lottie": "assets/lottie/Cyber Security.json",
          "text":
          "Your information is private. Only you can access and manage your health records."
        },
        {
          "lottie": "assets/lottie/Security status - Safe.json",
          "text": "This system ensures safe and secure storage of all your data."
        },
      ],
    },

    {
      "title": "Predict Recurrence",
      "sections": [
        {
          "text":
          "⚕️ Our application has been trained to predict recurrence risk on Lung, Prostate, and Breast Cancer respectively."
        },
        {
          "lottie": "assets/lottie/Return visit.json",
          "text": "Track your follow-up visits and recurrence risk trends over time."
        },
        {
          "lottie": "assets/lottie/yogaSe Hi hoga.json",
          "text":
          "Maintain healthy habits and follow guidance to reduce recurrence risk."
        },
      ],
    },
  ];
  // ================================================================

  @override
  void initState() {
    super.initState();

    _animController =
        AnimationController(vsync: this, duration: const Duration(milliseconds: 500));

    _fadeAnim = Tween<double>(begin: 0, end: 1)
        .animate(CurvedAnimation(parent: _animController, curve: Curves.easeIn));

    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero)
        .animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));

    _animController.forward();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _animController.dispose();
    super.dispose();
  }

  void _animateToPage(int index) {
    setState(() => _currentPage = index);

    _animController.reset();
    _animController.forward();
  }

  void _nextPage() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    } else {
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // ==================== PAGEVIEW ==========================
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: _pages.length,
              onPageChanged: _animateToPage,
              itemBuilder: (context, index) {
                final page = _pages[index];

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // ---------------- TITLE ----------------
                      const SizedBox(height: 20),
                      FadeTransition(
                        opacity: _fadeAnim,
                        child: SlideTransition(
                          position: _slideAnim,
                          child: Text(
                            page["title"],
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: Colors.teal,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // ---------------- MULTIPLE SECTIONS PER PAGE ----------------
                      ...page["sections"].map<Widget>((sec) {
                        return Column(
                          children: [
                            if (sec["lottie"] != null)
                              Lottie.asset(
                                sec["lottie"],
                                height: 180,
                                repeat: true,
                              ),
                            if (sec["text"] != null)
                              FadeTransition(
                                opacity: _fadeAnim,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  child: Text(
                                    sec["text"],
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      color: Colors.black87,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 10),
                          ],
                        );
                      }).toList(),
                    ],
                  ),
                );
              },
            ),
          ),

          // ==================== FOOTER ==========================
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // SKIP BUTTON
                AnimatedOpacity(
                  opacity: _currentPage == _pages.length - 1 ? 0 : 1,
                  duration: const Duration(milliseconds: 300),
                  child: TextButton(
                    onPressed: _currentPage == _pages.length - 1
                        ? null
                        : () => Navigator.pushReplacementNamed(context, '/login'),
                    child: const Text(
                      "Skip",
                      style: TextStyle(color: Colors.teal),
                    ),
                  ),
                ),

                // DOTS
                Row(
                  children: List.generate(
                    _pages.length,
                        (index) => AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      height: 8,
                      width: index == _currentPage ? 22 : 8,
                      decoration: BoxDecoration(
                        color: index == _currentPage
                            ? Colors.teal
                            : Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),

                // NEXT / GET STARTED
                ElevatedButton(
                  onPressed: _nextPage,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child: Text(
                    _currentPage == _pages.length - 1 ? "Get Started" : "Next",
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }
}
