import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'profile_screen.dart';
import 'HealthTipsScreen.dart';
import 'EmergencyScreen.dart';
import 'reports_screen.dart';
import 'CancerAnalysisReports.dart';
import 'activity_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'simple_chatbot.dart';
import 'package:flutter/services.dart';
import 'package:marquee/marquee.dart';
import 'ReminderScreen.dart'; // <-- ADDED

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin {
  int _currentIndex = 0;
  String userName = "User";

  bool showHealthTips = false;
  bool showEmergency = false;
  bool showReports = false;
  bool showCancerAnalysis = false;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Animation controller for subtle entrance animations
  late final AnimationController _entranceController;

  @override
  void initState() {
    super.initState();
    _loadUserName();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _entranceController.forward();
    });
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  Future<void> _loadUserName() async {
    final user = _auth.currentUser;
    if (user != null) {
      setState(() {
        userName = user.displayName ??
            (user.email != null ? user.email!.split('@')[0] : "User");
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePageContent(
        userName: userName,
        showHealthTips: showHealthTips,
        onShowHealthTips: (value) => setState(() => showHealthTips = value),
        showEmergency: showEmergency,
        onShowEmergency: (value) => setState(() => showEmergency = value),
        showReports: showReports,
        onShowReports: (value) => setState(() => showReports = value),
        showCancerAnalysis: showCancerAnalysis,
        onShowCancerAnalysis: (value) =>
            setState(() => showCancerAnalysis = value),
        entranceController: _entranceController,

        // 🔥 Reminder button now opens ReminderScreen
        onOpenReminderScreen: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ReminderScreen()),
          );
        },
      ),
      ActivityScreen(onBack: () => setState(() => _currentIndex = 0)),
      const SimpleChatbot(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFFDF7F0), Color(0xFFFFF8ED)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
          pages[_currentIndex],
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: Colors.orange.shade700,
        unselectedItemColor: Colors.grey.shade600,
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed,
        onTap: (index) => setState(() {
          _currentIndex = index;
          showHealthTips = false;
          showEmergency = false;
          showReports = false;
          showCancerAnalysis = false;
        }),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
          BottomNavigationBarItem(
              icon: Icon(Icons.directions_run), label: "Activity"),
          BottomNavigationBarItem(
              icon: Icon(Icons.chat_bubble), label: "Chatbot"),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
        ],
      ),
    );
  }
}

class HomePageContent extends StatefulWidget {
  final String userName;
  final bool showHealthTips;
  final ValueChanged<bool> onShowHealthTips;
  final bool showEmergency;
  final ValueChanged<bool> onShowEmergency;
  final bool showReports;
  final ValueChanged<bool> onShowReports;
  final bool showCancerAnalysis;
  final ValueChanged<bool> onShowCancerAnalysis;

  // 🔥 New clean callback
  final VoidCallback onOpenReminderScreen;

  final AnimationController? entranceController;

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
    this.entranceController,
  });

  @override
  State<HomePageContent> createState() => _HomePageContentState();
}

