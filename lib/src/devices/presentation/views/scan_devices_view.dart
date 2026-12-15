import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';
import 'package:provider/provider.dart';

import '../../../../commons/dialogs/retry_progress_dialog.dart';
import '../../../../core/app/consts.dart';
import '../../../../core/app/vision_platform.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/toast_service.dart';
import '../../../../inject_container.dart';
import '../../domain/entities/device_entity.dart';
import '../../../../commons/widgets/vision_content.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../workspace/presentation/controllers/config_controller.dart';
import '../controllers/device_controller.dart';
import '../../../auth/presentation/views/login_view.dart';
import 'manual_connection_view.dart';

class ScanDevicesView extends StatefulWidget {
  const ScanDevicesView({super.key});

  @override
  State<ScanDevicesView> createState() => _ScanDevicesViewState();
}

class _ScanDevicesViewState extends State<ScanDevicesView> {
  late Future<AppResult<List<DeviceEntity>>> _devices;
  bool _selecting = false;

  @override
  void initState() {
    super.initState();
    _devices = context.read<DeviceController>().discover();
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<AppResult<List<DeviceEntity>>>(
    future: _devices,
    builder: (context, snapshot) {
      final loading = snapshot.connectionState != ConnectionState.done;
      final result = snapshot.data;
      final devices = switch (result) {
        AppSuccess<List<DeviceEntity>>(:final value) => value,
        _ => const <DeviceEntity>[],
      };
      final failed =
          snapshot.hasError || result is AppError<List<DeviceEntity>>;
      final hasResults = !failed && devices.isNotEmpty;
      final refreshing = hasResults && loading;
      final showBackBar =
          !usesVisionDesktopShell &&
          ModalRoute.of(context)?.impliesAppBarDismissal == true;

      return Stack(
        fit: StackFit.expand,
        children: [
          ExcludeFocus(
            excluding: refreshing,
            child: ExcludeSemantics(
              excluding: refreshing,
              child: Scaffold(
                appBar: usesVisionDesktopShell
                    ? null
                    : AppBar(toolbarHeight: showBackBar ? kToolbarHeight : 0),
                body: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxHeight < 400;
                    return VisionContent(
                      centerWhenWide: !hasResults,
                      centerWhenNarrow: !hasResults,
                      maxWidth: hasResults ? 1180 : (compact ? 460 : 520),
                      padding: compact
                          ? const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            )
                          : null,
                      child: hasResults
                          ? _buildResults(devices, refreshing: refreshing)
                          : _scanStatus(
                              loading
                                  ? 'Buscando servidores en la red local…'
                                  : failed
                                  ? 'No se pudo completar la búsqueda.'
                                  : 'No se encontraron servidores en la red local.',
                              loading: loading,
                            ),
                    );
                  },
                ),
              ),
            ),
          ),
          if (refreshing) ...[
            ModalBarrier(
              color: DialogTheme.of(context).barrierColor ?? Colors.black54,
              dismissible: false,
            ),
            const RetryProgressDialog(
              title: 'Buscando servidores',
              imageAsset: AppAssets.servidor,
            ),
          ],
        ],
      );
    },
  );

  Widget _buildResults(List<DeviceEntity> devices, {required bool refreshing}) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    const gap = 20.0;
    final title = devices.length == 1
        ? '1 servidor en la red'
        : '${devices.length} servidores en la red';
    final labelScale = (MediaQuery.textScalerOf(context).scale(15) / 15).clamp(
      1.0,
      double.infinity,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 1080 ? 3 : (width >= 620 ? 2 : 1);
        final cardWidth = (width - gap * (columns - 1)) / columns;
        final imageSize = cardWidth >= 340 ? 80.0 : 64.0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: gap,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                _heading(title: title, textAlign: TextAlign.start),
                IsselButton(
                  text: 'Volver a buscar',
                  width: 176.0 * labelScale,
                  height: 48.0 * labelScale,
                  color: colors.surface,
                  textColor: refreshing ? colors.outline : colors.primary,
                  onTap: refreshing ? null : _scan,
                ),
              ],
            ),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              builder: (context, opacity, child) =>
                  Opacity(opacity: opacity, child: child),
              child: Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final device in devices)
                    SizedBox(
                      width: cardWidth,
                      child: _deviceCard(device, imageSize: imageSize),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _heading({
    String title = 'Servidores en la red',
    TextAlign textAlign = TextAlign.center,
  }) => Semantics(
    header: true,
    child: Text(
      title,
      textAlign: textAlign,
      style: Theme.of(context).textTheme.titleMedium,
    ),
  );

  Widget _scanStatus(String message, {required bool loading}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        spacing: 28,
        children: [
          _heading(),
          Semantics(
            liveRegion: true,
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          if (!loading)
            Column(
              spacing: 12,
              children: [
                IsselButton(
                  text: 'Conectar por IP',
                  width: 220,
                  onTap: _openManualConnection,
                ),
                IsselButton(
                  text: 'Reintentar',
                  width: 220,
                  color: theme.colorScheme.surface,
                  textColor: theme.colorScheme.primary,
                  onTap: _scan,
                ),
              ],
            ),
          if (loading && !MediaQuery.disableAnimationsOf(context))
            IsselCircularProgressIndicator(),
        ],
      ),
    );
  }

  Widget _deviceCard(DeviceEntity device, {required double imageSize}) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      child: IsselPill(
        color: colors.surface,
        height: null,
        padding: const EdgeInsets.all(20),
        onTap: () => _select(device),
        widget: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 84),
          child: Row(
            spacing: 16,
            children: [
              Image.asset(
                AppAssets.servidor,
                width: imageSize,
                height: imageSize,
                fit: BoxFit.contain,
                cacheWidth: 240,
                excludeFromSemantics: true,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    Text(
                      device.name.isEmpty ? device.host : device.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${device.host}:${device.port}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.outline,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colors.outline),
            ],
          ),
        ),
      ),
    );
  }

  void _scan() => setState(() {
    _devices = context.read<DeviceController>().discover();
  });

  Future<void> _openManualConnection() async {
    final device = await locator<NavigationService>().navigateTo<DeviceEntity>(
      const ManualConnectionView(),
      VisionDestination.manualConnection,
    );
    if (!mounted ||
        device == null ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    _select(device);
  }

  Future<void> _select(DeviceEntity device) async {
    if (_selecting) return;
    _selecting = true;
    try {
      final result = await context.read<AuthController>().clearSession();
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (result case AppError<void>(:final failure)) {
        locator<ToastService>().error(failure.message);
        return;
      }
      context.read<ConfigController>().clearSelection();
      context.read<DeviceController>().selectDevice(device);
      locator<NavigationService>().navigateTo(
        LoginView(server: device),
        VisionDestination.login,
      );
    } finally {
      _selecting = false;
    }
  }
}
