import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/ledger_theme.dart';

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});
  static const sections = {
    'Account and financial records': 'Cuan sends your account details, financial accounts, and transactions to its servers to sign you in, sync records, and generate summaries.',
    'Assistant and voice': 'Your messages go to Cuan and may be processed by an AI provider. Device speech services may send audio for transcription. Never include passwords, PINs, or verification codes.',
    'On-device data': 'Sessions, drafts, and preferences stay on this device. Attached receipt photos are encrypted locally. ML Kit scans text on your device. Drafts and photos are excluded from server backups.',
    'Display, printing, and exports': 'If enabled, your widget displays balances outside Cuan. Printed receipts go to the selected printer or Android print service. Plain JSON, PDF, and Excel exports are unprotected. Share only with trusted recipients.',
    'Notifications and permissions': 'Notifications use a device token when Firebase is configured and notifications are enabled. Bluetooth access lists paired printers and sends receipts to the selected one. The operating system handles biometric checks. Manage permissions in Android settings.',
    'Data controls': 'Use Settings to export data, manage access, and request account deletion. Uninstalling Cuan does not delete your server account. Contact support@cuan.app about storage, deletion, or data use.',
  };
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Privacy policy')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        for (final section in sections.entries) ...[
          Text(section.key, style: LedgerTheme.headlineMedium),
          const SizedBox(height: 6),
          Text(section.value),
          const SizedBox(height: 20),
        ],
        OutlinedButton(
          onPressed: () async {
            try {
              if (await launchUrl(
                Uri(
                  scheme: 'mailto',
                  path: 'support@cuan.app',
                  query: 'subject=Privasi%20Cuan',
                ),
              ))
                return;
            } catch (_) {}
            if (context.mounted)
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Email support@cuan.app from your email app.'),
                ),
              );
          },
          child: const Text('Contact support'),
        ),
      ],
    ),
  );
}