class _HomePageContentState extends State<HomePageContent>
    with TickerProviderStateMixin {
  late final Animation<double> _fadeIn;
  late final Animation<Offset> _slideUp;

  @override
  void initState() {
    super.initState();
    final ctrl = widget.entranceController ??
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 700))
          ..forward();

    _fadeIn = CurvedAnimation(parent: ctrl, curve: Curves.easeOut);

    _slideUp = Tween<Offset>(
      begin: const Offset(0, 0.02),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: ctrl, curve: Curves.easeOut));
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return "Good Morning";
    if (hour < 17) return "Good Afternoon";
    if (hour < 21) return "Good Evening";
    return "Good Night";
  }

  @override
  Widget build(BuildContext context) {
    if (widget.showHealthTips) {
      return HealthTipsScreen(
        onBack: () => widget.onShowHealthTips(false),
      );
    }
    if (widget.showEmergency) {
      return EmergencyScreen(
        onBack: () => widget.onShowEmergency(false),
      );
    }
    if (widget.showReports) {
      return ReportsScreen(
        onBack: () => widget.onShowReports(false),
      );
    }
    if (widget.showCancerAnalysis) {
      return CancerAnalysisReports(
        onBack: () => widget.onShowCancerAnalysis(false),
      );
    }

    final displayName = widget.userName.split(' ').first;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: SizedBox(
          height: 25,
          child: Marquee(
            text: "AI based cancer recurrence prediction",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.orange.shade800,
            ),
            velocity: 30.0,
            blankSpace: 80.0,
            pauseAfterRound: const Duration(seconds: 1),
          ),
        ),
      ),
      body: FadeTransition(
        opacity: _fadeIn,
        child: SlideTransition(
          position: _slideUp,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Greeting + avatar
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${_getGreeting()}, $displayName",
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,   // 🔥 BLACK
                            ),
                          ),

                          const SizedBox(height: 6),
                          Text(
                            "Small steps, big health — let's track progress.",
                            style:
                            TextStyle(color: Colors.grey.shade700),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.orange.shade300,
                            Colors.deepPurple.shade300
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          displayName.isNotEmpty
                              ? displayName[0].toUpperCase()
                              : 'U',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                const LastPredictionWidget(),
                const SizedBox(height: 20),

                const Text("Quick Access",
                    style:
                    TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),

                // OTHER TILES — untouched
                _bigTile(
                  title: "Cancer Analysis",
                  subtitle: "Start your detailed risk assessment.",
                  icon: Icons.medical_services,
                  gradient: [
                    Colors.teal.shade300,
                    Colors.teal.shade600
                  ],
                  onTap: () => widget.onShowCancerAnalysis(true),
                ),
                const SizedBox(height: 14),

                Row(
                  children: [
                    Expanded(
                      child: _smallTile(
                        title: "Emergency",
                        icon: Icons.call,
                        gradient: [
                          Colors.red.shade300,
                          Colors.red.shade600
                        ],
                        onTap: () => widget.onShowEmergency(true),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _smallTile(
                        title: "Health Tips",
                        icon: Icons.lightbulb,
                        gradient: [
                          Colors.green.shade300,
                          Colors.green.shade600
                        ],
                        onTap: () => widget.onShowHealthTips(true),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                _bigTile(
                  title: "Reports",
                  subtitle: "View summarized health reports.",
                  icon: Icons.insert_chart,
                  gradient: [
                    Colors.blue.shade400,
                    Colors.blue.shade700
                  ],
                  onTap: () => widget.onShowReports(true),
                ),

                const SizedBox(height: 26),

                // 🔥 SET REMINDER BUTTON — UPDATED
                _AnimatedButton(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(Icons.alarm_add, color: Colors.white),
                      SizedBox(width: 12),
                      Text(
                        'Set Reminder',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      )
                    ],
                  ),
                  onTap: widget.onOpenReminderScreen,
                  color: Colors.purple.shade500,
                  height: 56,
                  width: double.infinity,
                  borderRadius: 40,
                ),

                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // UI helper widgets -----------------------

  Widget _bigTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Color> gradient,
    required VoidCallback onTap,
  }) {
    return _AnimatedTile(
      height: 150,
      borderRadius: 20,
      gradient: LinearGradient(
        colors: gradient,
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                  const SizedBox(height: 6),
                  Text(subtitle,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 13)),
                ],
              ),
            ),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: Colors.white24,
              ),
              child: Icon(icon, color: Colors.white, size: 34),
            ),
          ],
        ),
      ),
    );
  }

  Widget _smallTile({
    required String title,
    required IconData icon,
    required List<Color> gradient,
    required VoidCallback onTap,
  }) {
    return _AnimatedTile(
      height: 120,
      borderRadius: 16,
      gradient: LinearGradient(
        colors: gradient,
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.white24),
              child: Icon(icon, color: Colors.white, size: 26),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white70),
          ],
        ),
      ),
    );
  }
}

// ---- ANIMATED TILE (unchanged) ----
class _AnimatedTile extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double height;
  final double borderRadius;
  final Gradient gradient;

  const _AnimatedTile({
    required this.child,
    this.onTap,
    required this.height,
    required this.borderRadius,
    required this.gradient,
  });

  @override
  State<_AnimatedTile> createState() => _AnimatedTileState();
}

class _AnimatedTileState extends State<_AnimatedTile> {
  bool _pressed = false;

  void _onTapDown(_) => setState(() => _pressed = true);
  void _onTapUp(_) => setState(() => _pressed = false);
  void _onTapCancel() => setState(() => _pressed = false);

