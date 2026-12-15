import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';

class VisionContent extends StatelessWidget {
  const VisionContent({
    super.key,
    required this.child,
    this.maxWidth = 1180,
    this.centerWhenWide = false,
    this.centerWhenNarrow = false,
    this.padding,
  });

  final Widget child;
  final double maxWidth;
  final bool centerWhenWide;
  final bool centerWhenNarrow;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final desktopScaffold = context
        .findAncestorWidgetOfExactType<IsselDesktopScaffold>();
    final centerOffset = desktopScaffold != null && !desktopScaffold.edgeToEdge
        ? -desktopScaffold.config.captionHeight / 2
        : 0.0;

    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 600;
          final scrollPadding = padding ?? EdgeInsets.all(wide ? 24 : 16);
          final content = ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: SizedBox(width: double.infinity, child: child),
          );
          final shouldCenter = (centerWhenWide && wide) || centerWhenNarrow;
          return SingleChildScrollView(
            padding: scrollPadding,
            child: shouldCenter
                ? ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: math.max(
                        0,
                        constraints.maxHeight - scrollPadding.vertical,
                      ),
                    ),
                    child: Center(
                      child: Transform.translate(
                        offset: Offset(0, centerOffset),
                        child: content,
                      ),
                    ),
                  )
                : Align(alignment: Alignment.topCenter, child: content),
          );
        },
      ),
    );
  }
}

class VisionSurface extends StatelessWidget {
  const VisionSurface({
    super.key,
    required this.child,
    this.nested = false,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final bool nested;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: nested ? colors.surfaceContainer : colors.surface,
      borderRadius: BorderRadius.circular(10),
      child: Padding(padding: padding, child: child),
    );
  }
}
