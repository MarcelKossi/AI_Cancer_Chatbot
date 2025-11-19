import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  User? _user;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  bool _loading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _user = _auth.currentUser;
    _loadUserData();
  }

  void _loadUserData() {
    _nameController.text = _user?.displayName ?? "";
    _phoneController.text = _user?.phoneNumber ?? "";
  }

  Future<void> _reloadUser() async {
    await _user?.reload();
    _user = _auth.currentUser;
    _loadUserData();
    setState(() {});
  }

  Future<void> _updateProfile() async {
    final name = _nameController.text.trim();
    setState(() => _saving = true);

    try {
      await _user?.updateDisplayName(name);
      await _reloadUser();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Profile updated successfully.")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to update profile: $e")),
      );
    } finally {
      setState(() => _saving = false);
    }
  }

  Future<void> _resendVerification() async {
    setState(() => _loading = true);
    try {
      await _user?.sendEmailVerification();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Verification email sent.")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Failed to send verification email.")),
      );
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _logout() async {
    await _auth.signOut();
    if (mounted) Navigator.pushReplacementNamed(context, '/login');
  }

  // ⛑️ New consistent input decoration
  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: Colors.teal),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(25),
        borderSide: BorderSide(color: Colors.teal.shade400, width: 1.3),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(25),
        borderSide: BorderSide(color: Colors.teal.shade600, width: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final verified = _user?.emailVerified ?? false;

    return Scaffold(
      backgroundColor: const Color(0xFFF5FAFA),
      appBar: AppBar(
        title: const Text("Profile"),
        backgroundColor: Colors.teal,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _reloadUser,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            const SizedBox(height: 20),

            // Avatar
            CircleAvatar(
              radius: 55,
              backgroundColor: Colors.teal.shade100,
              child: const Icon(Icons.person, size: 65, color: Colors.teal),
            ),

            const SizedBox(height: 25),

            // Full Name
            TextField(
              controller: _nameController,
              decoration: _inputDecoration("Full Name", Icons.person_outline),
            ),
            const SizedBox(height: 16),

            // Email (read only)
            TextField(
              readOnly: true,
              controller: TextEditingController(text: _user?.email ?? ""),
              decoration: _inputDecoration("Email", Icons.email_outlined)
                  .copyWith(fillColor: Colors.grey.shade200),
            ),
            const SizedBox(height: 16),

            // Phone (may be empty)
            TextField(
              readOnly: true,
              controller: _phoneController,
              decoration: _inputDecoration("Phone Number", Icons.phone),
            ),
            const SizedBox(height: 20),

            // Email verified row
            Row(
              children: [
                const Text(
                  "Email verified:",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 8),
                Icon(
                  verified ? Icons.check_circle : Icons.error,
                  color: verified ? Colors.green : Colors.redAccent,
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Resend verification
            if (!verified)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _resendVerification,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: _loading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text("Resend Verification Email"),
                ),
              ),

            const SizedBox(height: 30),

            // Save changes button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _saving ? null : _updateProfile,
                icon: const Icon(Icons.save),
                label: _saving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                  "Save Changes",
                  style: TextStyle(fontSize: 18),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 25),

            // Logout
            ElevatedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text("Logout"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(25),
                ),
                minimumSize: const Size(double.infinity, 50),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}
