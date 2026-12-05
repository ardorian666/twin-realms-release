# Android release

Use one permanent signing key for direct APK distribution. Keep the keystore and
passwords private and backed up, outside the Git repository. The ignored file
android/key.properties should contain storeFile, storePassword, keyAlias and
keyPassword. Use an absolute storeFile path with forward slashes on Windows, or
a path relative to the android directory. Never commit the properties file.

From the project directory:

    flutter pub get
    flutter test
    flutter build apk --release --target-platform android-arm64
    apksigner verify --verbose --print-certs build/app/outputs/flutter-apk/app-release.apk

Without android/key.properties the release output is unsigned and must not be
distributed. Verify that the APK uses the expected release certificate, not
Android Debug. Check the packaged version and supported ABI, clean-install the
exact APK on a compatible device, and test updating over the last public build.
Android will not update an existing debug-signed installation with a differently
signed APK; export any needed VPN profiles before uninstalling a test build.
Upload the verified APK as a GitHub Release asset, not as a Git commit.

## VPN data and device checks

The pinned sing_box 1.0.0 Android plugin persists the last native configuration
as unencrypted JSON in the app-private files directory when connecting. The
configuration can include WireGuard private keys. The Flutter profile store is
separate and uses secure storage. Android manifest backup is disabled, but this
is not full encryption at rest. Do not claim that all cached VPN keys are
encrypted. Test with disposable profiles and use the checks in TEST_PLAN.md
before recommending the app for sensitive traffic.

Keep the GPL notice and verify that the source offered alongside an APK
corresponds to that build, including the bundled native dependency. Do not
reuse a tag that points at the older debug-signing build configuration.
