import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';

import '../../domain/entities/server_user.dart';
import '../controllers/users_controller.dart';
import 'user_badge.dart';
import 'user_details.dart';
import 'user_identity.dart';

class UsersDirectory extends StatelessWidget {
  const UsersDirectory({
    super.key,
    required this.controller,
    required this.inlineDetails,
    required this.toolbar,
    required this.onEdit,
    required this.onDelete,
  });

  final UsersController controller;
  final bool inlineDetails;
  final Widget? toolbar;
  final ValueChanged<ServerUser> onEdit;
  final ValueChanged<ServerUser> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final users = controller.users;
    return LayoutBuilder(
      builder: (context, constraints) {
        final table =
            constraints.maxWidth >= 570 &&
            MediaQuery.textScalerOf(context).scale(14) < 22;
        final wide = constraints.maxWidth >= 570;
        final inset = wide ? 8.0 : 6.0;
        final verticalInset = wide ? 12.0 : 8.0;
        return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: colors.outline.withValues(alpha: .18)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: IsselPill(
              height: null,
              padding: EdgeInsets.zero,
              color: colors.surface,
              widget: CustomScrollView(
                slivers: [
                  if (toolbar case final child?)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        inset,
                        verticalInset,
                        inset,
                        8,
                      ),
                      sliver: SliverToBoxAdapter(child: child),
                    ),
                  if (users.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Align(
                          alignment: constraints.maxWidth >= 600
                              ? Alignment.center
                              : Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 360),
                            child: _buildStatus(),
                          ),
                        ),
                      ),
                    )
                  else ...[
                    if (table)
                      PinnedHeaderSliver(
                        child: ColoredBox(
                          color: colors.surfaceContainer,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: inset + 12,
                              vertical: 12,
                            ),
                            child: DefaultTextStyle.merge(
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              child: const _UsersColumns(
                                username: Text('Usuario'),
                                name: Text('Nombre'),
                                role: Text('Rol'),
                                status: Text('Estado'),
                              ),
                            ),
                          ),
                        ),
                      ),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        inset,
                        table ? 4 : 0,
                        inset,
                        verticalInset,
                      ),
                      sliver: SliverList.separated(
                        itemCount: users.length,
                        separatorBuilder: (_, _) => table
                            ? Divider(
                                height: 1,
                                color: colors.outline.withValues(alpha: .16),
                              )
                            : const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final user = users[index];
                          final selected = controller.selectedUid == user.uid;
                          return _UserRow(
                            key: ValueKey(user.uid),
                            user: user,
                            table: table,
                            selected: selected,
                            onTap: controller.isSaving
                                ? null
                                : () => controller.selectUser(user),
                            details: selected && inlineDetails
                                ? UserDetails(
                                    user: user,
                                    showIdentity: false,
                                    isOwnAccount: controller.isOwnAccount(user),
                                    busy: controller.isSaving,
                                    onEdit: () => onEdit(user),
                                    onDelete: () => onDelete(user),
                                  )
                                : null,
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatus() {
    if (controller.isLoading) {
      return Semantics(
        label: 'Cargando usuarios',
        liveRegion: true,
        child: IsselCircularProgressIndicator(),
      );
    }
    if (controller.listFailure case final failure?) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text(failure.message, textAlign: TextAlign.center),
          if (!controller.isAccessDenied)
            IsselButton(
              text: 'Reintentar',
              height: 48,
              width: 144,
              onTap: () => controller.load(),
            ),
        ],
      );
    }
    return Text(
      controller.query.isEmpty
          ? 'No hay usuarios registrados.'
          : 'No hay coincidencias para «${controller.query}».',
      textAlign: TextAlign.center,
    );
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow({
    super.key,
    required this.user,
    required this.table,
    required this.selected,
    required this.onTap,
    required this.details,
  });

  final ServerUser user;
  final bool table;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? details;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final identity = UserIdentity(
      user: user,
      maxLines: 1,
      style: theme.textTheme.titleSmall?.copyWith(
        color: selected ? colors.primary : colors.onSurface,
      ),
    );
    final status = UserBadge.status(user.isActive, nested: !table);
    final role = UserBadge.role(user.role, nested: !table);
    final chevron = Icon(
      details != null ? Icons.expand_less : Icons.chevron_right,
      size: 20,
      color: selected ? colors.primary : colors.outline,
    );

    final baseColor = table ? colors.surface : colors.surfaceContainer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          selected: selected,
          child: IsselPill(
            height: null,
            padding: const EdgeInsets.all(12),
            color: selected
                ? Color.alphaBlend(
                    colors.primary.withValues(alpha: .09),
                    baseColor,
                  )
                : baseColor,
            onTap: onTap,
            widget: table
                ? _UsersColumns(
                    username: Row(
                      spacing: 8,
                      children: [
                        UserAvatar(user: user, radius: 14),
                        Expanded(
                          child: Text(
                            user.username,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    name: Text(
                      user.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                    role: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: role,
                    ),
                    status: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: status,
                    ),
                  )
                : Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 5,
                          children: [
                            identity,
                            Wrap(
                              spacing: 10,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [role, status],
                            ),
                          ],
                        ),
                      ),
                      chevron,
                    ],
                  ),
          ),
        ),
        if (details case final child?) ...[
          const Divider(height: 1, indent: 12, endIndent: 12),
          Padding(padding: const EdgeInsets.all(12), child: child),
        ],
      ],
    );
  }
}

class _UsersColumns extends StatelessWidget {
  const _UsersColumns({
    required this.username,
    required this.name,
    required this.role,
    required this.status,
  });

  final Widget username;
  final Widget name;
  final Widget role;
  final Widget status;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 10,
    children: [
      Expanded(flex: 3, child: username),
      Expanded(flex: 4, child: name),
      Expanded(flex: 3, child: role),
      Expanded(flex: 2, child: status),
    ],
  );
}
