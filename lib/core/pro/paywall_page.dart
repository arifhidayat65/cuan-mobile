import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/ledger_theme.dart';
import '../widgets/border_beam.dart';
import 'pro_service.dart';

/// Full-screen paywall shown when a user without Pro tries to open the
/// AI Assistant tab.
///
/// Flow:
///   1. User taps "Subscribe with PayPal".
///   2. App creates a PayPal subscription on the backend and opens the
///      approval URL in an external browser.
///   3. After the user approves, they return to the app and tap
///      "I've completed payment" to trigger server-side verification.
class PaywallPage extends StatefulWidget {
  const PaywallPage({super.key});

  @override
  State<PaywallPage> createState() => _PaywallPageState();
}

class _PaywallPageState extends State<PaywallPage> {
  final _pro = ProService.instance;
  bool _busy = false;
  bool _awaitingReturn = false;
  String? _error;

  Future<void> _subscribe() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final url = await _pro.createSubscriptionUrl();
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (mounted) setState(() => _awaitingReturn = true);
      } else {
        setState(() => _error = 'Could not open PayPal. Please try again.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Something went wrong. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmPayment() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Sync with backend — the subscription ID comes from the PayPal
      // return redirect handled server-side, so we just re-check status.
      await _pro.onReturnFromPayPal(null);
      if (mounted && _pro.isPro.value) {
        Navigator.of(context).pop(true);
      } else if (mounted) {
        setState(() =>
            _error = 'Subscription not confirmed yet. '
                'Give it a moment and try again.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Verification failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LedgerTheme.bg,
      appBar: AppBar(
        backgroundColor: LedgerTheme.bg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close, color: LedgerTheme.muted),
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 16),
              // Icon
              BorderBeam(
                size: 72,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: LedgerTheme.surface2,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.auto_awesome,
                    color: LedgerTheme.accent,
                    size: 34,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Cuan Pro',
                style: LedgerTheme.displaySerif(32),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                kProPriceUsd,
                style: LedgerTheme.bodyLarge.copyWith(
                  color: LedgerTheme.accent,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Cancel anytime. No hidden fees.',
                style: LedgerTheme.caption,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              // Feature list
              ..._features.map((f) => _FeatureRow(icon: f.$1, text: f.$2)),
              const SizedBox(height: 36),
              // Error
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: LedgerTheme.expense.withValues(alpha: 0.12),
                    borderRadius:
                        BorderRadius.circular(LedgerTheme.radiusTile),
                    border: Border.all(
                        color: LedgerTheme.expense.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline,
                          color: LedgerTheme.expense, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(_error!,
                            style: LedgerTheme.bodyMedium
                                .copyWith(color: LedgerTheme.expense)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              // CTA button
              if (!_awaitingReturn)
                _PayPalButton(busy: _busy, onPressed: _subscribe)
              else ...[
                _PayPalButton(busy: _busy, onPressed: _subscribe),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _busy ? null : _confirmPayment,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: BorderSide(color: LedgerTheme.accent),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                            LedgerTheme.radiusTile),
                      ),
                    ),
                    child: _busy
                        ? SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: LedgerTheme.accent,
                            ),
                          )
                        : Text(
                            'I\'ve completed payment',
                            style: LedgerTheme.bodyLarge.copyWith(
                              color: LedgerTheme.accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Text(
                'Subscriptions are managed via PayPal. '
                'To cancel, log in to your PayPal account and cancel the subscription.',
                style: LedgerTheme.caption,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  static const _features = [
    (Icons.auto_awesome, 'Chat with AI to record transactions by voice or text'),
    (Icons.insights_outlined, 'Spending insights and financial reports'),
    (Icons.mic, 'Voice input for hands-free tracking'),
    (Icons.flash_on, 'Priority response — no rate limits'),
  ];
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _FeatureRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: LedgerTheme.accentDim,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: LedgerTheme.accent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(text, style: LedgerTheme.bodyMedium),
            ),
          ),
        ],
      ),
    );
  }
}

/// PayPal-branded subscribe button.
class _PayPalButton extends StatelessWidget {
  final bool busy;
  final VoidCallback onPressed;

  const _PayPalButton({required this.busy, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: busy ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF003087), // PayPal Navy
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(LedgerTheme.radiusTile),
          ),
          elevation: 0,
        ),
        child: busy
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                    strokeWidth: 2.5, color: Colors.white),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // PayPal "P" mark — rendered with text since we cannot
                  // bundle the official asset without brand approval.
                  const Text(
                    'Pay',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF009CDE), // PayPal Blue
                      letterSpacing: -0.3,
                    ),
                  ),
                  const Text(
                    'Pal',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF012169), // PayPal Dark Blue
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Subscribe — $kProPriceUsd',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
