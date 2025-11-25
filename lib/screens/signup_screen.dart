import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController(); // NEW
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isLoading = false;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  DateTime? _selectedDate;
  String _selectedCountryCode = '+265';
  final Map<String, Map<String, dynamic>> _countryData = {
    '🇲🇼 +265': {'code': '+265', 'min': 9, 'max': 9},
    '🇹🇬 +228': {'code': '+228', 'min': 8, 'max': 8},
    '🇨🇩 +243': {'code': '+243', 'min': 9, 'max': 9},
    '🇮🇳 +91': {'code': '+91', 'min': 10, 'max': 10},
    '🇺🇸 +1': {'code': '+1', 'min': 10, 'max': 10},
    '🇬🇧 +44': {'code': '+44', 'min': 10, 'max': 10},
    '🇰🇪 +254': {'code': '+254', 'min': 9, 'max': 9},
    '🇹🇿 +255': {'code': '+255', 'min': 9, 'max': 9},
    '🇿🇲 +260': {'code': '+260', 'min': 9, 'max': 9},
    '🇿🇼 +263': {'code': '+263', 'min': 9, 'max': 9},
    '🇿🇦 +27': {'code': '+27', 'min': 9, 'max': 9},
  };

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 18),
      firstDate: DateTime(now.year - 100),
      lastDate: now,
      helpText: "Select your Date of Birth",
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _dobController.text =
        "${picked.day.toString().padLeft(2, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.year}";
        _updateAgeFromDate(picked);
      });
    }
  }

  void _updateAgeFromDate(DateTime date) {
    final now = DateTime.now();
    int age = now.year - date.year;
    if (now.month < date.month || (now.month == date.month && now.day < date.day)) {
      age--;
    }
    _ageController.text = age.toString();
  }

  Future<bool> _isUsernameUnique(String normalizedUsername) async {
    final doc = await FirebaseFirestore.instance
        .collection('usernames')
        .doc(normalizedUsername)
        .get();
    return !doc.exists;
  }

  Future<void> _signup() async {
    final fullName = _fullNameController.text.trim();
    final username = _usernameController.text.trim();
    final normalizedUsername = username.toLowerCase();
    final dob = _selectedDate;
    final age = _ageController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (fullName.isEmpty ||
        username.isEmpty ||
        dob == null ||
        email.isEmpty ||
        phone.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please fill all required fields")),
      );
      return;
    }

    // Username simple validation
    final usernameRegex = RegExp(r'^[a-zA-Z0-9._-]{3,30}$');
    if (!usernameRegex.hasMatch(username)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Username invalid (3-30 chars, letters/numbers/._-)")),
      );
      return;
    }

    // Phone length check
    final selected = _countryData.entries
        .firstWhere((e) => e.value['code'] == _selectedCountryCode)
        .value;
    final minLen = selected['min'];
    final maxLen = selected['max'];
    if (phone.length < minLen || phone.length > maxLen) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Invalid phone number for country code $_selectedCountryCode")),
      );
      return;
    }

    if (password != confirmPassword) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Passwords do not match")),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Check username uniqueness
      final unique = await _isUsernameUnique(normalizedUsername);
      if (!unique) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Username already taken. Please choose another.")),
        );
        setState(() => _isLoading = false);
        return;
      }

      UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = userCredential.user;

      if (user != null) {
        // update display name
        await user.updateDisplayName(fullName);
        await user.sendEmailVerification();

        // Save user profile including username
        final firestore = FirebaseFirestore.instance;
        final userDoc = firestore.collection('users').doc(user.uid);
        final usernameDoc = firestore.collection('usernames').doc(normalizedUsername);

        await firestore.runTransaction((txn) async {
          final usernameSnapshot = await txn.get(usernameDoc);
          if (usernameSnapshot.exists) {
            throw Exception("Username already taken. Please choose another.");
          }

          txn.set(userDoc, {
            'uid': user.uid,
            'username': username,
            'usernameLowercase': normalizedUsername,
            'fullName': fullName,
            'dateOfBirth': dob.toIso8601String(),
            'age': int.tryParse(age) ?? 0,
            'email': email,
            'phone': '$_selectedCountryCode $phone',
            'createdAt': FieldValue.serverTimestamp(),
          });

          txn.set(usernameDoc, {
            'uid': user.uid,
            'username': username,
            'email': email,
            'createdAt': FieldValue.serverTimestamp(),
          });
        });

        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Account created. Verification email sent. Please verify before logging in."),
        ));

        Navigator.pushReplacementNamed(context, '/login');
      }
    } on FirebaseAuthException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? "Signup failed")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Signup error: $e")),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      prefixIcon: Icon(icon, color: Colors.teal),
      labelText: label,
      labelStyle: const TextStyle(color: Colors.black54),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(25),
        borderSide: const BorderSide(color: Colors.teal, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(25),
        borderSide: const BorderSide(color: Colors.teal, width: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 50),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.person_add_alt_1, color: Colors.teal, size: 90),
            const SizedBox(height: 12),
            const Text(
              "Create Account",
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: Colors.teal,
              ),
            ),
            const SizedBox(height: 30),

            // Full Name
            TextField(
              controller: _fullNameController,
              decoration: _inputDecoration("Full Name", Icons.person_outline),
            ),
            const SizedBox(height: 20),

            // Username (NEW)
            TextField(
              controller: _usernameController,
              decoration: _inputDecoration("Username (unique)", Icons.person),
            ),
            const SizedBox(height: 20),

            // Date of Birth picker
            TextField(
              controller: _dobController,
              readOnly: true,
              onTap: _pickDateOfBirth,
              decoration:
              _inputDecoration("Date of Birth (DD-MM-YYYY)", Icons.calendar_today_outlined),
            ),
            const SizedBox(height: 20),

            // Country code and phone number
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<String>(
                    initialValue: _countryData.entries
                        .firstWhere((e) => e.value['code'] == _selectedCountryCode)
                        .key,
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25),
                        borderSide: const BorderSide(color: Colors.teal, width: 1.5),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25),
                        borderSide: const BorderSide(color: Colors.teal, width: 2),
                      ),
                    ),
                    items: _countryData.keys
                        .map((key) => DropdownMenuItem(value: key, child: Text(key)))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedCountryCode = _countryData[value]!['code']);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 5,
                  child: TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    maxLength: 10,
                    decoration: _inputDecoration("Phone Number", Icons.phone_android_outlined),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Email
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: _inputDecoration("Email Address", Icons.email_outlined),
            ),
            const SizedBox(height: 20),

            // Password
            TextField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              decoration: _inputDecoration("Password", Icons.lock_outline).copyWith(
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    color: Colors.teal,
                  ),
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Confirm Password
            TextField(
              controller: _confirmPasswordController,
              obscureText: _obscureConfirm,
              decoration: _inputDecoration("Confirm Password", Icons.lock_outline).copyWith(
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    color: Colors.teal,
                  ),
                  onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
            ),
            const SizedBox(height: 30),

            // Sign Up Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _signup,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                  elevation: 3,
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                  "Sign Up",
                  style: TextStyle(
                    fontSize: 18,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text("Already have an account? ", style: TextStyle(color: Colors.black87)),
                TextButton(
                  onPressed: () => Navigator.pushReplacementNamed(context, '/login'),
                  child: const Text(
                    "Login",
                    style: TextStyle(
                      color: Colors.teal,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
