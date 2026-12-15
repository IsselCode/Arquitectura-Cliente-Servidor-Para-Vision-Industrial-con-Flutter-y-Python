import 'package:flutter/material.dart';
import 'package:snap_layouts/snap_layouts.dart'
    show SnapLayoutsButton, snapLayouts;
import 'package:window_manager/window_manager.dart';

class VisionWindowControls extends StatefulWidget {
  const VisionWindowControls({super.key});

  @override
  State<VisionWindowControls> createState() => _VisionWindowControlsState();
}

class _VisionWindowControlsState extends State<VisionWindowControls>
    with WindowListener {
  final _maximizeKey = GlobalKey();
  bool _maximized = false;
  bool _receivedWindowEvent = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _readInitialState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _registerSnapArea());
  }

  Future<void> _readInitialState() async {
    final maximized = await windowManager.isMaximized();
    if (mounted && !_receivedWindowEvent) {
      setState(() => _maximized = maximized);
    }
  }

  Future<void> _registerSnapArea() async {
    final context = _maximizeKey.currentContext;
    if (context == null) return;
    final box = context.findRenderObject() as RenderBox;
    final position = box.localToGlobal(Offset.zero);
    final scale = MediaQuery.devicePixelRatioOf(context);
    // The platform's initial resize event can arrive before Flutter lays out the button.
    await snapLayouts.updateSnapLayoutsRect(
      left: (position.dx * scale).toInt(),
      top: (position.dy * scale).toInt(),
      right: ((position.dx + box.size.width) * scale).toInt(),
      bottom: ((position.dy + box.size.height) * scale).toInt(),
    );
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() => _updateMaximized(true);

  @override
  void onWindowUnmaximize() => _updateMaximized(false);

  void _updateMaximized(bool maximized) {
    _receivedWindowEvent = true;
    if (_maximized != maximized) setState(() => _maximized = maximized);
  }

  void _toggleMaximized() {
    if (_maximized) {
      windowManager.unmaximize();
    } else {
      windowManager.maximize();
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Row(
      key: ValueKey(brightness),
      mainAxisSize: MainAxisSize.min,
      children: [
        WindowCaptionButton.minimize(
          brightness: brightness,
          onPressed: windowManager.minimize,
        ),
        Semantics(
          key: _maximizeKey,
          button: true,
          label: _maximized ? 'Restaurar ventana' : 'Maximizar ventana',
          child: InkWell(
            onTap: _toggleMaximized,
            child: _maximized
                ? SnapLayoutsButton.unmaximize(
                    key: ValueKey(brightness),
                    brightness: brightness,
                    onPressed: _toggleMaximized,
                  )
                : SnapLayoutsButton.maximize(
                    key: ValueKey(brightness),
                    brightness: brightness,
                    onPressed: _toggleMaximized,
                  ),
          ),
        ),
        WindowCaptionButton.close(
          brightness: brightness,
          onPressed: windowManager.close,
        ),
      ],
    );
  }
}
