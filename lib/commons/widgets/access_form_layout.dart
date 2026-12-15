import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';

import '../../core/app/consts.dart';
import '../../core/app/vision_platform.dart';
import 'vision_content.dart';

class AccessFormLayout extends StatelessWidget {
  const AccessFormLayout({
    super.key,
    required this.title,
    required this.child,
    this.description,
  });

  final String title;
  final String? description;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: !usesVisionDesktopShell && Navigator.canPop(context)
          ? AppBar()
          : null,
      body: SafeArea(
        bottom: false,
        child: VisionContent(
          centerWhenWide: true,
          maxWidth: 420,
          child: VisionSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 20,
              children: [
                Row(
                  spacing: 12,
                  children: [
                    IsselAssetContainer(
                      asset: AppAssets.logo,
                      width: 44,
                      height: 44,
                      color: theme.colorScheme.surfaceContainer,
                    ),
                    Expanded(
                      child: Text(
                        'Visión industrial',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    Text(title, style: theme.textTheme.headlineSmall),
                    if (description != null)
                      Text(description!, style: theme.textTheme.bodyMedium),
                  ],
                ),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String? requiredField(String? value) =>
    value == null || value.trim().isEmpty ? 'Campo requerido' : null;
