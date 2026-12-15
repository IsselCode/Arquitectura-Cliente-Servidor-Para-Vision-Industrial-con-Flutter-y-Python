import 'package:flutter/foundation.dart';

bool get isVisionWindows =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

bool get usesVisionDesktopShell =>
    !kIsWeb &&
    switch (defaultTargetPlatform) {
      TargetPlatform.windows ||
      TargetPlatform.macOS ||
      TargetPlatform.linux => true,
      _ => false,
    };
