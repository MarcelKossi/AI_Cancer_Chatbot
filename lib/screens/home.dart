import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../chatbot/screens/chat_list_screen.dart';
import 'profile_screen.dart';
import 'HealthTipsScreen.dart';
import 'EmergencyScreen.dart';
import 'reports_screen.dart';
import 'CancerAnalysisReports.dart';
import 'activity_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:marquee/marquee.dart';
import 'ReminderScreen.dart';
import '../chatbot/screens/chat_screen.dart';
import '../chatbot/widgets/chat_fab.dart';
import '../chatbot/widgets/chat_welcome_modal.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  int _currentIndex = 0;
  String userName = "User";

  bool showHealthTips = false;
  bool showEmergency = false;
  bool showReports = false;
  bool showCancerAnalysis = false;

  @override
  void initState() {
    super.initState();
    _getUserName();
  }

  Future<void> _getUserName() async {
    final user = _auth.currentUser;
    if (user != null) {
      setState(() =>
      userName = user.displayName ?? user.email!.split('@')[0]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePageContent(
        userName: userName,
        showHealthTips: showHealthTips,
        onShowHealthTips: (v) => setState(() => showHealthTips = v),
        showEmergency: showEmergency,
        onShowEmergency: (v) => setState(() => showEmergency = v),
        showReports: showReports,
        onShowReports: (v) => setState(() => showReports = v),
        showCancerAnalysis: showCancerAnalysis,
        onShowCancerAnalysis: (v) =>
            setState(() => showCancerAnalysis = v),
        onOpenReminderScreen: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ReminderScreen()),
          );
        },
      ),
      ActivityScreen(onBack: () => setState(() => _currentIndex = 0)), // Index 1
      _auth.currentUser != null
          ? const ChatListScreen()        // OPEN CHAT LIST
          : const Scaffold(
        body: Center(
          child: Text("Please log in to use the Chatbot."),
        ),
      ),
      const ProfileScreen(),
    ];

    final displayName = userName.split(" ").first;

    return Scaffold(
      backgroundColor: const Color(0xFFF5FAFA),
      body: pages[_currentIndex],
      floatingActionButton: _currentIndex != 2 // Hide FAB on Chatbot tab
          ? ChatFAB.withBadgeListener(
              onPressed: () => _showChatWelcomeModal(displayName),
            )
          : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: Colors.teal,
        unselectedItemColor: Colors.grey.shade600,
        type: BottomNavigationBarType.fixed,

        onTap: (i) => setState(() {
          _currentIndex = i;

          // 🔥 Reset home internal pages when returning to home tab
          if (i == 0) {
            showHealthTips = false;
            showEmergency = false;
            showReports = false;
            showCancerAnalysis = false;
          }
        }),

        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
          BottomNavigationBarItem(icon: Icon(Icons.directions_run), label: "Activity"),
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble), label: "Chatbot"),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
        ],
      ),
    );
  }

  /// Show welcome modal and handle navigation to Chatbot tab.
  void _showChatWelcomeModal(String displayName) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => ChatWelcomeModal(
        userName: displayName,
        onStartAssessment: () {
          Navigator.pop(context); // Close modal
          setState(() => _currentIndex = 2); // Navigate to Chatbot
        },
      ),
    );
  }
}

// ---------------------------------------------------------------
//                  HOME PAGE CONTENT
// ---------------------------------------------------------------

class HomePageContent extends StatelessWidget {
  final String userName;
  final bool showHealthTips;
  final ValueChanged<bool> onShowHealthTips;
  final bool showEmergency;
  final ValueChanged<bool> onShowEmergency;
  final bool showReports;
  final ValueChanged<bool> onShowReports;
  final bool showCancerAnalysis;
  final ValueChanged<bool> onShowCancerAnalysis;
  final VoidCallback onOpenReminderScreen;

