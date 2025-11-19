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
    setState(() {
      _user = _auth.currentUser;
      _loadUserData();
    });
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

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      prefixIcon: Icon(icon, color: Colors.orange),
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(25),
        borderSide: const BorderSide(color: Colors.orange, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(25),
        borderSide: const BorderSide(color: Colors.orange, width: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final verified = _user?.emailVerified ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Profile"),
        backgroundColor: Colors.orange,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _reloadUser,
          ),
        ],
      ),
      backgroundColor: Colors.grey.shade100,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 20),

            CircleAvatar(
              radius: 55,
              backgroundColor: Colors.orange.shade100,
              child: const Icon(Icons.person, size: 65, color: Colors.orange),
            ),
            const SizedBox(height: 20),

            TextField(
              controller: _nameController,
              decoration: _inputDecoration("Full Name", Icons.person_outline),
            ),
            const SizedBox(height: 16),

            TextField(
              readOnly: true,
              controller: TextEditingController(text: _user?.email ?? ""),
              decoration: _inputDecoration("Email", Icons.email_outlined)
                  .copyWith(filled: true, fillColor: Colors.grey.shade200),
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _phoneController,
              readOnly: true,
              decoration: _inputDecoration("Phone Number", Icons.phone),
            ),
            const SizedBox(height: 20),

            Row(
              children: [
                const Text("Email verified:", style: TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                Icon(
                  verified ? Icons.check_circle : Icons.error,
                  color: verified ? Colors.green : Colors.red,
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (!verified)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _resendVerification,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                  child: _loading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text("Resend Verification Email"),
                ),
              ),
            const SizedBox(height: 30),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _saving ? null : _updateProfile,
                icon: const Icon(Icons.save, color: Colors.white),
                label: _saving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text("Save Changes",
                    style: TextStyle(color: Colors.white, fontSize: 18)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),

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
          ],
        ),
      ),
    );


  }
}