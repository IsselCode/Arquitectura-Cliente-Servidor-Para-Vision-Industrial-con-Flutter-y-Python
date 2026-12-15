import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';

class ToastService {
  ToastService({this._recovering});

  final ValueListenable<bool>? _recovering;
  static const config = ToastificationConfig(maxToastLimit: 1);
  int _revision = 0;

  void error(String text) {
    if (_recovering?.value == true) return;
    _show(text, ToastificationType.error, Icons.error_outline);
  }

  void success(String text) =>
      _show(text, ToastificationType.success, Icons.verified_outlined);

  void _show(String text, ToastificationType type, IconData icon) {
    final revision = ++_revision;
    toastification.show(
      type: type,
      style: ToastificationStyle.fillColored,
      title: Text(text),
      alignment: Alignment.topLeft,
      autoCloseDuration: const Duration(seconds: 4),
      animationBuilder: (context, animation, alignment, child) =>
          revision == _revision
          ? FadeTransition(opacity: animation, child: child)
          : const SizedBox.shrink(),
      icon: Icon(icon),
      borderRadius: BorderRadius.circular(12.0),
      boxShadow: lowModeShadow,
      showProgressBar: true,
      dragToClose: true,
    );
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}
