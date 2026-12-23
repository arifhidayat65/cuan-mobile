# Cuan Privacy Policy

Effective December 23, 2026. This policy covers the Cuan Android app and its account services. The Cuan project is maintained on GitHub by [arifhidayat65](https://github.com/arifhidayat65).

## Your account and financial records

Cuan uses the name, email address and authentication information you provide to create your account, sign you in and manage access. Session and device information helps you identify signed-in devices and revoke access. When you sync, Cuan sends your financial records over HTTPS to its backend hosted on Cloudflare. Records can include account names, balances, transaction amounts, dates, categories, notes, budgets, debts and savings goals. Cuan uses them to maintain your ledger, calculate summaries and show reports.

## Optional features

- **Assistant.** External AI processing is paused. The assistant cannot answer new requests. Your existing chat history remains available. Before the pause, Cuan sent your message, recent conversation, category labels, financial account names and types, and time zone through OpenRouter to NVIDIA Nemotron 3 Super. Results of requested actions can include transaction details and summaries. The [free endpoint terms](https://openrouter.ai/nvidia/nemotron-3-super-120b-a12b%3Afree/pricing) state that NVIDIA logs sessions for security and product improvement. Avoid using the assistant with personal or confidential information, including sensitive account names or prior messages. You can enter transactions manually. Voice entry uses your device's speech service, which may send audio for transcription.
- **Receipts.** Local text recognition uses ML Kit on the device. Attached receipt photos are encrypted in app storage. Server-assisted scanning is paused. Before the pause, a server-assisted scan sent the selected image to the backend and its vision service to extract transaction details. Original photos in your gallery remain under your control.
- **Printing and exports.** When you print, the selected printer or Android print service receives the receipt details. When you export or share a report, the destination you choose receives that file. Ordinary PDF, spreadsheet and JSON exports can be read by anyone with access to the file. Password-protected backups require the password you set.
- **Device features.** Android handles biometric authentication. Bluetooth access lets you select a paired printer. An enabled home-screen widget may display financial information outside the app. Push notifications use a device token processed by Firebase Cloud Messaging when configured and enabled. You can manage permissions in Android Settings.

## Storage and account deletion

Synced records are stored with your account so they remain available across sessions. Offline drafts and local receipt attachments are stored separately on your device. Use **Settings → Account security → Delete Cuan account** to request deletion of your account and associated records. Follow the identity verification prompts. Uninstalling the app alone leaves the server account active.

Deleting your account removes your profile and linked records from the active database, including sessions, transactions, financial accounts, budgets, savings goals, debts and chat history. For help outside the app, use the contact option below.

Cloudflare's [D1 recovery history](https://developers.cloudflare.com/d1/reference/time-travel/) can retain earlier database states for up to 30 days on paid plans or 7 days on the free plan. [Workers Logs](https://developers.cloudflare.com/workers/observability/logs/workers-logs/) has a maximum retention period of 7 days when enabled. These windows apply only to those Cloudflare services. Separate encrypted administrative exports and AI provider logs may persist longer. Their expiration periods are unconfirmed. Manage your own exported files, gallery photos and copies shared with other recipients separately.

## Contact the developer

For a private request, open the Cuan listing in Google Play, select **App support** and email the developer from the address linked to your account. Use the subject **Delete my Cuan account** for account deletion. To delete individual transactions without closing your account, open the transaction in Cuan, select **Delete** and confirm. You can also request removal of specific records by email. Never email passwords or verification codes.

For general questions, [contact the Cuan maintainer](https://github.com/arifhidayat65/cuan-mobile/issues/new). GitHub issues are public. Use only a general request such as “Please provide a private channel for a Cuan account deletion request.” Share account identifiers only after arranging a private channel. Never post financial records, passwords, verification codes or backup files in an issue.
