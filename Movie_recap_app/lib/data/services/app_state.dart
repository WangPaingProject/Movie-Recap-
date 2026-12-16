import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/recap_project.dart';

class AppState extends ChangeNotifier {
  static late SharedPreferences _prefs;
  static const _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  bool onboarded = false;
  bool dark = false;
  String lang = 'en';
  List<RecapProject> recentProjects = [];
  String? geminiKey;
  int chunkMinutes = 5;

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  Future<void> load() async {
    onboarded = _prefs.getBool('onboarded') ?? false;
    dark = _prefs.getBool('dark') ?? false;
    lang = _prefs.getString('lang') ?? 'en';
    chunkMinutes = _prefs.getInt('chunkMinutes') ?? 5;

    // Try secure storage first
    try {
      geminiKey = await _secure.read(key: 'gemini_key');
    } catch (_) {
      geminiKey = null;
    }
    // Fallback to SharedPreferences if secure failed
    if (geminiKey == null || geminiKey!.isEmpty) {
      geminiKey = _prefs.getString('gemini_key_fallback');
      if (geminiKey != null && geminiKey!.isNotEmpty) {
        // Re-save to secure storage
        try {
          await _secure.write(key: 'gemini_key', value: geminiKey!);
        } catch (_) {}
      }
    }
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    onboarded = true;
    await _prefs.setBool('onboarded', true);
    notifyListeners();
  }

  Future<void> setDark(bool v) async {
    dark = v;
    await _prefs.setBool('dark', v);
    notifyListeners();
  }

  Future<void> setLang(String v) async {
    lang = v;
    await _prefs.setString('lang', v);
    notifyListeners();
  }

  Future<void> setChunkMinutes(int v) async {
    chunkMinutes = v;
    await _prefs.setInt('chunkMinutes', v);
    notifyListeners();
  }

  Future<void> saveGeminiKey(String key) async {
    geminiKey = key;
    // Save to BOTH secure storage and SharedPreferences (fallback)
    try {
      await _secure.write(key: 'gemini_key', value: key);
    } catch (_) {}
    await _prefs.setString('gemini_key_fallback', key);
    notifyListeners();
  }

  void addProject(RecapProject p) {
    recentProjects.insert(0, p);
    notifyListeners();
  }
}
