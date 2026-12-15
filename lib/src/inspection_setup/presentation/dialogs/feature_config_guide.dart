import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';

typedef FeatureConfigGuideStep = ({
  GlobalKey target,
  String title,
  String description,
});

class FeatureConfigGuide extends StatefulWidget {
  const FeatureConfigGuide({
    super.key,
    required this.steps,
    required this.onClose,
    required this.child,
  });

  final List<FeatureConfigGuideStep> steps;
  final VoidCallback onClose;
  final Widget child;

  @override
  State<FeatureConfigGuide> createState() => _FeatureConfigGuideState();
}

class _FeatureConfigGuideState extends State<FeatureConfigGuide> {
  final _host = GlobalKey();
  final _nextFocus = FocusNode();
  int _index = 0;
  int _measurement = 0;
  Size? _size;
  Rect? _highlight;
  bool _measured = false;

  bool get _active => widget.steps.isNotEmpty;
  bool get _last => _index == widget.steps.length - 1;

  @override
  void didUpdateWidget(covariant FeatureConfigGuide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.steps.isEmpty != widget.steps.isEmpty) {
      _index = 0;
      _size = null;
      _measurement++;
    }
  }

  @override
  void dispose() {
    _nextFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_active,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _active) widget.onClose();
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          if (_active && _size != size) {
            _size = size;
            _measure();
          }
          return Stack(
            key: _host,
            fit: StackFit.expand,
            children: [
              ExcludeFocus(excluding: _active, child: widget.child),
              if (_active)
                BlockSemantics(
                  child: CallbackShortcuts(
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.escape):
                          widget.onClose,
                    },
                    child: FocusScope(
                      autofocus: true,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const ModalBarrier(
                            dismissible: false,
                            color: Colors.transparent,
                          ),
                          IgnorePointer(
                            child: CustomPaint(
                              painter: _Spotlight(
                                _highlight,
                                colors.scrim.withValues(alpha: .72),
                                colors.primary,
                              ),
                            ),
                          ),
                          if (_measured)
                            CustomSingleChildLayout(
                              delegate: _GuideLayout(
                                _calloutArea(size, _highlight),
                              ),
                              child: _callout(context),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _callout(BuildContext context) {
    final theme = Theme.of(context);
    final step = widget.steps[_index];
    final textScaler = MediaQuery.textScalerOf(context);
    final actionHeight = math.max(44.0, textScaler.scale(24) + 12);
    final instructions = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(
          '${_index + 1} de ${widget.steps.length}',
          style: theme.textTheme.labelMedium,
        ),
        Text(step.title, style: theme.textTheme.titleMedium),
        Text(step.description, style: theme.textTheme.bodyMedium),
      ],
    );
    return Semantics(
      container: true,
      liveRegion: true,
      label: 'Tutorial. Paso ${_index + 1} de ${widget.steps.length}',
      child: Material(
        color: theme.colorScheme.surface,
        elevation: 12,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final needsTwoRows =
                  _index > 0 &&
                  (_last || constraints.maxWidth < textScaler.scale(264));
              final actionsHeight = needsTwoRows
                  ? 2 * actionHeight + 6
                  : actionHeight;
              final actions = _buildActions(
                context,
                height: actionHeight,
                needsTwoRows: needsTwoRows,
              );
              if (constraints.maxHeight < actionsHeight + 52) {
                return SingleChildScrollView(
                  key: ValueKey(_index),
                  primary: false,
                  child: Column(spacing: 8, children: [instructions, actions]),
                );
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      key: ValueKey(_index),
                      primary: false,
                      child: instructions,
                    ),
                  ),
                  actions,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildActions(
    BuildContext context, {
    required double height,
    required bool needsTwoRows,
  }) {
    final colors = Theme.of(context).colorScheme;
    final next = IsselButton(
      text: _last ? 'Entendido' : 'Siguiente',
      height: height,
      focusNode: _nextFocus,
      onTap: _last ? widget.onClose : () => _goTo(_index + 1),
    );
    final actions = Row(
      spacing: 6,
      children: [
        if (!_last)
          Expanded(
            child: IsselButton(
              text: 'Omitir',
              height: height,
              color: Colors.transparent,
              textColor: colors.onSurface,
              onTap: widget.onClose,
            ),
          ),
        if (_index > 0)
          Expanded(
            child: IsselButton(
              text: 'Anterior',
              height: height,
              color: Colors.transparent,
              textColor: colors.onSurface,
              onTap: () => _goTo(_index - 1),
            ),
          ),
        if (!needsTwoRows) Expanded(child: next),
      ],
    );
    return FilledButtonTheme(
      data: const FilledButtonThemeData(
        style: ButtonStyle(
          padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 8)),
        ),
      ),
      child: needsTwoRows
          ? Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [next, actions],
            )
          : actions,
    );
  }

  void _goTo(int index) {
    setState(() {
      _index = index;
      _measure();
    });
  }

  void _measure() {
    final measurement = ++_measurement;
    _measured = false;
    _highlight = null;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || measurement != _measurement || !_active) return;
      final targetContext = widget.steps[_index].target.currentContext;
      if (targetContext != null) {
        await Scrollable.ensureVisible(targetContext, alignment: .5);
        await WidgetsBinding.instance.endOfFrame;
      }
      if (!mounted || measurement != _measurement || !_active) return;
      final host = _host.currentContext?.findRenderObject() as RenderBox?;
      final target = targetContext?.findRenderObject() as RenderBox?;
      setState(() {
        if (host != null && target != null && target.attached) {
          final origin = host.globalToLocal(target.localToGlobal(Offset.zero));
          _highlight = (origin & target.size)
              .inflate(4)
              .intersect(Offset.zero & host.size);
        }
        _measured = true;
      });
      _nextFocus.requestFocus();
    });
  }
}