  const HomePageContent({
    super.key,
    required this.userName,
    required this.showHealthTips,
    required this.onShowHealthTips,
    required this.showEmergency,
    required this.onShowEmergency,
    required this.showReports,
    required this.onShowReports,
    required this.showCancerAnalysis,
    required this.onShowCancerAnalysis,
    required this.onOpenReminderScreen,
  });

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return "Good Morning";
    if (hour < 17) return "Good Afternoon";
    if (hour < 21) return "Good Evening";
    return "Good Night";
  }

  @override
  Widget build(BuildContext context) {
    if (showHealthTips) {
      return HealthTipsScreen(onBack: () => onShowHealthTips(false));
    }
    if (showEmergency) {
      return EmergencyScreen(onBack: () => onShowEmergency(false));
    }
    if (showReports) {
      return ReportsScreen(onBack: () => onShowReports(false));
    }
    if (showCancerAnalysis) {
      return CancerAnalysisReports(
          onBack: () => onShowCancerAnalysis(false));
    }

    final displayName = userName.split(" ").first;

    return Scaffold(
      backgroundColor: const Color(0xFFF5FAFA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: SizedBox(
          height: 26,
          child: Marquee(
            text: "AI-based cancer recurrence prediction. ",
            style: const TextStyle(
                color: Colors.teal, fontWeight: FontWeight.bold),
          ),
        ),
        actions: [
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
            child: Container(
              margin: const EdgeInsets.only(right: 16),
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.teal.shade100,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  displayName[0].toUpperCase(),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.teal),
                ),
              ),
            ),
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // -----------------------------------------------------
            // GREETING
            // -----------------------------------------------------
            Text(
              "${_greeting()}, $displayName",
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              "Small steps, big health — let’s track progress.",
              style: TextStyle(color: Colors.grey.shade700),
            ),
            const SizedBox(height: 22),

            const LastPredictionCard(),
            const SizedBox(height: 20),

            const Text(
              "Quick Access",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 14),

            // -----------------------------------------------------
            // STACKED CARDS (new layout, overflow proof)
            // -----------------------------------------------------

            _accentCard(
              context,
              title: "Cancer Analysis",
              subtitle: "Start your risk assessment",
              icon: Icons.analytics,
              onTap: () => onShowCancerAnalysis(true),
            ),
            const SizedBox(height: 16),

            _accentCard(
              context,
              height: 130,
              title: "Emergency",
              icon: Icons.call,
              iconColor: const Color(0xFFFF6B6B), // soft medical red
              iconBackground: Colors.red.shade50,
              onTap: () => onShowEmergency(true),
            ),
            const SizedBox(height: 16),

            _accentCard(
              context,
              height: 130,
              title: "Health Tips",
              icon: Icons.lightbulb,
              iconColor: Colors.teal,
              iconBackground: Colors.teal.shade50,
              onTap: () => onShowHealthTips(true),
            ),
            const SizedBox(height: 16),

            _accentCard(
              context,
              title: "Reports",
              subtitle: "View your health reports",
              icon: Icons.insert_chart,
              onTap: () => onShowReports(true),
            ),

            const SizedBox(height: 26),

            _primaryButton(
              icon: Icons.alarm_add,
              label: "Set Reminder",
              onTap: onOpenReminderScreen,
            ),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // ACCENT CARD — UPDATED (supports custom colors)
  // ------------------------------------------------------------------
  Widget _accentCard(
      BuildContext context, {
        required String title,
        String? subtitle,
        required IconData icon,
        required VoidCallback onTap,
        double height = 150,
        Color? iconColor,
        Color? iconBackground,
      }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border(
            left: BorderSide(width: 6, color: Colors.teal.shade400),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black12.withOpacity(0.05),
              blurRadius: 6,
              offset: const Offset(0, 3),
            )
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: iconBackground ?? Colors.teal.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: iconColor ?? Colors.teal,
                size: 28,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 6),
                    Text(subtitle,
                        style: TextStyle(
                            color: Colors.grey.shade600, fontSize: 13)),
                  ]
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // Primary Button
  // ------------------------------------------------------------------
  Widget _primaryButton(
      {required IconData icon,
        required String label,
        required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 56,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.teal,
          borderRadius: BorderRadius.circular(40),
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 22),
              const SizedBox(width: 10),
              Text(label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold))
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------
//                Last Prediction Card (Updated)
// ---------------------------------------------------------------
class LastPredictionCard extends StatefulWidget {
  const LastPredictionCard({super.key});

