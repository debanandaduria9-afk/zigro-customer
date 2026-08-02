# Walkthrough - Zigro Rebranding and Package Update

The Customer Flutter app has been rebranded to **Zigro**, and the Android/iOS identifiers have been updated to `com.zigro.customer`.

## Changes Summary

### 1. Brand Identity
- **App Name:** Updated to "Zigro" in `lib/config/app_config.dart` and `AndroidManifest.xml`.
- **Localization:** Performed a global find-and-replace of "Renjo" to "Zigro" across all 3500+ translation strings in `assets/i18n/`.
- **UI Components:** Renamed `Renjo_theme.dart` to `zigro_theme.dart` and `Renjo_restaurant_card.dart` to `zigro_restaurant_card.dart`. Updated all internal Dart imports.
- **Class Names:** Updated `RenjoHomeScreen` to `ZigroHomeScreen` and `RenjoRestaurantCard` to `ZigroRestaurantCard`.

### 2. Android Configuration
- **Package Name:** Updated `applicationId` and `namespace` to `com.zigro.customer` in `build.gradle.kts`.
- **Source Structure:** Refactored Kotlin source directory from `com/swaadsathi/customer/` to `com/zigro/customer/`.
- **Kotlin Code:** Updated package declarations and platform channel identifiers (e.g., `com.zigro.customer/order_audio`).
- **Deep Links:** Updated intent filters in `AndroidManifest.xml` to use `Zigro://` scheme and `zigro.in` host.
- **Foreground Service:** Updated notification title to "Zigro is online".

### 3. iOS Configuration
- **Bundle ID:** Updated `PRODUCT_BUNDLE_IDENTIFIER` to `com.zigro.customer` in the Xcode project file.
- **App Titles:** Updated `CFBundleDisplayName` and `CFBundleName` to "Zigro" in `Info.plist`.

### 4. Metadata & Misc
- **Pubspec:** Updated package name to `zigro_customer` and description.
- **README:** Updated project documentation branding.
- **Gradle Properties:** Updated `SUPPORT_EMAIL` to `info@zigro.in`.

## Critical Next Steps

> [!IMPORTANT]
> **Firebase Update:** Since the `applicationId` changed, the existing `google-services.json` and `GoogleService-Info.plist` are now invalid. You MUST:
> 1. Go to the [Firebase Console](https://console.firebase.google.com/).
> 2. Add a new Android/iOS app with package name `com.zigro.customer`.
> 3. Download the new config files and replace them in the project.

> [!TIP]
> Run `flutter clean` and `flutter pub get` before your next build to ensure all structural changes are recognized by the build system.
