import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppPreferences {
  AppPreferences(this._storage);

  final SharedPreferences _storage;

  static const _themeKey = 'appearance.theme_mode';
  static const _confirmKey = 'application.confirm_exit';
  static const _maximizedKey = 'window.start_maximized';

  ThemeMode get themeMode =>
      ThemeMode.values
          .where((mode) => mode.name == _storage.getString(_themeKey))
          .firstOrNull ??
      ThemeMode.light;

  bool get confirmExit => _storage.getBool(_confirmKey) ?? true;
  bool get startMaximized => _storage.getBool(_maximizedKey) ?? false;

  Future<bool> setThemeMode(ThemeMode mode) =>
      _save(() => _storage.setString(_themeKey, mode.name));

  Future<bool> setConfirmExit(bool enabled) =>
      _save(() => _storage.setBool(_confirmKey, enabled));

  Future<bool> setStartMaximized(bool enabled) =>
      _save(() => _storage.setBool(_maximizedKey, enabled));

  Future<bool> _save(Future<bool> Function() write) async {
    try {
      if (await write()) return true;
    } on PlatformException {
      // SharedPreferences updates its cache before the platform write.
    }
    try {
      await _storage.reload();
    } on PlatformException {
      return false;
    }
    return false;
  }
}
