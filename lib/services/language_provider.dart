import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class LanguageProvider extends ChangeNotifier {
  Locale _appLocale = const Locale('ar');

  Locale get appLocale => _appLocale;

  LanguageProvider() {
    _loadFromPrefs();
  }

  Future<void> _loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final String? languageCode = prefs.getString('language_code');
    if (languageCode != null) {
      _appLocale = Locale(languageCode);
    } else {
      _appLocale = const Locale('ar');
    }
    notifyListeners();
  }

  Future<void> changeLanguage(Locale type) async {
    if (_appLocale.languageCode == type.languageCode) return;

    _appLocale = type;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language_code', type.languageCode);
    
    // Update Firestore
    await _updateUserLanguageInFirestore(type.languageCode);
    
    notifyListeners();
  }

  Future<void> _updateUserLanguageInFirestore(String languageCode) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({'appLanguage': languageCode});
      }
    } catch (e) {
      debugPrint("Error updating language in Firestore: $e");
    }
  }
}
