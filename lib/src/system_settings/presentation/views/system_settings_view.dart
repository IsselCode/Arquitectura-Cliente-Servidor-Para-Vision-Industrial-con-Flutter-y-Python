import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';
import 'package:provider/provider.dart';

import '../../../../commons/widgets/vision_content.dart';
import '../../../../core/app/vision_platform.dart';
import '../../../../core/services/app_preferences.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/server_api.dart';
import '../../../../core/services/toast_service.dart';
import '../../../../inject_container.dart';
import '../../../issel/presentation/controllers/app_issel_controller.dart';
import '../../../workspace/presentation/widgets/workspace_scaffold.dart';
import '../../domain/repositories/business_settings_repository.dart';
import '../controllers/business_settings_controller.dart';

class SystemSettingsView extends StatefulWidget {
  const SystemSettingsView({
    super.key,
    required this.repository,
    required this.preferences,
  });

  final BusinessSettingsRepository repository;
  final AppPreferences preferences;

  @override
  State<SystemSettingsView> createState() => _SystemSettingsViewState();
}

class _SystemSettingsViewState extends State<SystemSettingsView> {
  bool _savingPreference = false;

  @override
  Widget build(BuildContext context) {
    final themeController = context.watch<AppIsselController>().theme;
    final administrator = context.watch<ServerApi?>()?.isAdministrator;
    Widget content(bool isAdministrator) => WorkspaceScaffold(
      destination: VisionDestination.systemSettings,
      body: VisionContent(
        padding: const EdgeInsets.all(20),
        child: Column(
          spacing: 16,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isAdministrator)
              _BusinessSettingsCard(repository: widget.repository),
            _applicationSettings(),
            _SettingsCard(
              title: 'Apariencia',
              children: [
                IsselThemeSelector(
                  controller: themeController,
                  wideBreakpoint: 600,
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (administrator == null) return content(false);
    return ValueListenableBuilder(
      valueListenable: administrator,
      builder: (_, isAdministrator, _) => content(isAdministrator),
    );
  }

  Widget _applicationSettings() {
    final preferences = widget.preferences;
    return _SettingsCard(
      title: 'Preferencias de la aplicación',
      children: [
        _settingSwitch(
          context,
          isVisionWindows
              ? 'Confirmar al salir o cerrar sesión'
              : 'Confirmar al cerrar sesión',
          preferences.confirmExit,
          _savingPreference
              ? null
              : (value) =>
                    _savePreference(() => preferences.setConfirmExit(value)),
        ),
        if (isVisionWindows)
          _settingSwitch(
            context,
            'Iniciar con la ventana maximizada',
            preferences.startMaximized,
            _savingPreference
                ? null
                : (value) => _savePreference(
                    () => preferences.setStartMaximized(value),
                  ),
          ),
      ],
    );
  }

  Future<void> _savePreference(Future<bool> Function() save) async {
    if (_savingPreference) return;
    setState(() => _savingPreference = true);
    final saved = await save();
    if (!mounted) return;
    setState(() => _savingPreference = false);
    if (!saved) {
      locator<ToastService>().error('No se pudo guardar la preferencia.');
    }
  }
}

class _BusinessSettingsCard extends StatefulWidget {
  const _BusinessSettingsCard({required this.repository});

  final BusinessSettingsRepository repository;

  @override
  State<_BusinessSettingsCard> createState() => _BusinessSettingsCardState();
}

class _BusinessSettingsCardState extends State<_BusinessSettingsCard> {
  late final _controller = BusinessSettingsController(widget.repository);

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => _buildSettings(context),
  );

  Widget _buildSettings(BuildContext context) {
    final settings = _controller.settings;
    return _SettingsCard(
      title: 'Configuración del negocio',
      children: [
        if (settings != null) ...[
          for (final setting in BusinessSetting.values)
            if (settings[setting] case final enabled?)
              _settingSwitch(
                context,
                setting.label,
                enabled,
                _controller.isSaving(setting)
                    ? null
                    : (value) => _update(setting, value),
                subtitle: setting == BusinessSetting.traceDrawOverlays
                    ? 'Se aplica a los JPEG de trazabilidad al guardarlos, '
                          'incluso durante la inferencia.'
                    : null,
              ),
        ] else if (_controller.failure case final failure?) ...[
          Text(
            failure.code == 'authorization_error'
                ? 'Solo los administradores pueden gestionar estos ajustes.'
                : failure.message,
          ),
          if (failure.code != 'authorization_error')
            IsselButton(
              text: 'Reintentar',
              height: 48,
              onTap: _controller.busy ? null : _controller.load,
            ),
        ] else
          const Text('Cargando configuración del negocio…'),
      ],
    );
  }

  Future<void> _update(BusinessSetting setting, bool value) async {
    final result = await _controller.update(setting, value);
    if (result case AppError<BusinessSettings>(:final failure) when mounted) {
      locator<ToastService>().error(failure.message);
    }
  }
}

Widget _settingSwitch(
  BuildContext context,
  String title,
  bool selected,
  ValueChanged<bool>? change, {
  String? subtitle,
}) => SwitchListTile(
  title: Text(title),
  subtitle: subtitle == null ? null : Text(subtitle),
  value: selected,
  onChanged: change,
  tileColor: Theme.of(context).colorScheme.surfaceContainer,
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
);

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => VisionSurface(
    child: Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        ...children,
      ],
    ),
  );
}
