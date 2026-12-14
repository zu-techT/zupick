import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'config.dart';
import 'models.dart';

class AppState extends ChangeNotifier {
  AppState._();
  static final AppState instance = AppState._();

  ConfigData? config;
  AccountData? account;
  String language = 'en';
  bool booting = true;
  bool busy = false;
  String? bootError;

  bool get loggedIn => Api.instance.loggedIn;
  L get strings => L(language);

  Future<void> bootstrap() async {
    booting = true;
    bootError = null;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    language = prefs.getString('zp_language') ?? 'en';
    await Api.instance.load();
    try {
      config = await Api.instance.config();
      if (Api.instance.loggedIn) {
        account = await Api.instance.me();
        language = account?.user.language ?? language;
        await prefs.setString('zp_language', language);
      }
    } on ApiException catch (e) {
      bootError = e.message;
      if (e.status == 401) {
        await Api.instance.logout();
        account = null;
      }
    } catch (_) {
      bootError = 'Could not connect to zupick. Check your internet.';
    }
    booting = false;
    notifyListeners();
  }

  Future<void> refreshAccount({bool silent = false}) async {
    if (!Api.instance.loggedIn) return;
    if (!silent) {
      busy = true;
      notifyListeners();
    }
    try {
      account = await Api.instance.me();
      bootError = null;
    } on ApiException catch (e) {
      if (e.status == 401) {
        account = null;
      } else if (!silent) {
        bootError = e.message;
      }
    } finally {
      busy = false;
      if (!silent) notifyListeners();
    }
  }

  Future<void> reloadConfig() async {
    try {
      config = await Api.instance.config();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> setLanguage(String code) async {
    language = code;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('zp_language', code);
    notifyListeners();
    if (Api.instance.loggedIn) {
      try {
        account = await Api.instance.updateProfile(language: code);
      } catch (_) {}
    }
  }

  void setAccount(AccountData data) {
    account = data;
    if (data.user.language.isNotEmpty && data.user.language != language) {
      language = data.user.language;
    }
    notifyListeners();
  }

  Future<AccountData> updateProfile({String? name, String? email}) async {
    final data = await Api.instance.updateProfile(name: name, email: email);
    account = data;
    notifyListeners();
    return data;
  }

  bool hasPass(String platform) => account?.hasPass(platform) ?? false;
  bool get hasAnyPass => account?.hasAnyPass ?? false;

  Future<void> signOut() async {
    await Api.instance.logout();
    account = null;
    notifyListeners();
  }
}
