import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/page_layout.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Fbooks currently ships integrations as built-in, reviewed capabilities.
/// This page makes that boundary explicit instead of presenting an empty stub.
class PluginsPage extends ConsumerStatefulWidget {
  const PluginsPage({super.key});

  @override
  ConsumerState<PluginsPage> createState() => _PluginsPageState();
}

class _PluginsPageState extends ConsumerState<PluginsPage> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final sourceCount =
        ref.watch(libraryPublicationsProvider).asData?.value.length ?? 0;
    final l10n = AppLocalizations.of(context);
    final capabilities = [
      _CapabilityCard(
        icon: Icons.folder_open_outlined,
        title: l10n.localFilesPluginTitle,
        description: l10n.localFilesDescription,
        status: l10n.enabled,
        detail: l10n.localLibraryBookCount(sourceCount),
      ),
      _CapabilityCard(
        icon: Icons.cloud_outlined,
        title: l10n.opdsCatalogues,
        description: l10n.opdsCataloguesDescription,
        status: l10n.enabled,
        detail: l10n.configureCatalogues,
      ),
      _CapabilityCard(
        icon: Icons.extension_outlined,
        title: l10n.thirdPartyExtensions,
        description: l10n.thirdPartyExtensionsDescription,
        status: l10n.notAvailable,
        detail: l10n.thirdPartyExtensionsDetail,
        enabled: false,
      ),
    ];
    final visible = capabilities
        .where(
          (capability) => '${capability.title} ${capability.description}'
              .toLowerCase()
              .contains(_query.toLowerCase()),
        )
        .toList();
    return LayoutBuilder(
      builder: (context, constraints) {
        final mobile = MediaQuery.sizeOf(context).width < 1200;
        final horizontal = pageHorizontalPadding(context);
        return Column(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontal,
                vertical: 16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!mobile) ...[
                    Text(
                      l10n.plugins,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.pluginsDescription,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                    decoration: InputDecoration(
                      hintText: l10n.searchPlugins,
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (value) => setState(() => _query = value),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: visible.isEmpty
                  ? Center(
                      child: Text(
                        l10n.noPluginsFound,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontal,
                        vertical: 24,
                      ),
                      itemCount: visible.length,
                      itemBuilder: (context, index) => visible[index],
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 12),
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _CapabilityCard extends StatelessWidget {
  const _CapabilityCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.status,
    required this.detail,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final String description;
  final String status;
  final String detail;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 600;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(compact ? 12 : 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                size: 22,
                color: enabled ? colors.primary : colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 16,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              enabled
                                  ? Icons.check_circle_outline
                                  : Icons.block,
                              size: 14,
                              color: colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              status,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    detail,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
