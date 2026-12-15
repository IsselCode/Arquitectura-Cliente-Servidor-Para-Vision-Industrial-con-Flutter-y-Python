import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';

import '../../../../commons/widgets/vision_content.dart';
import '../../../inspection_setup/domain/entities/inspection_feature.dart';
import '../../domain/traceability_repository.dart';
import '../controllers/traceability_controller.dart';

class TracePiecesPanel extends StatelessWidget {
  const TracePiecesPanel({super.key, required this.controller});

  final TraceabilityController controller;

  @override
  Widget build(BuildContext context) {
    final page = controller.page;
    return VisionSurface(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(
            'Piezas analizadas',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Expanded(child: _content(context)),
          if (page != null && (page.total > page.limit || page.offset > 0))
            Row(
              children: [
                Expanded(
                  child: Text(
                    page.items.isEmpty
                        ? '${page.total} piezas'
                        : '${page.offset + 1}–${page.offset + page.items.length} de ${page.total}',
                  ),
                ),
                IconButton(
                  tooltip: 'Página anterior',
                  onPressed: page.offset > 0
                      ? () => controller.changePage(-1)
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  tooltip: 'Página siguiente',
                  onPressed: page.offset + page.limit < page.total
                      ? () => controller.changePage(1)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context) {
    if (controller.loadingPage) {
      return Center(child: IsselCircularProgressIndicator());
    }
    if (controller.pageFailure case final failure?) {
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Text(failure.message),
            if (!const {
              'trace_day_not_found',
              'authentication_error',
              'authorization_error',
            }.contains(failure.code))
              IsselButton(
                text: 'Reintentar',
                height: 44,
                onTap: controller.canSelectDate ? controller.retry : null,
              ),
          ],
        ),
      );
    }
    final items = controller.page?.items;
    if (items == null) return const SizedBox.shrink();
    if (items.isEmpty) {
      return const Text('No hay inspecciones para estos filtros.');
    }
    final hasScrollbar = switch (Theme.of(context).platform) {
      TargetPlatform.linux ||
      TargetPlatform.macOS ||
      TargetPlatform.windows => true,
      _ => false,
    };
    final table = IsselTableWidget(
      header: _PieceTableHeader(
        padding: hasScrollbar
            ? _PieceTableScrollBehavior.gutter
            : EdgeInsets.zero,
      ),
      rows: [
        for (final item in items)
          _PieceTableRow(item, selected: item.id == controller.selected?.id),
      ],
      onTapRow: (index) => controller.openInspection(items[index]),
    );
    if (!hasScrollbar) return table;

    final gutter = _PieceTableScrollBehavior.gutter.resolve(
      Directionality.of(context),
    );
    // Center the rows by shifting the table half the width of the scrollbar gutter.
    return Transform.translate(
      offset: Offset((gutter.right - gutter.left) / 2, 0),
      child: ScrollConfiguration(
        behavior: const _PieceTableScrollBehavior(),
        child: table,
      ),
    );
  }
}

class _PieceTableScrollBehavior extends MaterialScrollBehavior {
  const _PieceTableScrollBehavior();

  static const gutter = EdgeInsetsDirectional.only(end: 14);

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => super.buildScrollbar(
    context,
    Padding(padding: gutter, child: child),
    details,
  );
}

class _PieceTableHeader extends IsselHeaderTable {
  const _PieceTableHeader({required this.padding})
    : super(titleHeaders: const ['Hora / código', 'Resultado']);

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: _PieceColumns(
      description: Text(titleHeaders[0]),
      result: Text(titleHeaders[1], textAlign: TextAlign.end),
    ),
  );
}

class _PieceTableRow extends IsselRowTable {
  _PieceTableRow(TraceInspection item, {required this.selected})
    : super(
        cells: [
          IsselPill(
            widget: Builder(
              builder: (context) {
                final colors = Theme.of(context).colorScheme;
                return DefaultTextStyle.merge(
                  style: TextStyle(
                    color: selected ? colors.onPrimary : colors.onSurface,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.time.split('.').first),
                      if (item.scan case final scan?) Text(scan),
                    ],
                  ),
                );
              },
            ),
            padding: EdgeInsets.zero,
            color: Colors.transparent,
            alignment: AlignmentDirectional.centerStart,
            height: null,
          ),
          IsselPill(text: _verdictLabel(item.verdict)),
        ],
      );

  final bool selected;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: _PieceColumns(
      selected: selected,
      description: cells[0],
      result: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: IntrinsicWidth(child: _ResultPill(cells[1].text!, height: 28)),
      ),
    ),
  );
}

class _PieceColumns extends StatelessWidget {
  const _PieceColumns({
    required this.description,
    required this.result,
    this.selected = false,
  });

  final Widget description;
  final Widget result;
  final bool selected;

  @override
  Widget build(BuildContext context) => _TraceRowSurface(
    selected: selected,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        spacing: 6,
        children: [
          Expanded(flex: 3, child: description),
          Expanded(flex: 2, child: result),
        ],
      ),
    ),
  );
}

class TraceImagePanel extends StatelessWidget {
  const TraceImagePanel({super.key, required this.controller});

  final TraceabilityController controller;

