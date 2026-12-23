import 'package:material_ui/material_ui.dart';

import 'paywall_page.dart';
import 'pro_service.dart';

/// Wraps a Pro-only child. If the user is not subscribed, blocks with the
/// [PaywallPage]. Once payment is confirmed, shows the child immediately
/// without any extra rebuild — the [ProService.isPro] notifier handles
/// the state transition.
class ProGate extends StatelessWidget {
  const ProGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ProService.instance.isPro,
      builder: (context, isPro, _) {
        if (isPro) return child;
        return _PaywallGate(child: child);
      },
    );
  }
}

/// Shown instead of the AI screen when the user is not Pro.
/// Tapping the whole area (or using the nav item) pushes [PaywallPage].
class _PaywallGate extends StatelessWidget {
  const _PaywallGate({required this.child});
  final Widget child;

  Future<void> _openPaywall(BuildContext context) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        fullscreenDialog: true,
        builder: (_) => const PaywallPage(),
      ),
    );
    // ProService.isPro notifier triggers a rebuild automatically
    // if payment succeeded — no extra setState needed here.
  }

  @override
  Widget build(BuildContext context) {
    // Show the actual assistant screen blurred + locked, with a prompt
    // overlay — gives users a preview of what they're subscribing to.
    return GestureDetector(
      onTap: () => _openPaywall(context),
      behavior: HitTestBehavior.opaque,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Blurred preview of the child screen.
          IgnorePointer(
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(
                Colors.black.withValues(alpha: 0.55),
                BlendMode.darken,
              ),
              child: child,
            ),
          ),
          // Lock overlay.
          Center(
            child: _LockOverlay(onTap: () => _openPaywall(context)),
          ),
        ],
      ),
    );
  }
}

class _LockOverlay extends StatelessWidget {
  final VoidCallback onTap;
  const _LockOverlay({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 32),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
          decoration: BoxDecoration(
            color: scheme.surface.withValues(alpha: 0.97),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: scheme.outlineVariant,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 32,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 40,
                color: scheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                'Cuan Pro feature',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'The AI Assistant is part of Cuan Pro.\n'
                'Tap to subscribe and unlock it.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onTap,
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: const Text('Get Cuan Pro'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 24, vertical: 14),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                kProPriceUsd,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
