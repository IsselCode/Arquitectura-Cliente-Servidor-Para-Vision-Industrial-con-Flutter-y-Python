import 'dart:async';

import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:flutter/material.dart';

import '../../../../core/services/app_preferences.dart';

class AppIsselController extends IsselAppController {
  AppIsselController({
    required IsselNavigationService navigation,
    AppPreferences? preferences,
  }) : _preferences = preferences,
       super(
         navigation: navigation,
         config: const IsselAppConfig(
           title: 'Visión industrial',
           desktop: IsselDesktopConfig(sidebarWidth: 232),
           lightTheme: IsselThemeConfig(
             colors: IsselThemeColors.light(outline: Color(0xff5d6073)),
           ),
           darkTheme: IsselThemeConfig(
             colors: IsselThemeColors.dark(
               primary: Color(0xff86a7ff),
               onPrimary: Color(0xff111a32),
               outline: Color(0xffa9aec4),
               error: Color(0xffff8c84),
               onError: Color(0xff43070a),
             ),
           ),
           themeMode: ThemeMode.light,
         ),
       ) {
    if (preferences != null) {
      _lastThemeMode = preferences.themeMode;
      setThemeMode(_lastThemeMode);
      theme.addListener(_persistTheme);
    }
  }

  final AppPreferences? _preferences;
  late ThemeMode _lastThemeMode;

  void _persistTheme() {
    final mode = theme.themeMode;
    if (mode == _lastThemeMode) return;
    _lastThemeMode = mode;
    unawaited(_preferences!.setThemeMode(mode));
  }

  @override
  void dispose() {
    if (_preferences != null) theme.removeListener(_persistTheme);
    super.dispose();
  }

  void configure({
    String? title,
    ThemeMode? themeMode,
    IsselThemeConfig? lightTheme,
    IsselThemeConfig? darkTheme,
    IsselDesktopConfig? desktop,
  }) => updateConfig(
    config.copyWith(
      title: title,
      themeMode: themeMode,
      lightTheme: lightTheme,
      darkTheme: darkTheme,
      desktop: desktop,
    ),
  );

  void setTitle(String title) => configure(title: title);
  void setThemeMode(ThemeMode mode) => configure(themeMode: mode);
  void updateLightTheme(IsselThemeConfig theme) => configure(lightTheme: theme);
  void updateDarkTheme(IsselThemeConfig theme) => configure(darkTheme: theme);
  void updateLightColors(IsselThemeColors colors) =>
      updateLightTheme(config.lightTheme.copyWith(colors: colors));
  void updateDarkColors(IsselThemeColors colors) =>
      updateDarkTheme(config.darkTheme.copyWith(colors: colors));
  void updateLightText(IsselTextThemeConfig text) =>
      updateLightTheme(config.lightTheme.copyWith(text: text));
  void updateDarkText(IsselTextThemeConfig text) =>
      updateDarkTheme(config.darkTheme.copyWith(text: text));
  void updateDesktop(IsselDesktopConfig desktop) => configure(desktop: desktop);
}
