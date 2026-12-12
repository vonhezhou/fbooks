import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_comic_subscriptions.dart';
import 'package:fbooks/l10n/app_localizations.dart';

String mansouMaintenanceError(
  AppLocalizations l10n,
  Object error,
) => switch (error) {
  MansouRequestException(code: 'SOURCE_BUILTIN') => l10n.mansouBuiltinProtected,
  MansouRequestException(code: 'DOWNLOAD_BUSY') => l10n.mansouDownloadBusy,
  MansouRequestException(code: 'SOURCE_NOT_FOUND') => l10n.mansouSourceMissing,
  MansouRequestException(code: 'VALIDATION_ERROR') =>
    l10n.mansouInvalidOperation,
  MansouRequestException(code: 'UNSUPPORTED_RULE') =>
    l10n.mansouUnsupportedRule,
  MansouRequestException(:final statusCode) =>
    '${l10n.sourceSearchFailed} (HTTP $statusCode)',
  FormatException() => l10n.mansouInvalidOperation,
  MansouSubscriptionRefreshFailed() => l10n.mansouSubscriptionIssue,
  _ => l10n.mansouMutationUnknown,
};
