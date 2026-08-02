import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/api_constants.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../models/address.dart' as app_address;
import '../../../models/user.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/api_service.dart';
import '../../../services/flexible_order_payment_service.dart';
import '../../../services/location_service.dart';
import '../../../utils/currency_utils.dart';
import '../../../widgets/customer/banner_carousel.dart';
import '../map_picker_screen.dart';

part 'parcel_data.dart';
part 'parcel_service_screen.dart';
part 'parcel_home_screen.dart';
part 'parcel_details_screen.dart';
part 'parcel_pickup_screen.dart';
part 'parcel_drop_screen.dart';
part 'parcel_review_screen.dart';
part 'parcel_payment_screen.dart';
part 'parcel_success_screen.dart';
part 'parcel_bookings_screen.dart';
part 'parcel_tracking_screen.dart';
part 'parcel_rate_screen.dart';
part 'parcel_offers_screen.dart';
part 'parcel_bulk_screen.dart';
part 'parcel_help_screen.dart';
part 'parcel_widgets.dart';

ThemeData _parcelTheme(BuildContext context) {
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

Widget _parcelThemed(BuildContext context, Widget child) =>
    Theme(data: _parcelTheme(context), child: child);

num _parcelAmount(dynamic value) {
  if (value is num) return value;
  return num.tryParse(value?.toString() ?? '') ?? 0;
}
