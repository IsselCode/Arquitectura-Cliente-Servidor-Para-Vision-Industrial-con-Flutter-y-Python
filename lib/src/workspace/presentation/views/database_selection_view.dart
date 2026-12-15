import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';
import 'package:provider/provider.dart';

import '../../../../commons/dialogs/retry_progress_dialog.dart';
import '../../../../commons/widgets/vision_content.dart';
import '../../../../core/app/consts.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/toast_service.dart';
import '../../../../inject_container.dart';
import '../../../evaluation/presentation/views/eval_view.dart';
import '../../domain/entities/config_entity.dart';
import '../controllers/config_controller.dart';
import '../dialogs/delete_db_dialog.dart';
import '../dialogs/workspace_actions_dialog.dart';
import '../dialogs/workspace_name_dialog.dart';

class DatabaseSelectionView extends StatefulWidget {
  const DatabaseSelectionView({super.key, this.returnToEvaluation = false});

  final bool returnToEvaluation;

  @override
  State<DatabaseSelectionView> createState() => _DatabaseSelectionViewState();
}

class _DatabaseSelectionViewState extends State<DatabaseSelectionView> {
  late Future<AppResult<List<ConfigEntity>>> _load;
  late final String? _previousWorkspace;
  bool _busy = false;
  bool _selecting = false;
  String? _focusedKey;
  int _carouselRevision = 0;

  @override
  void initState() {
    super.initState();
    final controller = context.read<ConfigController>();
    _previousWorkspace = controller.selectedConfig?.filename;
    _load = controller.loadDatabases();
  }