  @override
  State<LastPredictionCard> createState() => _LastPredictionCardState();
}

class _LastPredictionCardState extends State<LastPredictionCard> {
  Stream<QuerySnapshot>? _stream;

  get latest => null;

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _stream = FirebaseFirestore.instance
          .collection('predictions')
          .where('userId', isEqualTo: user.uid)
      // ⚠️ no orderBy here – avoids composite index
          .snapshots();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_stream == null) {
      return _msg(
        "Not Logged In",
        "Please sign in to view predictions.",
        Colors.grey,
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: _stream,
      builder: (context, snapshot) {
        // LOADING
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _msg(
            "Loading...",
            "Fetching prediction...",
            Colors.blueGrey,
            loading: true,
          );
        }

        // ERROR
        if (snapshot.hasError) {
          return _msg(
            "Error",
            snapshot.error.toString(),
            Colors.redAccent,
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _msg(
            "No Predictions",
            "You have not made any prediction yet.",
            Colors.grey,
          );
        }

        // ✅ Sort docs by createdAt DESC on client
        final docs = [...snapshot.data!.docs];

        docs.sort((a, b) {
          final ta =
              (a['createdAt'] as Timestamp?)?.toDate() ??
                  DateTime.fromMillisecondsSinceEpoch(0);
          final tb =
              (b['createdAt'] as Timestamp?)?.toDate() ??
                  DateTime.fromMillisecondsSinceEpoch(0);
          return tb.compareTo(ta); // newest first
        });

        final Map<String, dynamic> doc =
        docs.first.data() as Map<String, dynamic>;

        final pred = doc["prediction"] ?? {};
        final DateTime date =
            (doc["createdAt"] as Timestamp?)?.toDate() ?? DateTime.now();

        final String riskLabel =
        (pred["risk_label"] ?? pred["riskLabel"] ?? "Unknown").toString();

        final double score = (pred["risk_score"] is num)
            ? (pred["risk_score"] * 100)
            : double.tryParse(pred["risk_score"]?.toString() ?? "0") ?? 0;

        final cancerType =
            pred['cancer_type'] ??
                pred['cancerType'] ??
                pred['cancer'] ??
                latest['cancer_type'] ??
                latest['cancerType'] ??
                'N/A';


        Color riskColor = Colors.green;
        if (riskLabel.toLowerCase().contains("high")) {
          riskColor = Colors.redAccent;
        } else if (riskLabel.toLowerCase().contains("med")) {
          riskColor = Colors.orange;
        }

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border(left: BorderSide(width: 6, color: riskColor)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.monitor_heart, color: riskColor, size: 38),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Last Prediction",
                      style:
                      TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "$riskLabel Risk",
                      style: TextStyle(
                        color: riskColor,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Confidence: ${score.toStringAsFixed(1)}%",
                      style: const TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      "Cancer Type: $cancerType",
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Checked on: ${DateFormat.yMMMd().format(date)}",
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _msg(String title, String msg, Color c, {bool loading = false}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border(left: BorderSide(width: 6, color: c)),
        boxShadow: [
          BoxShadow(
            color: Colors.black12.withOpacity(0.07),
            blurRadius: 6,
            offset: const Offset(0, 2),
          )
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: c, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: c, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  msg,
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
              ],
            ),
          ),
          if (loading)
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
    );
  }
}