  @override
  Widget build(BuildContext context) {
    final double scale = _pressed ? 0.97 : 1.0;

    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: (details) {
        _onTapUp(details);
        widget.onTap?.call();
      },
      onTapCancel: _onTapCancel,
      child: AnimatedScale(
        scale: scale,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: Container(
          height: widget.height,
          decoration: BoxDecoration(
            gradient: widget.gradient,
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              splashColor: Colors.white24,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

// ---- ANIMATED BUTTON (unchanged) ----
class _AnimatedButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final double height;
  final double width;
  final double borderRadius;

  const _AnimatedButton({
    required this.child,
    this.onTap,
    required this.color,
    required this.height,
    required this.width,
    required this.borderRadius,
  });

  @override
  State<_AnimatedButton> createState() => _AnimatedButtonState();
}

class _AnimatedButtonState extends State<_AnimatedButton> {
  bool _pressed = false;

  void _onTapDown(_) => setState(() => _pressed = true);
  void _onTapUp(_) => setState(() => _pressed = false);
  void _onTapCancel() => setState(() => _pressed = false);

  @override
  Widget build(BuildContext context) {
    final double scale = _pressed ? 0.985 : 1.0;

    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: (d) {
        _onTapUp(d);
        widget.onTap?.call();
      },
      onTapCancel: _onTapCancel,
      child: AnimatedScale(
        scale: scale,
        duration: const Duration(milliseconds: 120),
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              colors: [
                widget.color.withOpacity(0.98),
                widget.color.withOpacity(0.92)
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Center(
            child: DefaultTextStyle(
              style:
              const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

// ---- LastPredictionWidget (unchanged) ----
class LastPredictionWidget extends StatelessWidget {
  const LastPredictionWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return _buildMessageCard(
        title: "Not Logged In",
        message: "Please sign in to view your predictions.",
        color: Colors.grey,
      );
    }

    final predictionStream = FirebaseFirestore.instance
        .collection('predictions')
        .where('uid', isEqualTo: user.uid)
        .orderBy('createdAt', descending: true)
        .limit(1)
        .snapshots();

    return StreamBuilder<QuerySnapshot>(
      stream: predictionStream,
      builder: (context, snapshot) {
        // 🔄 LOADING
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildMessageCard(
            title: "Loading...",
            message: "Fetching your last prediction...",
            color: Colors.blueGrey,
            isLoading: true,
          );
        }

        // ❌ NO DATA
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _buildMessageCard(
            title: "No Predictions Found",
            message: "You have not made any prediction yet.",
            color: Colors.grey,
          );
        }

        // ✅ HAS DATA
        final doc = snapshot.data!.docs.first.data() as Map<String, dynamic>;

        final String result = (doc['result'] ?? "Unknown").toString();
        final Timestamp? ts = doc['createdAt'] as Timestamp?;
        final DateTime createdAt = ts?.toDate() ?? DateTime.now();

        // Determine colors and risk labels
        late Color color;
        late String riskText;

        if (result.toLowerCase().contains("high")) {
          color = Colors.red;
          riskText = "High Risk 🛑";
        } else if (result.toLowerCase().contains("moderate")) {
          color = Colors.orange;
          riskText = "Moderate Risk ⚠️";
        } else {
          color = Colors.green;
          riskText = "Low Risk ✅";
        }

        return _buildPredictionCard(
          riskText: riskText,
          color: color,
          createdAt: createdAt,
          resultText: result,
        );
      },
    );
  }

  // --- CARD WHEN DATA EXISTS ---
  Widget _buildPredictionCard({
    required String riskText,
    required Color color,
    required DateTime createdAt,
    required String resultText,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.18)),
      ),
      child: Row(
        children: [
          Icon(Icons.analytics, color: color, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Last Prediction",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 4),
                Text(
                  riskText,
                  style: TextStyle(
                      color: color, fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  "Checked on: ${DateFormat.yMMMd().format(createdAt)}",
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () {},
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              elevation: 0,
            ),
            child: const Text("View"),
          )
        ],
      ),
    );
  }

  // --- GENERIC CARD FOR LOADING / NO DATA ---
  Widget _buildMessageCard({
    required String title,
    required String message,
    required Color color,
    bool isLoading = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.18)),
      ),
      child: Row(
        children: [
          Icon(Icons.info, color: color, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                        fontSize: 15)),
                const SizedBox(height: 4),
                Text(message,
                    style: const TextStyle(color: Colors.grey, fontSize: 13)),
              ],
            ),
          ),
          if (isLoading)
            SizedBox(
                width: 26,
                height: 26,
                child:
                CircularProgressIndicator(color: color, strokeWidth: 2)),
        ],
      ),
    );
  }
}
