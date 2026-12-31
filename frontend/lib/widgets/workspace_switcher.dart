import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/marketplace_models.dart';
import '../state/marketplace_controller.dart';

IconData workspaceIcon(AppWorkspace workspace) {
  switch (workspace) {
    case AppWorkspace.admin:
      return Icons.admin_panel_settings_rounded;
    case AppWorkspace.provider:
      return Icons.medical_services_rounded;
    case AppWorkspace.patient:
      return Icons.favorite_outline_rounded;
  }
}

Color workspaceAccent(AppWorkspace workspace) {
  switch (workspace) {
    case AppWorkspace.admin:
      return AppColors.purple;
    case AppWorkspace.provider:
      return AppColors.emerald;
    case AppWorkspace.patient:
      return AppColors.royal;
  }
}

/// Compact dropdown/pill switcher for panel AppBars.
/// Renders nothing when the user only has access to one workspace.
class WorkspaceSwitcherButton extends StatelessWidget {
  const WorkspaceSwitcherButton({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = MarketplaceScope.maybeOf(context);
    if (controller == null || !controller.canSwitchWorkspace) {
      return const SizedBox.shrink();
    }

    final active = controller.activeWorkspace;
    final allowed = controller.availableWorkspaces;
    final accent = workspaceAccent(active);

    return PopupMenuButton<AppWorkspace>(
      key: const Key('workspace-switcher-button'),
      tooltip: 'Switch Panel',
      offset: const Offset(0, 44),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (workspace) {
        controller.setActiveWorkspace(workspace);
      },
      itemBuilder: (context) => [
        PopupMenuItem<AppWorkspace>(
          enabled: false,
          height: 34,
          child: Row(
            children: [
              const Text(
                'SWITCH PANEL',
                style: TextStyle(
                  color: AppColors.subtle,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              const Spacer(),
              Text(
                controller.role.label,
                style: TextStyle(
                  color: workspaceAccent(
                    AppWorkspace.defaultForRole(controller.role),
                  ),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 1),
        for (final workspace in allowed)
          PopupMenuItem<AppWorkspace>(
            key: Key('workspace-option-${workspace.name}'),
            value: workspace,
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: workspaceAccent(workspace).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    workspaceIcon(workspace),
                    size: 17,
                    color: workspaceAccent(workspace),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        workspace.label,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                          fontWeight: workspace == active
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                      Text(
                        workspace.subtitle,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (workspace == active)
                  Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: workspaceAccent(workspace),
                  ),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accent.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(workspaceIcon(active), size: 15, color: accent),
            const SizedBox(width: 5),
            Text(
              active.shortLabel,
              style: TextStyle(
                color: accent,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.arrow_drop_down_rounded, size: 18, color: accent),
          ],
        ),
      ),
    );
  }
}

/// Drawer / menu section titled "Switch Panel".
/// Renders nothing when the user only has access to one workspace.
class WorkspaceSwitcherSection extends StatelessWidget {
  const WorkspaceSwitcherSection({
    super.key,
    this.onBeforeSwitch,
  });

  final VoidCallback? onBeforeSwitch;

  @override
  Widget build(BuildContext context) {
    final controller = MarketplaceScope.maybeOf(context);
    if (controller == null || !controller.canSwitchWorkspace) {
      return const SizedBox.shrink();
    }

    final active = controller.activeWorkspace;
    final allowed = controller.availableWorkspaces;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 10, right: 6, bottom: 8),
          child: Row(
            children: [
              const Text(
                'SWITCH PANEL',
                style: TextStyle(
                  color: AppColors.subtle,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: workspaceAccent(
                    AppWorkspace.defaultForRole(controller.role),
                  ).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${controller.role.label} account',
                  style: TextStyle(
                    color: workspaceAccent(
                      AppWorkspace.defaultForRole(controller.role),
                    ),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        for (final workspace in allowed)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Material(
              key: Key('drawer-workspace-${workspace.name}'),
              color: workspace == active
                  ? workspaceAccent(workspace).withValues(alpha: 0.09)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(15),
              child: InkWell(
                onTap: () {
                  onBeforeSwitch?.call();
                  controller.setActiveWorkspace(workspace);
                },
                borderRadius: BorderRadius.circular(15),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: workspace == active
                              ? workspaceAccent(workspace).withValues(alpha: 0.14)
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          workspaceIcon(workspace),
                          size: 18,
                          color: workspace == active
                              ? workspaceAccent(workspace)
                              : AppColors.muted,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              workspace.label,
                              style: TextStyle(
                                color: workspace == active
                                    ? workspaceAccent(workspace)
                                    : AppColors.ink,
                                fontSize: 12.5,
                                fontWeight: workspace == active
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                            Text(
                              workspace.subtitle,
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 9.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (workspace == active)
                        Icon(
                          Icons.check_circle_rounded,
                          size: 18,
                          color: workspaceAccent(workspace),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
