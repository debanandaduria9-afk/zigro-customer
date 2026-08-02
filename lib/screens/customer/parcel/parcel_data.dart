part of 'parcel.dart';

const _parcelYellow = Color(0xFFFFC107);
const _parcelAmber = Color(0xFFFFA000);
const _parcelPurple = _parcelYellow;
const _parcelDeep = _parcelAmber;
const _parcelText = Color(0xFF111827);
const _parcelMuted = Color(0xFF64748B);
const _parcelLine = Color(0xFFE5E7EB);
const _parcelBg = Color(0xFFF8FAFC);
const _parcelGreen = Color(0xFF178A2F);

final _parcelDraft = ParcelBookingDraft();

const _parcelCategories = [
  'Documents',
  'Grocery',
  'Electronics',
  'Clothes',
  'Medicines',
  'Gifts',
  'Small Packages',
  'Others',
];

const _parcelWeightBands = [
  ('0-2', '0-2 kg', '1'),
  ('2-5', '2-5 kg', '3'),
  ('5-10', '5-10 kg', '7'),
  ('10-20', '10-20 kg', '15'),
];

String _parcelWeightForBand(String band) {
  for (final item in _parcelWeightBands) {
    if (item.$1 == band) return item.$3;
  }
  return _parcelWeightBands.first.$3;
}

class ParcelBookingDraft {
  String packageType = 'Documents';
  String weightBand = '0-2';
  String weightKg = '';
  String lengthCm = '';
  String widthCm = '';
  String heightCm = '';
  String content = '';
  String deliveryOption = 'standard';
  String pickupAddress = '';
  String pickupCity = '';
  String pickupLat = '';
  String pickupLng = '';
  String dropAddress = '';
  String dropCity = '';
  String dropLat = '';
  String dropLng = '';
  String receiverName = '';
  String receiverPhone = '';
  String paymentMethod = 'cod';
  String packageValue = '';
  String specialInstruction = '';
  bool isFragile = false;
  bool insuranceRequested = false;

  Map<String, dynamic> toPayload() => {
        'package_type': packageType,
        'weight_band': weightBand,
        'weight_kg': double.tryParse(weightKg) ?? 0,
        'length_cm': double.tryParse(lengthCm),
        'width_cm': double.tryParse(widthCm),
        'height_cm': double.tryParse(heightCm),
        'content': content,
        'delivery_option': deliveryOption,
        'pickup_address': pickupAddress,
        'pickup_city': pickupCity,
        'pickup_lat': double.tryParse(pickupLat),
        'pickup_lng': double.tryParse(pickupLng),
        'drop_address': dropAddress,
        'drop_city': dropCity,
        'drop_lat': double.tryParse(dropLat),
        'drop_lng': double.tryParse(dropLng),
        'receiver_name': receiverName,
        'receiver_phone': receiverPhone,
        'payment_method': paymentMethod,
        'package_value': double.tryParse(packageValue),
        'special_instruction': specialInstruction,
        'is_fragile': isFragile,
        'insurance_requested': insuranceRequested,
      };
}

