import 'package:material_ui/material_ui.dart';

import '../../../core/api/cuan_api.dart';

class PasswordResetPage extends StatefulWidget {
  const PasswordResetPage({super.key, required this.email});
  final String email;

  @override
  State<PasswordResetPage> createState() => _PasswordResetPageState();
}

class _PasswordResetPageState extends State<PasswordResetPage> {
  late final _email = TextEditingController(text: widget.email);
  final _token = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _resetting = false;
  bool _busy = false;
  String? _notice;

  @override
  void dispose() {
    _email.dispose();
    _token.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  String? _resetToken(String input) {
    final text = input.trim();
    final uri = Uri.tryParse(text);
    final base = Uri.parse(CuanApi.baseUrl);
    if (uri == null || text.isEmpty) return null;
    if (!uri.hasScheme)
      return RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(text) ? text : null;
    if (uri.scheme != base.scheme ||
        uri.host != base.host ||
        uri.port != base.port ||
        uri.userInfo.isNotEmpty)
      return null;
    final segments = uri.pathSegments;
    if (segments.length == 4 &&
        segments.take(3).join('/') == 'auth/api/reset-password') {
      return segments.last;
    }
    return uri.queryParameters['token'];
  }

  Future<void> _submit() async {
    final token = _resetToken(_token.text);
    if (_resetting) {
      if (token == null || token.isEmpty) {
        setState(() => _notice = 'Enter the reset token or link from Cuan.');
        return;
      }
      if (_password.text.length < 8 || _password.text != _confirmation.text) {
        setState(
          () => _notice =
              'Use at least 8 characters and enter the same password twice.',
        );
        return;
      }
    } else if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
        .hasMatch(_email.text.trim())) {
      setState(() => _notice = 'Enter a valid email address.');
      return;
    }
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      if (_resetting) {
        await api.resetPassword(token!, _password.text);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password updated. Sign in to continue.'),
          ),
        );
        Navigator.pop(context);
      } else {
        await api.requestPasswordReset(_email.text.trim());
        if (!mounted) return;
        setState(() {
          _resetting = true;
          _notice = 'If this email is registered, check your inbox for a reset link or token.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _notice = authActionError(
            error,
            invalid: 'Check your entries. Your reset token may have expired.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset password')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (_notice case final message?) ...[
            Text(message),
            const SizedBox(height: 12),
          ],
          if (_resetting) ...[
            TextField(
              controller: _token,
              enabled: !_busy,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                labelText: 'Reset token or link',
              ),
            ),
            for (final (controller, label) in [
              (_password, 'New password'),
              (_confirmation, 'Repeat password'),
            ]) ...[
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                enabled: !_busy,
                obscureText: true,
                decoration: InputDecoration(labelText: label),
              ),
            ],
          ] else
            TextField(
              controller: _email,
              enabled: !_busy,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(
              _busy
                  ? 'Processing…'
                  : (_resetting ? 'Save password' : 'Send reset link'),
            ),
          ),
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                    _resetting = !_resetting;
                    _notice = null;
                  }),
            child: Text(
              _resetting ? 'Request a new link' : 'Already have a reset token?',
            ),
          ),
        ],
      ),
    );
  }
}
