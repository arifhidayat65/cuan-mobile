import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/ledger_theme.dart';
import '../../../core/widgets/gradient_avatar.dart';
import '../bloc/app_lock_cubit.dart';

class AppLockScreen extends StatelessWidget {
  const AppLockScreen({
    super.key,
    required this.onUnlocked,
    this.biometricEnabled = true,
    this.pinEnabled = false,
  });

  final VoidCallback onUnlocked;
  final bool biometricEnabled;
  final bool pinEnabled;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AppLockCubit(),
      child: _LockBody(
        onUnlocked: onUnlocked,
        biometricEnabled: biometricEnabled,
        pinEnabled: pinEnabled,
      ),
    );
  }
}

class _LockBody extends StatefulWidget {
  const _LockBody({
    required this.onUnlocked,
    required this.biometricEnabled,
    required this.pinEnabled,
  });

  final VoidCallback onUnlocked;
  final bool biometricEnabled;
  final bool pinEnabled;

  @override
  State<_LockBody> createState() => _LockBodyState();
}

class _LockBodyState extends State<_LockBody> {
  final _pinController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.biometricEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _unlockBiometric());
    }
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _unlockBiometric() async {
    if (!mounted) return;
    final ok = await context.read<AppLockCubit>().tryBiometric();
    if (ok && mounted) widget.onUnlocked();
  }

  Future<void> _unlockPin() async {
    final cubit = context.read<AppLockCubit>();
    if (cubit.state.busy) return;
    final pin = _pinController.text;
    _pinController.clear();
    final ok = await cubit.tryPin(pin);
    if (ok && mounted) widget.onUnlocked();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppLockCubit, AppLockState>(
      builder: (context, state) => Scaffold(
        backgroundColor: LedgerTheme.bg,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GradientAvatar(
                      icon: Icons.lock_outline,
                      color: LedgerTheme.accent,
                      size: 88,
                      iconSize: 44,
                      radius: 44,
                    ),
                    const SizedBox(height: 24),
                    Text('Cuan is locked', style: LedgerTheme.headlineMedium),
                    const SizedBox(height: 8),
                    if (widget.pinEnabled) ...[
                      TextField(
                        controller: _pinController,
                        enabled: !state.busy,
                        obscureText: true,
                        enableSuggestions: false,
                        autocorrect: false,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        decoration: const InputDecoration(labelText: 'App PIN'),
                        onSubmitted: (_) => _unlockPin(),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: state.busy ? null : _unlockPin,
                        child: const Text('Unlock with PIN'),
                      ),
                    ],
                    if (widget.biometricEnabled)
                      TextButton.icon(
                        onPressed: state.busy ? null : _unlockBiometric,
                        icon: const Icon(Icons.fingerprint),
                        label: const Text('Unlock with biometrics'),
                      ),
                    if (state.error case final error?) ...[
                      const SizedBox(height: 12),
                      Text(
                        error,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: LedgerTheme.expense),
                      ),
                    ],
                    TextButton(
                      onPressed: () => SystemNavigator.pop(),
                      child: const Text('Close app'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
