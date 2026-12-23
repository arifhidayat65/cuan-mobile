import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/cuan_api.dart';
import '../../activity/data/local_ledger.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_event.dart';
import '../../auth/bloc/auth_state.dart';

class AccountSecurityPage extends StatefulWidget {
  const AccountSecurityPage({super.key});

  @override
  State<AccountSecurityPage> createState() => _AccountSecurityPageState();
}

class _AccountSecurityPageState extends State<AccountSecurityPage> {
  final _verificationCode = TextEditingController();
  bool _busy = true;
  bool _deletePending = false;
  bool? _totpEnabled;
  String? _currentSessionId;
  String? _message;
  List<Map<String, dynamic>>? _sessions;
  ({String secret, List<String> backupCodes})? _enrollment;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _verificationCode.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _totpEnabled = null;
    _sessions = null;
    _currentSessionId = null;
    await Future.wait([_loadCurrentSession(), _loadSessions()]);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _loadCurrentSession() async {
    try {
      final data = await api.currentAuthSession();
      if (!mounted) return;
      final session = data['session'];
      final user = data['user'] as Map;
      setState(() {
        _currentSessionId = session is Map ? session['id']?.toString() : null;
        _totpEnabled = user['twoFactorEnabled'] as bool?;
      });
    } catch (_) {
      // Preserve the unavailable state for this section.
    }
  }

  Future<void> _loadSessions() async {
    try {
      final sessions = await api.listAuthSessions();
      if (mounted) setState(() => _sessions = sessions);
    } catch (_) {
      // Preserve the unavailable state for this section.
    }
  }