Rect _calloutArea(Size size, Rect? target) {
  final bounds = (Offset.zero & size).deflate(12);
  if (target == null || target.isEmpty) return bounds;
  const gap = 12.0;
  if (bounds.right - target.right >= 300 + gap) {
    return Rect.fromLTRB(
      target.right + gap,
      bounds.top,
      bounds.right,
      bounds.bottom,
    );
  }
  if (target.left - bounds.left >= 300 + gap) {
    return Rect.fromLTRB(
      bounds.left,
      bounds.top,
      target.left - gap,
      bounds.bottom,
    );
  }
  final above = target.top - bounds.top;
  final below = bounds.bottom - target.bottom;
  if (math.max(above, below) <= gap) return bounds;
  return above > below
      ? Rect.fromLTRB(bounds.left, bounds.top, bounds.right, target.top - gap)
      : Rect.fromLTRB(
          bounds.left,
          target.bottom + gap,
          bounds.right,
          bounds.bottom,
        );
}

class _GuideLayout extends SingleChildLayoutDelegate {
  const _GuideLayout(this.area);

  final Rect area;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final width = area.width.clamp(0.0, 320.0);
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: math.max(0, area.height),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      area.center - Offset(childSize.width / 2, childSize.height / 2);

  @override
  bool shouldRelayout(_GuideLayout oldDelegate) => area != oldDelegate.area;
}

class _Spotlight extends CustomPainter {
  const _Spotlight(this.highlight, this.scrim, this.border);

  final Rect? highlight;
  final Color scrim;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final shade = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    final rect = highlight;
    if (rect == null || rect.isEmpty) {
      canvas.drawPath(shade, Paint()..color = scrim);
      return;
    }
    final hole = RRect.fromRectAndRadius(rect, const Radius.circular(10));
    shade.addRRect(hole);
    canvas.drawPath(shade, Paint()..color = scrim);
    canvas.drawRRect(
      hole,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_Spotlight oldDelegate) =>
      highlight != oldDelegate.highlight ||
      scrim != oldDelegate.scrim ||
      border != oldDelegate.border;
}
