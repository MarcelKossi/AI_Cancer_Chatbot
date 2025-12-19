import 'dart:io';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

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

  File? _localProfileImage;
  static const String _profileImageKey = 'local_profile_image_path';

  @override
  void initState() {
    super.initState();
    _user = _auth.currentUser;
    _loadUserData();
    _loadLocalProfileImage();
  }

  void _loadUserData() {
    _nameController.text = _user?.displayName ?? "";
    _phoneController.text = _user?.phoneNumber ?? "";
  }

  Future<void> _loadLocalProfileImage() async {
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(_profileImageKey);

    if (path != null && File(path).existsSync()) {
      setState(() {
        _localProfileImage = File(path);
      });
    }
  }

  /// PICK → CROP → SAVE LOCALLY
  Future<void> _pickAndCropProfileImage({required ImageSource source}) async {
    // Request permission for gallery
    if (source == ImageSource.gallery) {
      final status = await Permission.photos.request();
      if (!status.isGranted) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Gallery permission denied")),
        );
        return;
      }
    }

    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      imageQuality: 90,
    );

    if (picked == null) return;

    final cropped = await ImageCropper().cropImage(
      sourcePath: picked.path,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Crop Profile Picture',
          toolbarColor: Colors.teal,
          toolbarWidgetColor: Colors.white,
          lockAspectRatio: true,
          initAspectRatio: CropAspectRatioPreset.square,
          hideBottomControls: true,
          showCropGrid: true,
        ),
        IOSUiSettings(
          title: 'Crop Profile Picture',
          aspectRatioLockEnabled: true,
        ),
      ],
    );

    if (cropped == null) return;

    final dir = await getApplicationDocumentsDirectory();
    final savedImage =
    await File(cropped.path).copy('${dir.path}/profile_${_user!.uid}.jpg');

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileImageKey, savedImage.path);

    setState(() {
      _localProfileImage = savedImage;
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Profile picture updated")),
    );
  }

  /// REMOVE PROFILE IMAGE
  Future<void> _removeProfileImage() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_profileImageKey);

    if (_localProfileImage != null && _localProfileImage!.existsSync()) {
      try {
        await _localProfileImage!.delete();
      } catch (_) {}
    }

    setState(() {
      _localProfileImage = null;
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Profile picture removed")),
    );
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

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Profile updated successfully.")),
      );
    } catch (e) {
      if (!mounted) return;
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
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Verification email sent.")),
      );
    } catch (_) {
      if (!mounted) return;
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
            const SizedBox(height: 36),

            /// PROFILE AVATAR WITH OPTIONS
            GestureDetector(
              onTap: () {
                showModalBottomSheet(
                  context: context,
                  shape: const RoundedRectangleBorder(
                    borderRadius:
                    BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  builder: (_) => SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: const Icon(Icons.camera_alt),
                          title: const Text("Take photo"),
                          onTap: () {
                            Navigator.pop(context);
                            _pickAndCropProfileImage(
                                source: ImageSource.camera);
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.photo),
                          title: const Text("Choose from gallery"),
                          onTap: () {
                            Navigator.pop(context);
                            _pickAndCropProfileImage(
                                source: ImageSource.gallery);
                          },
                        ),
                        if (_localProfileImage != null)
                          ListTile(
                            leading: const Icon(Icons.delete,
                                color: Colors.redAccent),
                            title: const Text("Remove profile picture"),
                            onTap: () {
                              Navigator.pop(context);
                              _removeProfileImage();
                            },
                          ),
                        ListTile(
                          leading: const Icon(Icons.close),
                          title: const Text("Cancel"),
                          onTap: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                );
              },
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 55,
                    backgroundColor: Colors.teal.shade100,
                    backgroundImage: _localProfileImage != null
                        ? FileImage(_localProfileImage!)
                        : null,
                    child: _localProfileImage == null
                        ? const Icon(Icons.person,
                        size: 65, color: Colors.teal)
                        : null,
                  ),
                  Positioned(
                    bottom: 0,
                    right: 4,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: Colors.teal,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.camera_alt,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            TextField(
              controller: _nameController,
              decoration:
              _inputDecoration("Full Name", Icons.person_outline),
            ),
            const SizedBox(height: 16),

            TextField(
              readOnly: true,
              controller: TextEditingController(text: _user?.email ?? ""),
              decoration: _inputDecoration("Email", Icons.email_outlined)
                  .copyWith(fillColor: Colors.grey.shade200),
            ),
            const SizedBox(height: 16),

            TextField(
              readOnly: true,
              controller: _phoneController,
              decoration: _inputDecoration("Phone Number", Icons.phone),
            ),

            const SizedBox(height: 20),

            Row(
              children: [
                const Text(
                  "Email verified:",
                  style:
                  TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 8),
                Icon(
                  verified ? Icons.check_circle : Icons.error,
                  color: verified ? Colors.green : Colors.redAccent,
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

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _saving ? null : _updateProfile,
                icon: const Icon(Icons.save),
                label: _saving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text("Save Changes",
                    style: TextStyle(fontSize: 18)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 25),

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
