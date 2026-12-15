import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';

import '../../domain/entities/server_user.dart';
import 'user_badge.dart';
import 'user_identity.dart';

class UserDetailsPanel extends StatelessWidget {
  const UserDetailsPanel({
    super.key,
    required this.details,
    required this.onClose,
  });

  final UserDetails? details;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return IsselPill(
      height: null,
      color: colors.surface,
      padding: EdgeInsets.zero,
      widget: CustomScrollView(
        primary: false,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Detalle del usuario',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (details != null)
                    IconButton(
                      tooltip: 'Cerrar detalle',
                      onPressed: onClose,
                      icon: const Icon(Icons.close),
                    ),
                ],
              ),
            ),
          ),
          if (details case final content?)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
              sliver: SliverToBoxAdapter(child: content),
            )
          else
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Center(
                  child: Text(
                    'Selecciona un usuario para ver sus datos.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.outline,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class UserDetails extends StatelessWidget {
  const UserDetails({
    super.key,
    required this.user,
    required this.showIdentity,
    required this.isOwnAccount,
    required this.busy,
    required this.onEdit,
    required this.onDelete,
  });

  final ServerUser user;
  final bool showIdentity;
  final bool isOwnAccount;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final metadataStyle = theme.textTheme.bodySmall?.copyWith(
      color: colors.outline,
    );
    final date = user.createdAt.toLocal();
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        if (showIdentity)
          Column(
            spacing: 8,
            children: [
              UserAvatar(user: user, radius: 28),
              Semantics(
                header: true,
                child: Text(
                  user.displayName,
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
              Text(
                user.username,
                style: metadataStyle,
                textAlign: TextAlign.center,
              ),
              if (isOwnAccount) Text('Tu cuenta', style: metadataStyle),
            ],
          ),
        if (showIdentity)
          Divider(height: 1, color: colors.outline.withValues(alpha: .18)),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: showIdentity ? 14 : 10,
          children: [
            if (showIdentity) ...[
              _UserDetailLine(
                icon: Icons.person_outline,
                label: 'Rol',
                value: UserBadge.role(user.role),
              ),
              _UserDetailLine(
                icon: Icons.toggle_on_outlined,
                label: 'Estado',
                value: UserBadge.status(user.isActive),
              ),
            ],
            if (!showIdentity && isOwnAccount)
              Text('Tu cuenta', style: metadataStyle),
            _UserDetailLine(
              icon: Icons.calendar_today_outlined,
              label: 'Fecha de alta',
              value: Text('$day/$month/${date.year}'),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: showIdentity ? 8 : 6,
          children: [
            IsselButton(
              text: 'Editar usuario',
              height: 48,
              onTap: busy ? null : onEdit,
            ),
            if (!isOwnAccount)
              TextButton.icon(
                icon: const Icon(Icons.delete_outline),
                label: Text(busy ? 'Eliminando…' : 'Eliminar usuario'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  foregroundColor: colors.error,
                ),
                onPressed: busy ? null : onDelete,
              ),
          ],
        ),
      ],
    );
  }
}

class _UserDetailLine extends StatelessWidget {
  const _UserDetailLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      spacing: 8,
      children: [
        Icon(icon, size: 18, color: colors.outline),
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.outline),
          ),
        ),
        Flexible(
          child: Align(alignment: AlignmentDirectional.centerEnd, child: value),
        ),
      ],
    );
  }
}
