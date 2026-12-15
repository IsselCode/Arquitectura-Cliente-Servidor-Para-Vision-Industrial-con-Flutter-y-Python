import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';

import '../../domain/entities/server_user.dart';

class UserBadge extends StatelessWidget {
  UserBadge.role(UserRole role, {super.key, this.nested = false})
    : label = role.label,
      icon = switch (role) {
        UserRole.admin => Icons.admin_panel_settings_outlined,
        UserRole.technician => Icons.build_outlined,
        UserRole.quality => Icons.verified_outlined,
      },
      emphasized = true;

  const UserBadge.status(bool active, {super.key, this.nested = false})
    : label = active ? 'Activa' : 'Inactiva',
      icon = Icons.circle,
      emphasized = active;

  final String label;
  final IconData icon;
  final bool emphasized;
  final bool nested;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = emphasized ? colors.primary : colors.outline;
    return IntrinsicWidth(
      child: IsselPill(
        height: null,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        color: nested ? colors.surface : colors.surfaceContainer,
        widget: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            Icon(icon, size: icon == Icons.circle ? 8 : 15, color: foreground),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
