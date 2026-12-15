import 'package:flutter/material.dart';

import 'vision_dialog.dart';

class RetryProgressDialog extends StatelessWidget {
  const RetryProgressDialog({super.key, required this.title, this.imageAsset});

  final String title;
  final String? imageAsset;

  @override
  Widget build(BuildContext context) {
    final asset = imageAsset;
    return Semantics(
      liveRegion: true,
      child: VisionDialog(
        title: title,
        badge: MediaQuery.disableAnimationsOf(context)
            ? const Icon(Icons.sync_rounded)
            : SizedBox.square(
                dimension: 36,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
        content: asset == null
            ? null
            : Center(
                child: Image.asset(
                  asset,
                  width: 112,
                  height: 112,
                  cacheWidth: 336,
                  excludeFromSemantics: true,
                ),
              ),
      ),
    );
  }
}
