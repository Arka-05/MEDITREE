import 'package:shared_preferences/shared_preferences.dart';

class AuthPreferences {
  const AuthPreferences._();

  static const String rememberMeKey = 'remember_me';
  static const String savedEmailKey = 'saved_email';

  static Future<bool> rememberMe() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(rememberMeKey) ?? false;
  }

  static Future<String?> savedEmail() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(savedEmailKey);
  }

  static Future<void> save({
    required bool rememberMe,
    String? email,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(rememberMeKey, rememberMe);
    if (rememberMe && email != null) {
      await prefs.setString(savedEmailKey, email);
    } else {
      await prefs.remove(savedEmailKey);
    }
  }

  static Future<void> clear() => save(rememberMe: false);
}
