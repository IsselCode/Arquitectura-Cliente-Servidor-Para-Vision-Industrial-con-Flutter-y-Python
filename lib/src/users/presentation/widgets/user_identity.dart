import 'package:flutter/material.dart';

import '../../domain/entities/server_user.dart';

class UserIdentity extends StatelessWidget {
  const UserIdentity({
    super.key,
    required this.user,
    required this.style,
    this.maxLines,
  });

  final ServerUser user;
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final sameName = user.displayName == user.username;
    final name = TextSpan(
      text: user.displayName,
      children: [
        if (!sameName)
          TextSpan(
            text: ' · ${user.username}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.outline,
              fontWeight: FontWeight.normal,
            ),
          ),
      ],
    );
    final label = Text.rich(
      name,
      style: style,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
    return maxLines == null
        ? label
        : Tooltip(
            message: name.toPlainText(),
            excludeFromSemantics: true,
            child: label,
          );
  }
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.user, required this.radius});

  final ServerUser user;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final initial =
        user.displayName.trim().runes.firstOrNull ??
        user.username.runes.firstOrNull;
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: colors.surfaceContainer,
        foregroundColor: colors.primary,
        child: initial == null
            ? const Icon(Icons.person_outline, size: 16)
            : Text(String.fromCharCode(initial).toUpperCase()),
      ),
    );
  }
}
