import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'core/app/vision_app.dart';
import 'core/app/vision_platform.dart';
import 'core/services/app_preferences.dart';
import 'firebase_options.dart';
import 'inject_container.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await injectContainer();
  if (isVisionWindows) {
    await windowManager.ensureInitialized();
    await windowManager.setTitleBarStyle(
      TitleBarStyle.hidden,
      windowButtonVisibility: false,
    );
    await windowManager.setPreventClose(true);
    if (locator<AppPreferences>().startMaximized) {
      await windowManager.waitUntilReadyToShow();
      await windowManager.maximize();
    }
  }
  runApp(MyApp(useWindowsCaption: isVisionWindows));
}
