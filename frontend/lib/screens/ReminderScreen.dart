import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../services/notification_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/services.dart';

class ReminderScreen extends StatefulWidget {
  const ReminderScreen({super.key});

  @override
  State<ReminderScreen> createState() => _ReminderScreenState();
}

class _ReminderScreenState extends State<ReminderScreen>
    with TickerProviderStateMixin {
  DateTime? _selectedDateTime;
  String? _selectedAlarmSong;

  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  late final AnimationController _fadeCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();

    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);

    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(_fadeAnim);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fadeCtrl.forward();
    });
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    super.dispose();
  }

  void _pickAlarmSong() {
    setState(() {
      _selectedAlarmSong = "Morning_Glow.mp3"; // placeholder
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content:
          Text("Alarm song selection is in progress and coming soon 🎵💛")),
    );
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null) return;

    final time =
    await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (time == null) return;

    setState(() {
      _selectedDateTime =
          DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _saveReminder() async {
    if (_selectedDateTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please choose a date and time 💛")));
      return;
    }

    final user = _auth.currentUser;
    if (user == null) return;

    if (_selectedDateTime!.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please choose a future time 🌟")));
      return;
    }

    final id = DateTime.now().millisecondsSinceEpoch % 2147483647;

    final reminder = {
      'uid': user.uid,
      'scheduledAt': Timestamp.fromDate(_selectedDateTime!),  // FIXED
      'createdAt': Timestamp.fromDate(DateTime.now()),        // FIXED
      'title': "Health Check Reminder",
      'body': "Reminder set for ${DateFormat.yMMMMd().add_jm().format(_selectedDateTime!)}",
      'alarmSong': _selectedAlarmSong,
      'active': true,
      'notificationId': id,
    };

    try {
      final doc = await _firestore.collection("reminders").add(reminder);

      await NotificationService.scheduleNotification(
        id: id,
        title: reminder['title'] as String,
        body: reminder['body'] as String,
        scheduledDate: _selectedDateTime!,
      );

      await doc.update({'scheduled': true});

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Reminder created successfully 🎉")));

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        centerTitle: true,
        title: Text(
          "Manage Your Reminders 💖",
          style: TextStyle(
            color: Colors.orange.shade800,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.orange.shade50, Colors.pink.shade50],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: FadeTransition(
          opacity: _fadeAnim,
          child: SlideTransition(
            position: _slideAnim,
            child: Padding(
              padding: const EdgeInsets.only(top: 100, left: 16, right: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Tile 1 — Date & Time
                  _CuteTile(
                    title: "Reminder Time",
                    icon: Icons.access_time,
                    subtitle: _selectedDateTime == null
                        ? "Tap to choose"
                        : DateFormat.yMMMd()
                        .add_jm()
                        .format(_selectedDateTime!),
                    color: Colors.teal,
                    onTap: _pickDateTime,
                  ),

                  const SizedBox(height: 14),

                  // Tile 2 — Alarm Tone
                  _CuteTile(
                    title: "Alarm Sound",
                    icon: Icons.music_note,
                    subtitle: _selectedAlarmSong ?? "Default",
                    color: Colors.purple,
                    onTap: _pickAlarmSong,
                  ),

                  const SizedBox(height: 30),

                  Text(
                    "Your Reminders",
                    style: TextStyle(
                        fontSize: 18,
                        color: Colors.orange.shade800,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),

                  // LIST OF REMINDERS
                  Expanded(
                    child: StreamBuilder<QuerySnapshot>(
                      stream: _firestore
                          .collection('reminders')
                          .where('uid', isEqualTo: _auth.currentUser!.uid)
                          .orderBy('scheduledAt')
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) {
                          return const Center(
                              child: CircularProgressIndicator());
                        }

                        final reminders = snapshot.data!.docs;

                        if (reminders.isEmpty) {
                          return const Center(
                            child: Text(
                              "No reminders yet 🌼",
                              style:
                              TextStyle(fontSize: 16, color: Colors.grey),
                            ),
                          );
                        }

                        return ListView.builder(
                          padding: const EdgeInsets.only(bottom: 20),
                          itemCount: reminders.length,
                          itemBuilder: (context, index) {
                            final r = reminders[index];
                            final time =
                            (r['scheduledAt'] as Timestamp).toDate();

                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  color:
                                  Colors.orange.shade100.withOpacity(0.4),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.alarm,
                                        color: Colors.orange.shade700,
                                        size: 30),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            DateFormat.yMMMd()
                                                .add_jm()
                                                .format(time),
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            "Alarm: ${r['alarmSong'] ?? 'Default'}",
                                            style: const TextStyle(
                                                color: Colors.grey),
                                          ),
                                        ],
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () async {
                                        await _firestore
                                            .collection('reminders')
                                            .doc(r.id)
                                            .delete();

                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(const SnackBar(
                                            content: Text(
                                                "Reminder deleted 🗑")));
                                      },
                                      child: Icon(Icons.delete,
                                          color: Colors.red.shade400),
                                    )
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 10),

                  _CuteActionButton(
                    text: "Save Reminder",
                    icon: Icons.alarm_add,
                    disabled: _selectedDateTime == null,
                    onTap: _saveReminder,
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------- Cute Tile -------------------
class _CuteTile extends StatefulWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _CuteTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  State<_CuteTile> createState() => _CuteTileState();
}

class _CuteTileState extends State<_CuteTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scale = _pressed ? 0.97 : 1.0;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: scale,
        duration: const Duration(milliseconds: 100),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                widget.color.withOpacity(0.8),
                widget.color.withOpacity(0.55)
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: widget.color.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 6),
              )
            ],
          ),
          child: Row(
            children: [
              Icon(widget.icon, color: Colors.white, size: 32),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.title,
                        style: const TextStyle(
                            fontSize: 18,
                            color: Colors.white,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(widget.subtitle,
                        style:
                        const TextStyle(fontSize: 14, color: Colors.white70)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.white70)
            ],
          ),
        ),
      ),
    );
  }
}

// ----------------- Cute Action Button -------------------
class _CuteActionButton extends StatelessWidget {
  final String text;
  final IconData icon;
  final bool disabled;
  final VoidCallback onTap;

  const _CuteActionButton({
    required this.text,
    required this.icon,
    required this.disabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: disabled ? 0.5 : 1,
      child: GestureDetector(
        onTap: disabled ? null : onTap,
        child: Container(
          height: 60,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.orange.shade400,
                Colors.orange.shade600,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(40),
            boxShadow: [
              BoxShadow(
                color: Colors.orange.shade300,
                blurRadius: 14,
                offset: const Offset(0, 5),
              )
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white),
              const SizedBox(width: 10),
              Text(
                text,
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white),
              )
            ],
          ),
        ),
      ),
    );
  }
}
