import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:async';
import 'dart:convert';

import '../../../config/api_constants.dart';
import '../../../config/app_config.dart';
import '../../../models/address.dart' as app_address;
import '../../../models/menu_item.dart';
import '../../../models/restaurant.dart';
import '../../../providers/cart_provider.dart';
import '../../../services/api_service.dart';
import '../../../services/location_service.dart';
import '../../../theme/zigro_theme.dart';
import '../../../widgets/common/app_cached_image.dart';
import '../../../widgets/customer/location_picker_sheet.dart';
import '../../../widgets/customer/restaurant_card.dart';

part 'grocery_home_screen.dart';
part 'grocery_categories_screen.dart';
part 'grocery_category_products_screen.dart';
part 'grocery_brand_products_screen.dart';
part 'grocery_product_grid_screen.dart';
part 'grocery_store_detail_screen.dart';
part 'grocery_product_card.dart';
part 'grocery_product_detail_screen.dart';

const _groceryGreen = Color(0xFF138A36);

ThemeData _groceryTheme(BuildContext context) {
  final base = Theme.of(context);
  final text = base.textTheme;
  TextStyle? weighted(TextStyle? style, FontWeight weight) =>
      style?.copyWith(fontWeight: weight);

  return base.copyWith(
    textTheme: text.copyWith(
      displayLarge: weighted(text.displayLarge, FontWeight.w800),
      displayMedium: weighted(text.displayMedium, FontWeight.w800),
      displaySmall: weighted(text.displaySmall, FontWeight.w800),
      headlineLarge: weighted(text.headlineLarge, FontWeight.w800),
      headlineMedium: weighted(text.headlineMedium, FontWeight.w800),
      headlineSmall: weighted(text.headlineSmall, FontWeight.w800),
      titleLarge: weighted(text.titleLarge, FontWeight.w800),
      titleMedium: weighted(text.titleMedium, FontWeight.w800),
      titleSmall: weighted(text.titleSmall, FontWeight.w800),
      bodyLarge: weighted(text.bodyLarge, FontWeight.w400),
      bodyMedium: weighted(text.bodyMedium, FontWeight.w400),
      bodySmall: weighted(text.bodySmall, FontWeight.w300),
      labelLarge: weighted(text.labelLarge, FontWeight.w800),
      labelMedium: weighted(text.labelMedium, FontWeight.w400),
      labelSmall: weighted(text.labelSmall, FontWeight.w300),
    ),
  );
}

Widget _groceryThemed(BuildContext context, Widget child) =>
    Theme(data: _groceryTheme(context), child: child);

const List<String> _groceryMediaKeys = <String>[
  'animation_url',
  'lottie_url',
  'json_url',
  'media_url',
  'asset_url',
  'webp_url',
  'hero_image',
  'image_url',
  'image',
  'banner_image',
  'logo_image',
  'logo',
  'photo',
];

String _resolveGroceryMediaUrl(String rawValue) {
  final value = rawValue.trim();
  if (value.isEmpty || value == 'null') return '';
  if (value.startsWith('{') || value.startsWith('[')) return '';
  if (value.startsWith('http://') ||
      value.startsWith('https://') ||
      value.startsWith('assets/')) {
    return value;
  }

  final apiUri = Uri.parse(AppConfig.apiBaseUrl);
  final port = apiUri.hasPort ? ':${apiUri.port}' : '';
  final origin = '${apiUri.scheme}://${apiUri.host}$port';
  final normalized = value.startsWith('/') ? value.substring(1) : value;

  if (normalized.startsWith('storage/')) return '$origin/$normalized';
  if (normalized.startsWith('uploads/') ||
      normalized.startsWith('banners/') ||
      normalized.startsWith('menu_items/') ||
      normalized.startsWith('restaurants/') ||
      normalized.startsWith('categories/') ||
      normalized.startsWith('global-categories/')) {
    return '$origin/storage/$normalized';
  }
  if (value.startsWith('/')) return '$origin/$normalized';
  return '$origin/storage/$normalized';
}

bool _isGroceryLottieUrl(String url) {
  final normalized = url.trim().toLowerCase();
  if (normalized.isEmpty) return false;
  final uri = Uri.tryParse(normalized);
  final path = uri?.path.toLowerCase() ?? normalized.split('?').first;
  final filename = path.split('/').last;
  final format = uri?.queryParameters['format']?.toLowerCase();
  final type = uri?.queryParameters['type']?.toLowerCase();

  return filename.endsWith('.json') ||
      path.contains('.json/') ||
      normalized.contains('.json') ||
      normalized.contains('.txt') ||
      format == 'json' ||
      type == 'lottie' ||
      normalized.contains('lottie') ||
      normalized.contains('animation');
}

String _resolveGroceryLottieUrl(dynamic item) {
  if (item is! Map) return '';

  for (final key in _groceryMediaKeys) {
    final value = item[key];
    if (value is String &&
        value.trim().isNotEmpty &&
        _isGroceryLottieUrl(value)) {
      return _resolveGroceryMediaUrl(value);
    }
  }
  return '';
}

bool _isGroceryLottieItem(dynamic item) {
  if (item is! Map) return false;

  final mediaType = item['media_type']?.toString().trim().toLowerCase();
  if (mediaType == 'lottie' ||
      mediaType == 'animation' ||
      mediaType == 'json') {
    return true;
  }

  final type = item['type']?.toString().trim().toLowerCase();
  if (type == 'lottie' || type == 'animation' || type == 'json') return true;

  final format = item['format']?.toString().trim().toLowerCase();
  if (format == 'json') return true;

  return _resolveGroceryLottieUrl(item).isNotEmpty;
}

Widget _groceryBannerMedia(
  String? mediaUrl, {
  Map<String, dynamic>? item,
  BoxFit fit = BoxFit.cover,
  Widget? fallback,
}) {
  final errorWidget = fallback ?? const SizedBox.shrink();
  final lottieUrl = item == null ? '' : _resolveGroceryLottieUrl(item);
  final imageUrl = mediaUrl == null ? '' : _resolveGroceryMediaUrl(mediaUrl);
  final effectiveUrl = lottieUrl.isNotEmpty ? lottieUrl : imageUrl;
  if (effectiveUrl.isEmpty) return errorWidget;

  final isLottie = lottieUrl.isNotEmpty ||
      (item != null && _isGroceryLottieItem(item)) ||
      _isGroceryLottieUrl(effectiveUrl);
  if (isLottie) {
    if (effectiveUrl.startsWith('assets/')) {
      return Lottie.asset(
        effectiveUrl,
        fit: BoxFit.contain,
        repeat: true,
        frameRate: FrameRate.max,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) => errorWidget,
      );
    }
    return Lottie.network(
      effectiveUrl,
      fit: BoxFit.contain,
      repeat: true,
      frameRate: FrameRate.max,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, __, ___) => errorWidget,
    );
  }

  return AppCachedImage(
    imageUrl: imageUrl,
    fit: fit,
    errorBuilder: (_, __, ___) => errorWidget,
  );
}