  Future<void> _perform(
    Future<void> Function() action, {
    required String invalid,
  }) async {
    if (!mounted || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted)
        setState(() => _message = authActionError(error, invalid: invalid));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleTotp({required bool enable}) async {
    final credentials = await _credentials(
      enable ? 'Set up authenticator' : 'Turn off two-step verification',
      actionLabel: enable ? 'Set up' : 'Turn off',
    );
    if (credentials == null) return;
    await _perform(() async {
      if (enable) {
        final enrollment = await api.enableTotp(credentials.password);
        if (mounted) setState(() => _enrollment = enrollment);
      } else {
        await api.disableTotp(credentials.password);
        if (!mounted) return;
        setState(() => _message = 'Two-step verification disabled.');
        await _load();
      }
    }, invalid: 'Check your password and authenticator status.');
  }

  Future<void> _verifyEnrollment() async {
    final code = _verificationCode.text.trim();
    if (!RegExp(r'^\d{6}(\d{2})?$').hasMatch(code)) {
      setState(() => _message = 'Enter your authenticator code.');
      return;
    }
    await _perform(() async {
      await api.verifyTotp(code);
      if (!mounted) return;
      _verificationCode.clear();
      setState(() {
        _enrollment = null;
        _message = 'Code accepted.';
      });
      await _load();
    }, invalid: 'Invalid code. Check the latest code in your authenticator.');
  }

  Future<void> _deleteUser({bool withToken = false}) async {
    final credentials = await _credentials(
      withToken ? 'Confirm by email' : 'Delete Cuan account',
      details: withToken
          ? 'Enter the confirmation token or link from your Cuan email.'
          : 'Your Cuan account will be permanently deleted.',
      actionLabel: 'Delete account',
      withToken: withToken,
    );
    if (credentials == null || !mounted) return;
    final auth = context.read<AuthBloc>();
    await _perform(() async {
      final session = await api.currentAuthSession();
      final id = (session['user'] as Map)['id'];
      if (id is! String || id.isEmpty) {
        throw const FormatException('Missing account id');
      }
      final result = await api.deleteUser(
        credentials.password,
        token: credentials.token,
      );
      if (result == UserDeletion.deleted) {
        try {
          await LocalLedger.eraseUser(id);
        } finally {
          if (!auth.isClosed) auth.add(const AuthLogoutRequested());
        }
      } else if (mounted) {
        setState(() {
          _deletePending = true;
          _message = 'Check your email to confirm account deletion.';
        });
      }
    }, invalid: 'Deletion denied. Check your password or confirmation token.');
  }

  Future<void> _revoke({String? token}) async {
    final all = token == null;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(all ? 'Sign out of all devices?' : 'End this session?'),
        content: all
            ? const Text('This will also sign you out of this device.')
            : null,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final auth = context.read<AuthBloc>();
    await _perform(() async {
      if (all) {
        await api.revokeAllAuthSessions();
        if (!auth.isClosed) auth.add(const AuthLogoutRequested());
      } else {
        await api.revokeAuthSession(token);
        if (!mounted) return;
        setState(() => _message = 'Session ended.');
        await _load();
      }
    }, invalid: 'Could not end session. Sign in again if it expired.');
  }

  Future<({String password, String? token})?> _credentials(
    String title, {
    String? details,
    required String actionLabel,
    bool withToken = false,
  }) => showDialog<({String password, String? token})>(
    context: context,
    builder: (_) => _CredentialsDialog(
      title: title,
      details: details,
      actionLabel: actionLabel,
      withToken: withToken,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (previous, current) =>
          previous is AuthAuthenticated && current is! AuthAuthenticated,
      listener: (context, _) =>
          Navigator.of(context).popUntil((route) => route.isFirst),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Account security'),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: _busy
                  ? null
                  : () {
                      setState(() {
                        _busy = true;
                        _message = null;
                      });
                      _load();
                    },
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (_message case final message?)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(message),
              ),
            Text(
              'Two-step verification',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            _buildTotp(),
            const Divider(height: 32),
            Text(
              'Device sessions',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (_sessions == null && !_busy)
              const Text('Session list unavailable.'),
            if (_sessions?.isEmpty ?? false) const Text('No active sessions.'),
            for (final session in _sessions ?? const <Map<String, dynamic>>[])
              _buildSession(session),
            OutlinedButton(
              onPressed: _busy || _sessions == null ? null : () => _revoke(),
              child: const Text('Sign out of all devices'),
            ),
            const Divider(height: 32),
            Text(
              'New sign-in alerts',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Text(
              'Cuan checks for new sessions when the app opens or resumes. Alerts while closed require server notifications.',
            ),
            const Divider(height: 32),
            Text(
              'Delete account',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            OutlinedButton(
              onPressed: _busy ? null : () => _deleteUser(),
              child: const Text('Delete Cuan account'),
            ),
            TextButton(
              onPressed: _busy ? null : () => _deleteUser(withToken: true),
              child: Text(
                _deletePending
                    ? 'Enter deletion token'
                    : 'Already have a deletion token?',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTotp() {
    final enrollment = _enrollment;
    if (enrollment == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(switch (_totpEnabled) {
            true => 'Enabled',
            false => 'Off',
            null => 'Status unavailable.',
          }),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () => _toggleTotp(enable: _totpEnabled != true),
            child: Text(
              _totpEnabled == true ? 'Turn off' : 'Set up authenticator',
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'In your authenticator, add Cuan by entering the time-based key manually.',
        ),
        SelectableText(enrollment.secret),
        const SizedBox(height: 12),
        const Text('Keep these one-time recovery codes in a safe place.'),
        SelectableText(enrollment.backupCodes.join('\n')),
        const SizedBox(height: 12),
        TextField(
          controller: _verificationCode,
          enabled: !_busy,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Authenticator code'),
        ),
        FilledButton(
          onPressed: _busy ? null : _verifyEnrollment,
          child: const Text('Verify and enable'),
        ),
      ],
    );
  }

  Widget _buildSession(Map<String, dynamic> session) {
    final agent = session['userAgent'];
    final createdAt = DateTime.tryParse(session['createdAt']?.toString() ?? '')
        ?.toLocal();
    final current =
        _currentSessionId != null && session['id'] == _currentSessionId;
    final token = session['token'];
    return ListTile(
      leading: const Icon(Icons.devices),
      title: Text(current ? 'This device' : 'Other device'),
      subtitle: Text(
        [
          if (agent is String && agent.isNotEmpty) agent,
          if (createdAt != null)
            'Signed in ${MaterialLocalizations.of(context).formatShortDate(createdAt)}',
        ].join('\n'),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: current
          ? null
          : IconButton(
              tooltip: 'End this session',
              onPressed:
                  _busy ||
                      _currentSessionId == null ||
                      token is! String ||
                      token.isEmpty
                  ? null
                  : () => _revoke(token: token),
              icon: const Icon(Icons.logout),
            ),
    );
  }
}

class _CredentialsDialog extends StatefulWidget {
  const _CredentialsDialog({
    required this.title,
    required this.details,
    required this.actionLabel,
    required this.withToken,
  });

  final String title;
  final String? details;
  final String actionLabel;
  final bool withToken;

  @override
  State<_CredentialsDialog> createState() => _CredentialsDialogState();
}

class _CredentialsDialogState extends State<_CredentialsDialog> {
  final _password = TextEditingController();
  final _token = TextEditingController();
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _password.dispose();
    _token.dispose();
    super.dispose();
  }

  String? _confirmToken() {
    final text = _token.text.trim();
    if (RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(text)) return text;
    final uri = Uri.tryParse(text);
    final base = Uri.parse(CuanApi.baseUrl);
    if (uri == null ||
        uri.scheme != base.scheme ||
        uri.host != base.host ||
        uri.port != base.port ||
        uri.userInfo.isNotEmpty ||
        uri.path != '/auth/api/delete-user/callback')
      return null;
    return uri.queryParameters['token'];
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.details case final details?) Text(details),
            TextFormField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password'),
              validator: (value) => value == null || value.isEmpty
                  ? 'Enter your password.'
                  : null,
            ),
            if (widget.withToken)
              TextFormField(
                controller: _token,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Deletion token or link',
                ),
                validator: (_) => (_confirmToken()?.isNotEmpty ?? false)
                    ? null
                    : 'Enter a valid token or link.',
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (_form.currentState?.validate() != true) return;
            Navigator.pop(context, (
              password: _password.text,
              token: widget.withToken ? _confirmToken() : null,
            ));
          },
          child: Text(widget.actionLabel),
        ),
      ],
    );
  }
}
