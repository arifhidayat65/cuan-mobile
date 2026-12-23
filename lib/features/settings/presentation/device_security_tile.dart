import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/security/app_pin_service.dart';
import '../../../core/security/device_security_preferences.dart';

class DeviceSecurityTile extends StatefulWidget {
  const DeviceSecurityTile({super.key});

  @override
  State<DeviceSecurityTile> createState() => _DeviceSecurityTileState();
}

class _DeviceSecurityTileState extends State<DeviceSecurityTile> {
  bool? _pinEnabled;
  AppLockDelay? _delay;
  bool? _captureProtected;
  bool _busy = true;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final pinEnabled = await AppPinService.instance.isEnabled;
      final delay = await DeviceSecurityPreferences.lockDelay;
      final captureProtected =
          DeviceSecurityPreferences.supportsCaptureProtection
          ? await DeviceSecurityPreferences.captureProtected
          : null;
      if (!mounted) return;
      setState(() {
        _pinEnabled = pinEnabled;
        _delay = delay;
        _captureProtected = captureProtected;
        _busy = false;
        _loadFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _editPin(bool pinEnabled) async {
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _PinDialog(pinEnabled: pinEnabled),
    );
    if (changed == true && mounted) {
      setState(() => _busy = true);
      await _load();
    }
  }

  Future<void> _changeDelay() async {
    final delay = await showDialog<AppLockDelay>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Auto-lock'),
        children: [
          for (final delay in AppLockDelay.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, delay),
              child: Text(delay.label),
            ),
        ],
      ),
    );
    if (delay == null || !mounted || _busy) return;
    await _save(() async {
      await DeviceSecurityPreferences.setLockDelay(delay);
      if (mounted) setState(() => _delay = delay);
    });
  }

  Future<void> _save(Future<void> Function() update) async {
    setState(() => _busy = true);
    try {
      await update();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save security settings.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadFailed) {
      return ListTile(
        leading: const Icon(Icons.lock_outline),
        title: const Text('Unable to read security settings'),
        trailing: TextButton(
          onPressed: _busy
              ? null
              : () {
                  setState(() => _busy = true);
                  _load();
                },
          child: const Text('Try again'),
        ),
      );
    }
    final pinEnabled = _pinEnabled;
    if (pinEnabled == null) {
      return const ListTile(title: Text('Loading security settings…'));
    }
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.pin_outlined),
          title: const Text('App PIN'),
          subtitle: Text(
            pinEnabled ? 'Change or remove PIN' : 'Set a 6-digit PIN',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: _busy ? null : () => _editPin(pinEnabled),
        ),
        ListTile(
          leading: const Icon(Icons.timer_outlined),
          title: const Text('Auto-lock'),
          subtitle: Text('${_delay!.label} after leaving the app'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _busy ? null : _changeDelay,
        ),
        if (_captureProtected case final enabled?)
          SwitchListTile(
            secondary: const Icon(Icons.screenshot_outlined),
            title: const Text('Protect screen'),
            subtitle: const Text(
              'Block screenshots and hide previews in recent apps',
            ),
            value: enabled,
            onChanged: _busy
                ? null
                : (value) => _save(() async {
                    await DeviceSecurityPreferences.setCaptureProtected(value);
                    if (mounted) setState(() => _captureProtected = value);
                  }),
          ),
      ],
    );
  }
}

class _PinDialog extends StatefulWidget {
  const _PinDialog({required this.pinEnabled});

  final bool pinEnabled;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;
  bool _removing = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_removing && !AppPinService.isValid(_next.text)) {
      setState(() => _error = 'New PIN must have 6 digits.');
      return;
    }
    if (!_removing && _next.text != _confirmation.text) {
      setState(() => _error = 'PINs do not match.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      error = await AppPinService.instance.change(
        currentPin: widget.pinEnabled ? _current.text : null,
        newPin: _removing ? null : _next.text,
      );
    } catch (_) {
      error = 'Could not save PIN. Try again.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) Navigator.pop(context, true);
  }

  Widget _pinField(String label, TextEditingController controller) => TextField(
    controller: controller,
    enabled: !_busy,
    obscureText: true,
    enableSuggestions: false,
    autocorrect: false,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(6),
    ],
    decoration: InputDecoration(labelText: label),
  );

  @override
  Widget build(BuildContext context) {
    final title = _removing
        ? 'Remove app PIN'
        : widget.pinEnabled
        ? 'Change app PIN'
        : 'Set app PIN';
    return AlertDialog(
      title: Text(title),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.pinEnabled) _pinField('Current PIN', _current),
          if (!_removing) ...[
            _pinField('New PIN', _next),
            _pinField('Repeat new PIN', _confirmation),
          ],
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        if (widget.pinEnabled && !_removing)
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                    _removing = true;
                    _error = null;
                  }),
            child: const Text('Remove PIN'),
          ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_removing ? 'Remove PIN' : 'Save'),
        ),
      ],
    );
  }
}
