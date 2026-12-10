import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/library/publication_versions.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 用户先选目标正文，再明确选择原批注；取消不创建批注或迁移绑定。
Future<bool> offerAnnotationMigration(
  BuildContext context,
  WidgetRef ref, {
  required String publicationId,
  required ReadingLocator target,
  required AnnotationResolver resolver,
  required bool Function() isCurrent,
}) async {
  final repository = ref.read(publicationVersionRepositoryProvider);
  final versions = await repository.list(publicationId);
  if (versions.length < 2) return false;
  final annotations = await ref
      .read(readingAnnotationRepositoryProvider)
      .list(publicationId);
  if (annotations.isEmpty) return false;
  if (!context.mounted || !isCurrent()) return true;
  final l10n = AppLocalizations.of(context);
  final choice = await showDialog<Object>(
    context: context,
    builder: (context) => FbooksDialog(
      title: Text(l10n.annotationMigrationChoose),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('annotation-create-new'),
              leading: const Icon(Icons.add),
              title: Text(l10n.annotationCreateNew),
              onTap: () => Navigator.pop(context, 'new'),
            ),
            const Divider(),
            for (final annotation in annotations)
              ListTile(
                key: ValueKey('annotation-migrate-${annotation.id}'),
                leading: const Icon(Icons.compare_arrows),
                title: Text(
                  annotation.quote,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: annotation.note.isEmpty
                    ? null
                    : Text(
                        annotation.note,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                onTap: () => Navigator.pop(context, annotation),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
      ],
    ),
  );
  if (choice == 'new') return false;
  if (choice is! ReadingAnnotation || !context.mounted || !isCurrent()) {
    return true;
  }
  try {
    final migration = AnnotationVersionMigration(repository);
    final preview = await migration.preview(
      original: choice,
      target: target,
      resolver: resolver,
    );
    if (!context.mounted || !isCurrent()) return true;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => FbooksDialog(
        title: Text(l10n.annotationMigrationPreview),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.annotationMigrationExplanation),
            const SizedBox(height: 16),
            Text(
              l10n.annotationOriginalQuote,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            SelectableText(choice.quote),
            const SizedBox(height: 16),
            Text(
              l10n.annotationTargetQuote,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            SelectableText(preview.binding.quote),
            if (choice.note.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(choice.note),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('annotation-confirm-migration'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.annotationConfirmMigration),
          ),
        ],
      ),
    );
    if (accepted != true || !context.mounted || !isCurrent()) return true;
    await migration.confirm(preview, choice, resolver);
    ref.invalidate(readingAnnotationsProvider(publicationId));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.annotationMigrationConfirmed)),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.versionOperationFailed)));
    }
  }
  return true;
}
