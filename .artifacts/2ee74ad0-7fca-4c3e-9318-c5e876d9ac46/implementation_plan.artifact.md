# Implementation Plan - Zigro Branding and Package Name Update

This plan outlines the steps to rebrand the Customer app to "Zigro" and update its Android package name to `com.zigro.customer`.

## User Review Required

> [!IMPORTANT]
> Changing the Android package name (`applicationId`) will require a new Firebase project configuration or adding a new Android app to your existing Firebase project. You will need to download a new `google-services.json` and replace the current one. I will update the code to use the new package name, but the Firebase connection may break until the new JSON is provided.

> [!WARNING]
> I will be renaming directories in the Android source folder. This is a structural change. I will also be performing a global find-and-replace for "Renjo" (case-insensitive) in the `customer` module, focusing on visible strings and configuration.

## Proposed Changes

### 1. Brand Name Update ("Renjo" -> "Zigro")

#### [MODIFY] [app_config.dart](file:///E:/debanada/LocalGo_V2.0.2/customer/lib/config/app_config.dart)
- Update `appName` default value to `"Zigro"`.
- Update `appPackageName` default value to `"com.zigro.customer"`.

#### [MODIFY] Localization Files
- Update all occurrences of "Renjo" to "Zigro" in:
  - `assets/i18n/en.json`
  - `assets/i18n/hi.json` (and other languages if applicable)

#### [MODIFY] [OrderAlertForegroundService.kt](file:///E:/debanada/LocalGo_V2.0.2/customer/android/app/src/main/kotlin/com/swaadsathi/customer/OrderAlertForegroundService.kt)
- Update notification title from `"renjo is online"` to `"Zigro is online"`.
- Update `CHANNEL_ID` if appropriate (e.g., `"zigro_order_listener"`).

### 2. Package Name Update (`com.example.customer` -> `com.zigro.customer`)

#### [MODIFY] [pubspec.yaml](file:///E:/debanada/LocalGo_V2.0.2/customer/pubspec.yaml)
- Rename package to `zigro_customer`.

#### [MODIFY] [build.gradle.kts](file:///E:/debanada/LocalGo_V2.0.2/customer/android/app/build.gradle.kts)
- Update `namespace` to `"com.zigro.customer"`.
- Update `applicationId` to `"com.zigro.customer"`.
- Update `manifestPlaceholders["APPSFLYER_ONELINK_DOMAIN"]` fallback to `"Zigro.onelink.me"`.

#### [MODIFY] [AndroidManifest.xml](file:///E:/debanada/LocalGo_V2.0.2/customer/android/app/src/main/AndroidManifest.xml)
- Update `android:label` to `"Zigro"`.
- Update deep link schemes:
  - `android:scheme="Renjo"` -> `android:scheme="Zigro"`
  - `android:host="Renjo.in"` -> `android:host="zigro.in"`

#### [RENAME] Android Source Structure
- Move files from `android/app/src/main/kotlin/com/swaadsathi/customer/` to `android/app/src/main/kotlin/com/zigro/customer/`.
- Update `package` declaration in:
  - `MainActivity.kt`
  - `AssistantLiveAudioBridge.kt`
  - `OrderAlertForegroundService.kt`
- Update all `com.example.customer` strings in these files to `com.zigro.customer`.

### 3. iOS Configuration

#### [MODIFY] [project.pbxproj](file:///E:/debanada/LocalGo_V2.0.2/customer/ios/Runner.xcodeproj/project.pbxproj)
- Update `PRODUCT_BUNDLE_IDENTIFIER` to `com.zigro.customer`.

#### [MODIFY] [Info.plist](file:///E:/debanada/LocalGo_V2.0.2/customer/ios/Runner/Info.plist)
- Update `CFBundleName` and `CFBundleDisplayName` (if hardcoded) to `"Zigro"`.

## Verification Plan

### Automated Tests
- Run `flutter pub get`.
- Verify Android build configuration using `grep` to ensure no `com.example.customer` remains in key build files.

### Manual Verification
- Check the app name on the home screen (Android manifest label).
- Verify deep link configuration in the manifest.
