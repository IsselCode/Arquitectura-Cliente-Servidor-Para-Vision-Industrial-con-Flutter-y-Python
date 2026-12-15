import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';

class UsersToolbar extends StatefulWidget {
  const UsersToolbar({
    super.key,
    required this.query,
    required this.searchEnabled,
    required this.controlHeight,
    required this.onSearch,
    required this.action,
    this.leading,
  });

  final String query;
  final bool searchEnabled;
  final double controlHeight;
  final ValueChanged<String> onSearch;
  final Widget action;
  final Widget? leading;

  @override
  State<UsersToolbar> createState() => _UsersToolbarState();
}

class _UsersToolbarState extends State<UsersToolbar> {
  late final _search = TextEditingController(text: widget.query);
  String? _error;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    final buttonWidth = math.max(184.0, scaler.scale(122) + 62);
    final search = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Expanded(
                child: IsselTextFormField(
                  controller: _search,
                  hintText: 'Nombre o usuario',
                  height: widget.controlHeight,
                  fillColor: Colors.transparent,
                  readOnly: !widget.searchEnabled,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  onSubmitted: (_) => _submit(),
                ),
              ),
              ValueListenableBuilder(
                valueListenable: _search,
                builder: (context, value, _) =>
                    value.text.isNotEmpty || widget.query.isNotEmpty
                    ? IconButton(
                        tooltip: 'Limpiar búsqueda',
                        onPressed: widget.searchEnabled ? _clear : null,
                        icon: const Icon(Icons.close),
                      )
                    : const SizedBox.shrink(),
              ),
              IconButton(
                tooltip: 'Buscar',
                onPressed: widget.searchEnabled ? _submit : null,
                icon: const Icon(Icons.search),
              ),
            ],
          ),
        ),
        if (_error case final error?)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ),
          ),
      ],
    );

    final searchControls = widget.leading == null
        ? search
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              widget.leading!,
              Expanded(child: search),
            ],
          );

    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontal =
            constraints.maxWidth >=
            buttonWidth + (widget.leading == null ? 280 : 330);
        final action = SizedBox(
          width: horizontal ? buttonWidth : double.infinity,
          child: widget.action,
        );
        return horizontal
            ? Row(
                spacing: 12,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: searchControls),
                  action,
                ],
              )
            : Column(spacing: 8, children: [searchControls, action]);
      },
    );
  }

  void _submit() {
    if (!widget.searchEnabled) return;
    final name = _search.text.trim();
    if (name.runes.length > 100) {
      setState(() => _error = 'Escribe hasta 100 caracteres.');
      return;
    }
    FocusScope.of(context).unfocus();
    widget.onSearch(name);
  }

  void _clear() {
    _search.clear();
    _submit();
  }
}
