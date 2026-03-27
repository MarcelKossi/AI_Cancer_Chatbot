import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthStorage {
  static const _kSavedIdentifierKey = 'saved_identifier'; // email or username
  static const _kBiometricEnabledKey = 'biometric_enabled';
  static const _kUseEmailAsIdentifierKey = 'use_email_identifier'; // optional flag
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  // Save identifier (email or username) to SharedPreferences
  Future<void> saveIdentifier(String identifier) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSavedIdentifierKey, identifier);
  }

  Future<String?> getSavedIdentifier() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kSavedIdentifierKey);
  }

  Future<void> clearIdentifier() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kSavedIdentifierKey);
  }

  // Save password to secure storage
  Future<void> savePassword(String password) async {
    await _secureStorage.write(key: 'password', value: password);
  }

  Future<String?> getSavedPassword() async {
    return _secureStorage.read(key: 'password');
  }

  Future<void> clearPassword() async {
    await _secureStorage.delete(key: 'password');
  }

  // Biometric flag
  Future<void> setBiometricEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kBiometricEnabledKey, enabled);
  }

  Future<bool> isBiometricEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kBiometricEnabledKey) ?? false;
  }

  // Clear everything (used for "Use another account")
  Future<void> clearAll() async {
    await clearIdentifier();
    await clearPassword();
    await setBiometricEnabled(false);
  }
}