  @override
  Widget build(BuildContext context) {
    final detail = controller.detail;
    final selected = controller.selected;
    final focus = detail?.inspection ?? selected;
    final Widget content;
    if (selected == null) {
      content = const Text('Selecciona una pieza para ver su imagen.');
    } else if (controller.detailError case final error?) {
      content = Text(error);
    } else if (detail == null || controller.loadingImage) {
      content = IsselCircularProgressIndicator();
    } else if (controller.image case final image?) {
      content = InteractiveViewer(
        key: ObjectKey(image),
        minScale: 1,
        maxScale: 5,
        trackpadScrollCausesScale: true,
        child: Image.memory(
          image,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.contain,
          semanticLabel: 'Imagen de trazabilidad',
          errorBuilder: (_, _, _) =>
              const Center(child: Text('Imagen no disponible')),
        ),
      );
    } else {
      content = Text(controller.imageError ?? 'Sin imagen registrada');
    }

    return VisionSurface(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (focus != null)
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    'Imagen · #${focus.id}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (detail?.elapsedMs case final elapsed?)
                  Flexible(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Tooltip(
                        message: 'Tiempo de inspección',
                        child: Text(
                          '${elapsed.toStringAsFixed(1)} ms',
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainer,
                child: Center(child: content),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class TraceToolsPanel extends StatelessWidget {
  const TraceToolsPanel({
    super.key,
    required this.controller,
    this.scrollable = false,
  });

  final TraceabilityController controller;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final detail = controller.detail;
    final tools = detail?.tools;
    final Widget content;
    if (tools != null && tools.isNotEmpty) {
      final table = IsselTableWidget(
        header: const _ToolTableHeader(),
        rows: [
          for (final tool in tools)
            _ToolTableRow(
              _toolName(tool.type),
              tool.percentage == null
                  ? '—'
                  : '${tool.percentage!.toStringAsFixed(2)} %',
              _toolStatus(tool.status),
            ),
        ],
        showHoverRow: false,
      );
      content = scrollable
          ? table
          : SizedBox(
              height: (65.0 + 61 * tools.length).clamp(130.0, 360.0),
              child: table,
            );
    } else if (detail != null) {
      content = const Text('Sin resultados por herramienta.');
    } else if (controller.detailError != null) {
      content = const Text('Resultados no disponibles.');
    } else if (controller.selected != null) {
      content = Center(child: IsselCircularProgressIndicator());
    } else {
      content = const SizedBox.shrink();
    }
    return VisionSurface(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(
            'Resultados por herramienta',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (scrollable) Expanded(child: content) else content,
        ],
      ),
    );
  }

  String _toolName(String type) =>
      InspectionToolType.values
          .where((tool) => tool.apiValue == type)
          .firstOrNull
          ?.label ??
      type;

  String _toolStatus(String status) => switch (status) {
    'passed' => 'OK',
    'failed' => 'NG',
    'skipped' => 'Omitida',
    'error' => 'Error',
    'info' || 'informational' => 'Info',
    _ => status,
  };
}

class _ToolTableHeader extends IsselHeaderTable {
  const _ToolTableHeader()
    : super(titleHeaders: const ['Herramienta', '%', 'Resultado']);

  @override
  Widget build(BuildContext context) => _ToolColumns(
    type: Text(titleHeaders[0]),
    percentage: Text(titleHeaders[1], semanticsLabel: 'Porcentaje'),
    result: Text(titleHeaders[2]),
    heading: true,
  );
}

class _ToolTableRow extends IsselRowTable {
  _ToolTableRow(String type, String percentage, String status)
    : super(
        cells: [
          IsselPill(text: type),
          IsselPill(text: percentage),
          IsselPill(text: status),
        ],
      );

  @override
  Widget build(BuildContext context) => _ToolColumns(
    type: Text(cells[0].text!),
    percentage: Text(cells[1].text!),
    result: _ResultPill(cells[2].text!, height: 28),
  );
}

class _ToolColumns extends StatelessWidget {
  const _ToolColumns({
    required this.type,
    required this.percentage,
    required this.result,
    this.heading = false,
  });

  final Widget type;
  final Widget percentage;
  final Widget result;
  final bool heading;

  @override
  Widget build(BuildContext context) => _TraceRowSurface(
    child: Container(
      alignment: AlignmentDirectional.centerStart,
      constraints: BoxConstraints(minHeight: heading ? 40 : 56),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: DefaultTextStyle.merge(
        style: heading ? Theme.of(context).textTheme.labelLarge : null,
        child: Row(
          spacing: 6,
          children: [
            Expanded(flex: 3, child: type),
            Expanded(flex: 2, child: percentage),
            Expanded(
              flex: 2,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: result,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _TraceRowSurface extends StatelessWidget {
  const _TraceRowSurface({required this.child, this.selected = false});

  final Widget child;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: selected ? colors.primary : colors.surfaceContainer,
      borderRadius: BorderRadius.circular(10),
      child: child,
    );
  }
}

class _ResultPill extends StatelessWidget {
  const _ResultPill(this.label, {this.height});

  final String label;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IsselPill(
      text: label,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      color: colors.surface,
      textColor: switch (label) {
        'OK' => colors.primary,
        'NG' || 'Error' => colors.error,
        _ => colors.onSurface,
      },
    );
  }
}

String _verdictLabel(TraceVerdict verdict) => switch (verdict) {
  TraceVerdict.ok => 'OK',
  TraceVerdict.ng => 'NG',
  TraceVerdict.error => 'Error',
};
