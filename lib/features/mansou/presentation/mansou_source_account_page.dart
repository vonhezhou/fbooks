import 'package:fbooks/features/mansou/presentation/mansou_source_cookies_page.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_account.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MansouSourceAccountPage extends ConsumerStatefulWidget {
  const MansouSourceAccountPage({
    super.key,
    required this.server,
    required this.source,
  });
  final LibrarySource server;
  final MansouManagedSource source;
  @override
  ConsumerState<MansouSourceAccountPage> createState() => _AccountState();
}

class _AccountState extends ConsumerState<MansouSourceAccountPage> {
  final _form = GlobalKey<FormState>();
  final _inputs = <String, TextEditingController>{};
  MansouSourceAccount? _account;
  MansouLoginMethod? _method;
  MansouImportCancellation? _request;
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _clear() {
    for (final input in _inputs.values) {
      input.clear();
    }
  }

  @override
  void dispose() {
    _request?.isCancelled = true;
    for (final input in _inputs.values) {
      input.dispose();
    }
    super.dispose();
  }

  void _update(MansouSourceAccount account) {
    _account = account;
    if (!account.methods.contains(_method)) {
      _method = account.methods.firstOrNull;
    }
  }

  Future<void> _load() async {
    if (_busy) return;
    final request = _request = MansouImportCancellation();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final account = await ref
          .read(mansouSourceAccountClientProvider)
          .account(widget.server, widget.source.key, request);
      request.check();
      if (mounted) setState(() => _update(account));
    } on MansouImportCancelled {
      // 退出后的响应不再修改界面。
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error;
          _account = null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit({bool logout = false}) async {
    final account = _account;
    if (_busy || account == null) return;
    if (!logout && (_method == null || !_form.currentState!.validate())) return;
    final l10n = AppLocalizations.of(context);
    if (logout) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.mansouSourceLogout),
          content: Text(l10n.mansouAccountShared),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.mansouSourceLogout),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted || _busy) return;
    }
    final values = {
      for (final field in account.fieldsFor(
        _method ?? MansouLoginMethod.password,
      ))
        field.name: _inputs[field.name]?.text ?? '',
    };
    _clear();
    final request = _request = MansouImportCancellation();
    setState(() {
      _busy = true;
      _error = null;
    });
    final client = ref.read(mansouSourceAccountClientProvider);
    try {
      final result = logout
          ? await client.logout(widget.server, widget.source.key, request)
          : await client.login(
              widget.server,
              widget.source.key,
              account,
              _method!,
              values,
              request,
            );
      request.check();
      if (!mounted) return;
      setState(() {
        _update(result);
        if (!logout && !result.loggedIn) {
          _error = const MansouRequestException(
            422,
            code: 'SOURCE_LOGIN_FAILED',
          );
        }
      });
      ref.invalidate(catalogRemoteSourcesProvider(widget.server));
    } on MansouImportCancelled {
      // 请求可能已经在服务器生效，不能自动重发登录。
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _account = null;
      });
      // 小说登录失败可能清除旧会话，退出失败也可能已清理；必须重新查询实际状态。
      try {
        final current = await client.account(
          widget.server,
          widget.source.key,
          request,
        );
        request.check();
        if (mounted) setState(() => _update(current));
      } catch (_) {
        // 状态仍未知时保留错误及显式刷新入口，不能继续展示旧的“已登录”。
      }
    } finally {
      values.clear();
      if (mounted) {
        _clear();
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), account = _account;
    final method = _method;
    return Scaffold(
      appBar: fbooksAppBar(
        title: Text(l10n.mansouSourceAccount),
        actions: [
          IconButton(
            tooltip: l10n.retry,
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                widget.source.name,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(widget.server.name),
              const SizedBox(height: 12),
              Text(l10n.mansouAccountShared),
              const SizedBox(height: 12),
              if (_busy) const LinearProgressIndicator(),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    _safeError(l10n, _error!),
                    key: const ValueKey('account-error'),
                  ),
                ),
              if (account == null && !_busy)
                TextButton(onPressed: _load, child: Text(l10n.retry)),
              if (widget.source.key.kind == MansouManagedSourceKind.comic)
                TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () async {
                          _clear();
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => MansouSourceCookiesPage(
                                server: widget.server,
                                source: widget.source,
                              ),
                            ),
                          );
                          if (mounted) await _load();
                        },
                  icon: const Icon(Icons.cookie_outlined),
                  label: Text(l10n.mansouSourceCookies),
                ),
              if (account != null) ...[
                Text(
                  account.loggedIn
                      ? l10n.mansouSourceLoggedIn
                      : l10n.mansouSourceLoggedOut,
                  key: const ValueKey('account-status'),
                ),
                if (account.quota case final quota?)
                  Text(
                    l10n.mansouAccountQuota(
                      quota.used,
                      quota.limit,
                      quota.remaining,
                    ),
                  ),
                if (account.webviewUnsupported)
                  Text(l10n.mansouWebviewUnsupported),
                if (account.methods.isEmpty) Text(l10n.mansouLoginUnsupported),
                if (account.methods.length > 1) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<MansouLoginMethod>(
                    initialValue: method,
                    decoration: InputDecoration(
                      labelText: l10n.mansouLoginMethod,
                    ),
                    items: [
                      for (final value in account.methods)
                        DropdownMenuItem(
                          value: value,
                          child: Text(
                            value == MansouLoginMethod.password
                                ? l10n.mansouPasswordLogin
                                : l10n.mansouCookieLogin,
                          ),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (value) {
                            _clear();
                            setState(() => _method = value);
                          },
                  ),
                ],
                if (method != null)
                  Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final field in account.fieldsFor(method))
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: TextFormField(
                              key: ValueKey(('account-field', field.name)),
                              controller: _inputs.putIfAbsent(
                                field.name,
                                TextEditingController.new,
                              ),
                              enabled: !_busy,
                              obscureText: field.secret,
                              autocorrect: false,
                              enableSuggestions: false,
                              enableIMEPersonalizedLearning: false,
                              autofillHints: const [],
                              maxLength: 4096,
                              decoration: InputDecoration(
                                labelText:
                                    widget.source.key.kind ==
                                        MansouManagedSourceKind.novel
                                    ? field.label
                                    : field.name == 'username'
                                    ? l10n.username
                                    : field.name == 'password'
                                    ? l10n.password
                                    : field.label,
                                counterText: '',
                              ),
                              validator: (value) => value?.isNotEmpty == true
                                  ? null
                                  : l10n.mansouAccountFieldRequired,
                            ),
                          ),
                        const SizedBox(height: 12),
                        FilledButton(
                          key: const ValueKey('account-login'),
                          onPressed: _busy ? null : _submit,
                          child: Text(l10n.mansouSourceLogin),
                        ),
                      ],
                    ),
                  ),
                TextButton(
                  key: const ValueKey('account-logout'),
                  onPressed: _busy ? null : () => _submit(logout: true),
                  child: Text(l10n.mansouSourceLogout),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String _safeError(AppLocalizations l10n, Object error) => switch (error) {
  MansouRequestException(statusCode: 401) => l10n.mansouAuthenticationFailed,
  MansouRequestException(code: 'SOURCE_LOGIN_FAILED') =>
    l10n.mansouSourceLoginFailed,
  MansouRequestException(code: 'SOURCE_CAPABILITY_UNSUPPORTED') =>
    l10n.mansouLoginUnsupported,
  MansouRequestException(:final statusCode) =>
    '${l10n.mansouAccountRequestFailed} (HTTP $statusCode)',
  _ => l10n.mansouAccountStateUnknown,
};
