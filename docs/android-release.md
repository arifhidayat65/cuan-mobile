# Android release checks

Use JDK 21 for the Gradle daemon. Keep the Android Java and Kotlin bytecode target at 17.
Android Lint in this toolchain can stop in JavaDocParser on an older runtime.
Check the daemon JVM with `android/gradlew.bat -p android --version`.

1. Run `flutter pub get`, `flutter analyze --no-pub` and `flutter test --no-pub`.
2. Confirm the application ID, build number in pubspec.yaml and intended Play track. For push notifications, supply the Android Firebase configuration for that application ID in android/app/google-services.json before building.
3. Supply android/key.properties with storeFile and keyAlias. The file and keystore must remain outside version control. Use CUAN_UPLOAD_PASSWORD in the build process environment for a keystore and key sharing the same password. Existing storePassword and keyPassword entries are supported if the environment variable is absent.
4. Build with `flutter build appbundle --release --no-pub` using a JDK 21 Gradle daemon. For the local Windows signing setup, use the protected build script instead. When using Gradle directly, synchronize flutter.versionName and flutter.versionCode in android/local.properties with pubspec.yaml first.
5. Verify the AAB with jarsigner and bundletool validate. Match its SHA-256 certificate fingerprint to the upload certificate. Inspect the generated APK manifest, native library alignment and signing certificate.
6. Test a fresh install and an update. Measure cold start separately from time to usable content. Exercise onboarding, network failure, session restoration, biometric lock, account switching, transactions and push notification delivery with test accounts.
7. Use an internal Play track to check Play signing, device compatibility and pre-launch reports before public rollout. A sideloaded APK signed with the upload key may require removal before installing a Play-signed build. Preserve any unsynced data first.
