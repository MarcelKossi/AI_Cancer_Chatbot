import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:local_auth/local_auth.dart';

import '../services/auth_storage.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final LocalAuthentication _localAuth = LocalAuthentication();
  final AuthStorage _storage = AuthStorage();

  bool _biometricAvailable = false;
  bool _showBiometricButton = false;

  @override
  void initState() {
    super.initState();
    _initializeBiometricSystem();
  }

  Future<void> _initializeBiometricSystem() async {
    await _checkBiometricAvailability();
    await _loadSavedLoginState();
  }

  Future<void> _checkBiometricAvailability() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final supported = await _localAuth.isDeviceSupported();
      final biometricTypes = await _localAuth.getAvailableBiometrics();

      setState(() {
        _biometricAvailable =
            canCheck && supported && biometricTypes.isNotEmpty;
      });
    } catch (e) {
      setState(() => _biometricAvailable = false);
    }
  }

  Future<void> _loadSavedLoginState() async {
    final savedIdentifier = await _storage.getSavedIdentifier();
    final bioEnabled = await _storage.isBiometricEnabled();

    if (savedIdentifier != null) {
      _identifierController.text = savedIdentifier;
    }

    setState(() {
      _showBiometricButton = bioEnabled && _biometricAvailable;
    });
  }

  bool _isEmail(String value) {
    final regex =
    RegExp(r"^[\w\.\-]+@([\w\-]+\.)+[a-zA-Z]{2,}$");
    return regex.hasMatch(value);
  }

  Future<String?> _resolveToEmail(String identifier) async {
    if (_isEmail(identifier)) return identifier;

    // lookup username
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .where('username', isEqualTo: identifier)
        .limit(1)
        .get();

    if (snap.docs.isEmpty) return null;
    return snap.docs.first.data()['email'];
  }

  // -------------------------------------------------------
  // NORMAL PASSWORD LOGIN
  // -------------------------------------------------------
  Future<void> _login() async {
    final identifier = _identifierController.text.trim();
    final password = _passwordController.text.trim();

    if (identifier.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please fill in all fields")),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final email = await _resolveToEmail(identifier);

      if (email == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("No account found for this username/email")),
        );
        return;
      }

      final cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      User? user = cred.user;
      await user?.reload();
      user = _auth.currentUser;

      if (user == null || !user.emailVerified) {
        await _showNotVerifiedDialog(user);
        return;
      }

      // Ask to remember device
      final remember = await _showRememberDeviceDialog();
      if (remember == true) {
        await _storage.saveIdentifier(identifier);
        await _storage.savePassword(password);
        await _storage.setBiometricEnabled(true);

        setState(() {
          _showBiometricButton = _biometricAvailable;
        });
      }

      Navigator.pushReplacementNamed(context, '/home');
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // -------------------------------------------------------
  // BIOMETRIC LOGIN (UPDATED WITH LOADING)
  // -------------------------------------------------------
  Future<void> _authenticateBiometric() async {
    setState(() => _isLoading = true);

    try {
      final authenticated = await _localAuth.authenticate(
        localizedReason: 'Authenticate to login',
        options: const AuthenticationOptions(biometricOnly: true),
      );

      if (!authenticated) {
        return;
      }

      final identifier = await _storage.getSavedIdentifier();
      final password = await _storage.getSavedPassword();

      if (identifier == null || password == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("No saved login found")),
        );
        return;
      }

      final email = await _resolveToEmail(identifier);
      if (email == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Saved account no longer exists")),
        );
        await _storage.clearAll();
        return;
      }

      final cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      User? user = cred.user;
      await user?.reload();
      user = _auth.currentUser;

      if (user != null && user.emailVerified) {
        Navigator.pushReplacementNamed(context, '/home');
      } else {
        await _showNotVerifiedDialog(user);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Biometric login failed: $e")),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // -------------------------------------------------------
  // UI HELPERS
  // -------------------------------------------------------
  Future<bool?> _showRememberDeviceDialog() async {
    return showDialog<bool>(
      barrierDismissible: false,
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text(
          "Remember this device?",
          style: TextStyle(color: Colors.teal, fontWeight: FontWeight.bold),
        ),
        content: const Text("Use fingerprint for faster login next time?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("No"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Yes", style: TextStyle(color: Colors.teal)),
          ),
        ],
      ),
    );
  }

  Future<void> _showNotVerifiedDialog(User? user) async {
    return showDialog(
      barrierDismissible: false,
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text(
          "Email Not Verified",
          style: TextStyle(color: Colors.teal, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          "Please verify your email before logging in.\nResend verification?",
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await user?.sendEmailVerification();
              Navigator.pop(context);
            },
            child: const Text("Resend", style: TextStyle(color: Colors.teal)),
          ),
          TextButton(
            onPressed: () async {
              await _auth.signOut();
              Navigator.pop(context);
            },
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  Future<void> _useAnotherAccount() async {
    await _storage.clearAll();
    setState(() {
      _identifierController.clear();
      _passwordController.clear();
      _showBiometricButton = false;
    });
  }

  // -------------------------------------------------------
  // LOADING OVERLAY
  // -------------------------------------------------------
  Widget _buildLoadingOverlay() {
    return _isLoading
        ? Container(
      color: Colors.black.withOpacity(0.3),
      child: const Center(
        child: CircularProgressIndicator(color: Colors.teal),
      ),
    )
        : const SizedBox.shrink();
  }

  // -------------------------------------------------------
  // BUILD UI
  // -------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
                child: Column(
                  children: [
                    const Icon(Icons.local_hospital, color: Colors.teal, size: 90),
                    const SizedBox(height: 16),
                    const Text(
                      "Welcome Back",
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.teal,
                      ),
                    ),
                    const SizedBox(height: 30),

                    TextField(
                      controller: _identifierController,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.person, color: Colors.teal),
                        labelText: "Username or Email",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.lock_outline, color: Colors.teal),
                        labelText: "Password",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword ? Icons.visibility_off : Icons.visibility,
                            color: Colors.teal,
                          ),
                          onPressed: () =>
                              setState(() => _obscurePassword = !_obscurePassword),
                        ),
                      ),
                    ),

                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
                          );

                        },
                        child: const Text("Forgot Password?",
                            style: TextStyle(color: Colors.teal)),
                      ),
                    ),
                    const SizedBox(height: 10),

                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _login,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.teal,
                              minimumSize: const Size.fromHeight(50),
                            ),
                            child: const Text("Login"),
                          ),
                        ),
                        const SizedBox(width: 10),

                        if (_showBiometricButton)
                          IconButton(
                            icon: const Icon(Icons.fingerprint,
                                color: Colors.teal, size: 40),
                            onPressed: _isLoading ? null : _authenticateBiometric,
                          ),
                      ],
                    ),

                    TextButton(
                      onPressed: _useAnotherAccount,
                      child: const Text("Use another account"),
                    ),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text("Don't have an account? "),
                        TextButton(
                          onPressed: () =>
                              Navigator.pushReplacementNamed(context, '/signup'),
                          child: const Text("Sign Up",
                              style: TextStyle(color: Colors.teal)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // 🔥 Loading overlay on top
            _buildLoadingOverlay(),
          ],
        ),
      ),
    );
  }
}
