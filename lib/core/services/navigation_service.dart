import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_navigation.dart';

enum VisionDestination {
  startup('Inicio'),
  license('Licencia'),
  login('Iniciar sesión'),
  devices('Dispositivos'),
  manualConnection('Conexión manual'),
  initialConfiguration('Seleccionar configuración'),
  workspaceConfigurations('Cambiar workspace'),
  machine('Configuración I/O'),
  inspectionTools('Herramientas de inspección'),
  traceability('Trazabilidad'),
  users('Usuarios'),
  systemSettings('Configuración del sistema'),
  evaluation('Evaluación');

  const VisionDestination(this.label);
  final String label;

  bool get isWorkspace => switch (this) {
    workspaceConfigurations ||
    machine ||
    inspectionTools ||
    traceability ||
    users ||
    systemSettings ||
    evaluation => true,
    _ => false,
  };
}

class NavigationService {
  final IsselNavigationService issel = IsselNavigationService();
  GlobalKey<NavigatorState> get navigatorKey => issel.navigatorKey;

  RouteSettings _settings(VisionDestination destination) =>
      RouteSettings(name: destination.name, arguments: destination);

  Future<T?> navigateTo<T>(Widget page, VisionDestination destination) =>
      issel.navigateTo<T>(page, settings: _settings(destination));

  void pushReplacement(Widget page, VisionDestination destination) {
    issel.pushReplacement<void, void>(page, settings: _settings(destination));
  }

  void pushAndRemoveUntil(Widget page, VisionDestination destination) {
    issel.pushAndRemoveUntil<void>(page, settings: _settings(destination));
  }

  void backToEvaluation() {
    navigatorKey.currentState?.popUntil(
      (route) =>
          route.settings.arguments == VisionDestination.evaluation ||
          route.isFirst,
    );
  }
}
