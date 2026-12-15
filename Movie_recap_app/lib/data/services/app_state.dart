import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/recap_project.dart';

class AppState extends ChangeNotifier {
  static late SharedPreferences _prefs;
  static const _secure = FlutterSecureStorage();

  bool onboarded = false;
  bool dark = false;
  String lang = 'en';
  List<RecapProject> recentProjects = [];
  String? geminiKey;

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  Future<void> load() async {
    onboarded = _prefs.getBool('onboarded') ?? false;
    dark = _prefs.getBool('dark') ?? false;
    lang = _prefs.getString('lang') ?? 'en';
    try {
      geminiKey = await _secure.read(key: 'gemini_key');
    } catch (_) {
      geminiKey = null;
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

  Future<void> saveGeminiKey(String key) async {
    geminiKey = key;
    try {
      await _secure.write(key: 'gemini_key', value: key);
    } catch (_) {}
    notifyListeners();
  }

  void addProject(RecapProject p) {
    recentProjects.insert(0, p);
    notifyListeners();
  }
}