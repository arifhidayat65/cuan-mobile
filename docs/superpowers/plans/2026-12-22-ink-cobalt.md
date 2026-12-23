# Cuan Ink & Cobalt Implementation Plan

**Goal** Apply the approved ink, warm paper, cobalt, green and brick palette to both modes without changing navigation.
**Architecture** LedgerTheme provides pairs by mode. Hero foregrounds have their own fixed contrast. Flutter Material and ThemeCubit carry changes through existing screens.
**Tech Stack** Flutter 3.50.3, Dart, Material UI.
**Spec** DESIGN.md

## Global constraints
Preserve transaction logic and session isolation. No uploading source or app data. Keep existing typography and layouts.
## Review focus
Test normal text, tinted chat, hero captions, financial signs and disabled controls in both modes.

- [x] Run flutter test test/theme_hierarchy_test.dart and reproduce insufficient contrast.
- [x] Update lib/core/theme/ledger_theme.dart and dependent views. Check surface pairs at 4.5:1 and chart bars at 3:1.
- [x] Confirm theme switching, both transaction signs, analyzer, full suite and Android build. Verify signing and document any release blockers.

## Verification
126 tests passed, analyzer clean, debug APK signature verified. Android API 31 onboarding and empty login validation checked. One first-launch ANR followed by three successful cold starts. Release timing, upload signing, Firebase delivery and authenticated backend flows remain unverified.