  @override
  Widget build(BuildContext context) {
    final configs = context.watch<ConfigController>();
    final hasValidDestination =
        !widget.returnToEvaluation || configs.selectedConfig != null;
    final canExit = Navigator.canPop(context) && hasValidDestination;
    final canGoBack =
        canExit && widget.returnToEvaluation && _previousWorkspace != null;
    final insets = MediaQuery.paddingOf(context);
    final protectedBottom = math.max(
      insets.bottom,
      MediaQuery.systemGestureInsetsOf(context).bottom,
    );
    final compactWidth =
        MediaQuery.sizeOf(context).width - insets.horizontal < 300;
    final pagerBottom = compactWidth ? 80.0 : 16.0;
    final pagerSide = compactWidth ? 16.0 : 76.0;
    final colors = Theme.of(context).colorScheme;
    return FutureBuilder<AppResult<List<ConfigEntity>>>(
      future: _load,
      builder: (context, snapshot) {
        final loading = snapshot.connectionState != ConnectionState.done;
        final result = snapshot.data;
        final loaded = !loading && result is AppSuccess<List<ConfigEntity>>;
        final workspaces = configs.configs;
        final current = configs.selectedConfig;
        final hasPager = loaded && workspaces.length > 1;
        final focusedIndex = math.max(
          0,
          workspaces.indexWhere(
            (item) => item.filename == (_focusedKey ?? current?.filename),
          ),
        );
        final selector = Scaffold(
          floatingActionButton: loaded
              ? FloatingActionButton(
                  onPressed: _busy ? null : _saveName,
                  tooltip: 'Nueva configuración',
                  backgroundColor: colors.primary,
                  foregroundColor: colors.onPrimary,
                  child: const Icon(Icons.add),
                )
              : null,
          body: SafeArea(
            minimum: EdgeInsets.symmetric(
              vertical: math.max(insets.top, protectedBottom),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                VisionContent(
                  maxWidth: double.infinity,
                  centerWhenNarrow: true,
                  padding: EdgeInsets.symmetric(
                    vertical: hasPager
                        ? pagerBottom + kMinInteractiveDimension + 8
                        : (canExit || loaded ? 72 : 24),
                  ),
                  child: Column(
                    spacing: 16,
                    children: [
                      if (loading)
                        IsselShimmer(width: 300, height: 180)
                      else if (!loaded)
                        _status(
                          result is AppError<List<ConfigEntity>>
                              ? result.failure.message
                              : 'Error al cargar configuraciones',
                        )
                      else if (workspaces.isEmpty)
                        _status('No hay configuraciones disponibles.')
                      else
                        _configurationCarousel(
                          workspaces,
                          current,
                          focusedIndex,
                        ),
                      if (!loading && !loaded)
                        IsselButton(
                          text: 'Reintentar',
                          width: 156,
                          height: 48,
                          onTap: _reload,
                        ),
                    ],
                  ),
                ),
                if (canGoBack)
                  PositionedDirectional(
                    top: 8,
                    start: 12,
                    child: IconButton(
                      tooltip: 'Regresar',
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back),
                    ),
                  ),
                if (canExit)
                  PositionedDirectional(
                    top: 8,
                    end: 12,
                    child: IconButton(
                      tooltip: 'Salir',
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.exit_to_app),
                    ),
                  ),
                if (hasPager)
                  PositionedDirectional(
                    start: pagerSide,
                    end: pagerSide,
                    bottom: pagerBottom,
                    child: _pagination(workspaces, focusedIndex),
                  ),
              ],
            ),
          ),
        );
        return PopScope(
          canPop: !_selecting && hasValidDestination,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ExcludeFocus(
                excluding: _selecting,
                child: ExcludeSemantics(excluding: _selecting, child: selector),
              ),
              if (_selecting) ...[
                ModalBarrier(
                  color: DialogTheme.of(context).barrierColor ?? Colors.black54,
                  dismissible: false,
                ),
                const RetryProgressDialog(
                  title: 'Seleccionando workspace…',
                  imageAsset: AppAssets.db,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _status(String message) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Semantics(
      liveRegion: true,
      child: Text(message, textAlign: TextAlign.center),
    ),
  );

  Widget _configurationCarousel(
    List<ConfigEntity> configs,
    ConfigEntity? current,
    int focusedIndex,
  ) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final compact = MediaQuery.sizeOf(context).height < 440;
    final textScale = MediaQuery.textScalerOf(context).scale(18) / 18;
    final height = (compact ? 212.0 : 252.0) + (textScale - 1).clamp(0, 3) * 56;
    final scrollBehavior = ScrollConfiguration.of(context);

    return ScrollConfiguration(
      behavior: scrollBehavior.copyWith(
        dragDevices: {...scrollBehavior.dragDevices, PointerDeviceKind.mouse},
      ),
      child: AbsorbPointer(
        absorbing: _busy,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final preferredFraction = math.min(
              0.82,
              460 / constraints.maxWidth,
            );
            final viewportFraction = configs.length > 1
                ? math.max(1 / 3, preferredFraction)
                : preferredFraction;
            return IsselCarousel(
              key: ValueKey((configs, viewportFraction, _carouselRevision)),
              height: height,
              viewportFraction: viewportFraction,
              unselectedScale: 0.90,
              scaleAnimationDuration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 250),
              stepAnimationDuration: Duration(
                milliseconds: reduceMotion ? 1 : 220,
              ),
              borderRadius: BorderRadius.circular(24),
              itemCount: configs.length,
              initialIndex: focusedIndex,
              onChanged: (index) =>
                  setState(() => _focusedKey = configs[index].filename),
              onTap: _busy ? null : (index) => _select(configs[index]),
              itemBuilder: (_, index, _) {
                final config = configs[index];
                return _configurationCard(
                  config,
                  isCurrent:
                      widget.returnToEvaluation &&
                      current?.filename == config.filename,
                  compact: compact,
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _pagination(List<ConfigEntity> configs, int focusedIndex) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        tooltip: 'Configuración anterior',
        onPressed: _busy
            ? null
            : () => _showWorkspace(configs, focusedIndex - 1),
        icon: const Icon(Icons.chevron_left),
      ),
      Flexible(
        child: Text(
          '${focusedIndex + 1} de ${configs.length}',
          textAlign: TextAlign.center,
        ),
      ),
      IconButton(
        tooltip: 'Configuración siguiente',
        onPressed: _busy
            ? null
            : () => _showWorkspace(configs, focusedIndex + 1),
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );

  Widget _configurationCard(
    ConfigEntity config, {
    required bool isCurrent,
    required bool compact,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: _busy ? null : () => _openWorkspaceActions(config),
      child: Ink(
        color: colors.surface,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 8,
            children: [
              Flexible(
                child: Image.asset(
                  AppAssets.db,
                  height: compact ? 72 : 100,
                  fit: BoxFit.contain,
                  cacheWidth: 300,
                  excludeFromSemantics: true,
                ),
              ),
              Tooltip(
                message: config.dpName,
                triggerMode: TooltipTriggerMode.manual,
                child: Text(
                  config.dpName,
                  style: theme.textTheme.titleLarge,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              if (isCurrent)
                Text(
                  'Actual',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.primary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showWorkspace(List<ConfigEntity> configs, int index) {
    setState(() {
      _focusedKey = configs[index % configs.length].filename;
      _carouselRevision++;
    });
  }

  void _reload() {
    final load = context.read<ConfigController>().loadDatabases();
    setState(() {
      _load = load;
    });
  }

  Future<void> _select(ConfigEntity config) => _run(
    (controller) => controller.selectCurrentDatabase(config),
    (selected) {
      if (widget.returnToEvaluation &&
          selected.filename == _previousWorkspace) {
        Navigator.of(context).pop();
        return;
      }
      locator<NavigationService>().pushAndRemoveUntil(
        EvalView.forWorkspace(selected),
        VisionDestination.evaluation,
      );
    },
    showSelectionProgress: true,
  );

  Future<void> _openWorkspaceActions(ConfigEntity config) async {
    if (_busy || ModalRoute.of(context)?.isCurrent != true) return;
    final action = await showDialog<WorkspaceAction>(
      context: context,
      builder: (_) => WorkspaceActionsDialog(name: config.dpName),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case WorkspaceAction.rename:
        await _saveName(config: config);
      case WorkspaceAction.delete:
        await _delete(config);
    }
  }

  Future<void> _delete(ConfigEntity config) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteDBDialog(name: config.dpName),
    );
    if (confirmed != true || !mounted) return;
    final controller = context.read<ConfigController>();
    final index = controller.configs.indexWhere(
      (item) => item.filename == config.filename,
    );
    await _run((controller) => controller.deleteDatabase(config), (_) {
      final remaining = controller.configs;
      _focusedKey = remaining.isEmpty
          ? null
          : remaining[index.clamp(0, remaining.length - 1)].filename;
      locator<ToastService>().success('Configuración eliminada');
    });
  }

  Future<void> _saveName({ConfigEntity? config}) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => WorkspaceNameDialog(currentName: config?.dpName),
    );
    if (name == null || !mounted || name == config?.dpName) return;
    await _run(
      (controller) => config == null
          ? controller.createDatabase(name)
          : controller.renameDatabase(config, name),
      (saved) {
        _focusedKey = saved.filename;
        locator<ToastService>().success(
          config == null ? 'Configuración creada' : 'Nombre actualizado',
        );
      },
    );
  }

  Future<void> _run<T>(
    Future<AppResult<T>> Function(ConfigController) action,
    void Function(T) onSuccess, {
    bool showSelectionProgress = false,
  }) async {
    if (_busy) return;
    final controller = context.read<ConfigController>();
    setState(() {
      _busy = true;
      _selecting = showSelectionProgress;
    });
    try {
      final result = await action(controller);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      result.fold(
        onSuccess: onSuccess,
        onError: (failure) {
          locator<ToastService>().error(failure.message);
        },
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _selecting = false;
        });
      }
    }
  }
}
