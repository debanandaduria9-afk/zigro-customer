// lib/config/app_config.dart
import 'package:flutter/material.dart';

class AppConfig {
  static const String appRole = String.fromEnvironment(
    'APP_ROLE',
    defaultValue: 'customer',
  );
  static const String appPackageName = String.fromEnvironment(
    'APP_PACKAGE_NAME',
    defaultValue: 'com.zigro.customer',
  );

  static const String appName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'Zigro',
  );
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://zigro.in/api',
  );
  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: 'AIzaSyBkyF-2YV9AdBZVWBWdebOv60i9PCf0Aro',
  );
  static const Color primaryColor = Color(0xFF0A9443);
  static const Color secondaryColor = Color(0xFF282C3F);
  static const Color backgroundColor = Color(0xFFF8F8F8);
  
  static const String walletMoneyLabel = '$appName Money';

  // Firebase Config (if using)
  static const String firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: '',
  );
  static const String firebaseWebVapidKey = String.fromEnvironment(
    'FIREBASE_WEB_VAPID_KEY',
    defaultValue: '',
  );

  static const String appsFlyerDevKey = String.fromEnvironment(
    'APPSFLYER_DEV_KEY',
    defaultValue: '4wDuAPLmyp6yg5GGCaqq9i',
  );
  static const String appsFlyerAppId = String.fromEnvironment(
    'APPSFLYER_APP_ID',
    defaultValue: 'com.zigro.customer',
  );
  static const String appsFlyerOneLinkId = String.fromEnvironment(
    'APPSFLYER_ONELINK_ID',
    defaultValue: 'HZOC',
  );
  static const String appsFlyerOneLinkDomain = String.fromEnvironment(
    'APPSFLYER_ONELINK_DOMAIN',
    defaultValue: '',
  );
  static const bool appsFlyerDebug = bool.fromEnvironment(
    'APPSFLYER_DEBUG',
    defaultValue: false,
  );

  static const String supportPhone = String.fromEnvironment(
    'SUPPORT_PHONE',
    defaultValue: '+919279380225',
  );
  static const String supportEmail = String.fromEnvironment(
    'SUPPORT_EMAIL',
    defaultValue: 'support@example.com',
  );

  static bool get isCustomerApp => appRole == 'customer';
  static bool get isRestaurantApp => appRole == 'restaurant';
  static bool get isDriverApp => appRole == 'driver';
  static bool get isRoleLocked => appRole != 'all';
}
