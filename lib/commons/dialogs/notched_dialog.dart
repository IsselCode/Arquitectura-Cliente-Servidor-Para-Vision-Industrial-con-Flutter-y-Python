import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';

class NotchedDialog extends StatelessWidget {
  const NotchedDialog({super.key, required this.badge, required this.child});

  final Widget badge;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final desktopScaffold = context
        .findAncestorWidgetOfExactType<IsselDesktopScaffold>();
    final centerOffset = desktopScaffold != null && !desktopScaffold.edgeToEdge
        ? -desktopScaffold.config.captionHeight / 2
        : 0.0;

    return Transform.translate(
      offset: Offset(0, centerOffset),
      child: Dialog(
        backgroundColor: colors.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.none,
        child: SizedBox(
          width: 400,
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.passthrough,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 48),
                child: SingleChildScrollView(
                  primary: false,
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  child: child,
                ),
              ),
              Positioned(
                top: -30,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    width: 68,
                    height: 68,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      shape: BoxShape.circle,
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.surfaceContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Center(child: badge),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
