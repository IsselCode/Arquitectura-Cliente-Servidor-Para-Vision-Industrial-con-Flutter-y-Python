import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:provider/provider.dart';

import '../../../../commons/widgets/vision_content.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/server_api.dart';
import '../../../workspace/presentation/widgets/workspace_scaffold.dart';
import '../../domain/traceability_repository.dart';
import '../controllers/traceability_controller.dart';
import '../dialogs/trace_date_dialog.dart';
import '../widgets/traceability_panels.dart';

class TraceabilityView extends StatefulWidget {
  const TraceabilityView({
    super.key,
    required this.workspaceKey,
    required this.repository,
  });

  final String workspaceKey;
  final TraceabilityRepository repository;

  @override
  State<TraceabilityView> createState() => _TraceabilityViewState();
}

class _TraceabilityViewState extends State<TraceabilityView> {
  final _scan = TextEditingController();
  TraceVerdict? _verdict;
  late final _controller = TraceabilityController(
    widget.repository,
    widget.workspaceKey,
    serverUnavailable: context.read<ServerApi?>()?.unavailable,
    canResume: () => mounted && ModalRoute.of(context)?.isActive != false,
  );

  @override
  void dispose() {
    _controller.dispose();
    _scan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inlineMenu =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return WorkspaceScaffold(
      destination: VisionDestination.traceability,
      showAppBar: !inlineMenu,
      body: SafeArea(
        top: inlineMenu,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ListenableBuilder(
            listenable: _controller,
            builder: (context, _) => LayoutBuilder(
              builder: (context, constraints) {
                final toolbar = _toolbar(inlineMenu);
                final pieces = TracePiecesPanel(controller: _controller);
                final image = TraceImagePanel(controller: _controller);
                final threeColumns =
                    constraints.maxWidth >= 840 && constraints.maxHeight >= 340;
                if (threeColumns) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      toolbar,
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 12,
                          children: [
                            SizedBox(
                              width: (constraints.maxWidth * .25).clamp(
                                216.0,
                                320.0,
                              ),
                              child: pieces,
                            ),
                            Expanded(child: image),
                            SizedBox(
                              width: (constraints.maxWidth * .29).clamp(
                                254.0,
                                400.0,
                              ),
                              child: TraceToolsPanel(
                                controller: _controller,
                                scrollable: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }
                final panels = [
                  SizedBox(height: 280, child: pieces),
                  AspectRatio(aspectRatio: 4 / 3, child: image),
                  TraceToolsPanel(controller: _controller),
                ];
                return constraints.maxHeight < 340
                    ? SingleChildScrollView(
                        child: _column([toolbar, ...panels]),
                      )
                    : _column([
                        toolbar,
                        Expanded(
                          child: SingleChildScrollView(child: _column(panels)),
                        ),
                      ]);
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _column(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: children,
  );

  Widget _toolbar(bool inlineMenu) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final date = _controller.date;
    final dateLabel = date == null
        ? 'Seleccionar fecha'
        : date.toIso8601String().split('T').first;
    final filterLabel = TextPainter(
      text: TextSpan(
        text: 'Filtrar',
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final filterWidth = math.max(112.0, filterLabel.width.ceilToDouble() + 48);
    filterLabel.dispose();
    final leading = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const DrawerButton(),
        Text(
          VisionDestination.traceability.label,
          style: theme.textTheme.titleMedium,
        ),
      ],
    );
    final filters = Wrap(
      alignment: WrapAlignment.end,
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 174,
          child: Tooltip(
            message: 'Seleccionar fecha',
            child: IsselPill(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              color: colors.surfaceContainer,
              onTap: _controller.canSelectDate ? _chooseDate : null,
              widget: Row(
                spacing: 8,
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: colors.outline,
                  ),
                  Expanded(
                    child: Text(dateLabel, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(
          width: 144,
          child: IsselDropdown<TraceVerdict>(
            value: _verdict,
            height: 48,
            color: colors.surfaceContainer,
            hintText: 'Estado',
            items: [
              const DropdownMenuItem(child: Text('Todos')),
              for (final verdict in TraceVerdict.values)
                DropdownMenuItem(
                  value: verdict,
                  child: Text(switch (verdict) {
                    TraceVerdict.ok => 'OK',
                    TraceVerdict.ng => 'NG',
                    TraceVerdict.error => 'Error',
                  }),
                ),
            ],
            onChanged: _controller.canFilter
                ? (value) => setState(() => _verdict = value)
                : null,
          ),
        ),
        SizedBox(
          width: 216,
          child: IsselTextFormField(
            controller: _scan,
            height: 48,
            hintText: 'Código escaneado',
            fillColor: colors.surfaceContainer,
            prefixIcon: Icons.qr_code,
            readOnly: !_controller.canFilter,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _applyFilters(),
          ),
        ),
        IsselButton(
          text: 'Filtrar',
          width: filterWidth,
          height: 48,
          onTap: _controller.canFilter ? _applyFilters : null,
        ),
      ],
    );
    return VisionSurface(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: inlineMenu
          ? LayoutBuilder(
              builder: (context, constraints) => constraints.maxWidth >= 880
                  ? Row(
                      spacing: 12,
                      children: [
                        leading,
                        Expanded(child: filters),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [leading, filters],
                    ),
            )
          : filters,
    );
  }

  Future<void> _chooseDate() async {
    final chosen = await showDialog<DateTime>(
      context: context,
      builder: (context) => Localizations.override(
        context: context,
        locale: const Locale('es', 'MX'),
        delegates: GlobalMaterialLocalizations.delegates,
        child: TraceDateDialog(
          initialDate: _controller.date ?? DateUtils.dateOnly(DateTime.now()),
        ),
      ),
    );
    if (mounted && chosen != null) await _controller.selectDate(chosen);
  }

  void _applyFilters() {
    if (!_controller.canFilter) return;
    FocusScope.of(context).unfocus();
    _controller.applyFilters((
      verdict: _verdict,
      scan: _scan.text.isEmpty ? null : _scan.text,
    ));
  }
}
