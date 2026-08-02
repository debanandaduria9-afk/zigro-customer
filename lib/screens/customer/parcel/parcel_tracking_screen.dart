part of 'parcel.dart';

class ParcelTrackingPage extends StatelessWidget {
  const ParcelTrackingPage({super.key, this.showBack = false, this.orderId});

  final bool showBack;
  final int? orderId;

  @override
  Widget build(BuildContext context) {
    if (orderId == null) {
      return const _ParcelScaffold(
        title: 'Track Parcel',
        showBack: true,
        child: Center(
          child: _ParcelEmptyState(message: 'Select a parcel booking to track.'),
        ),
      );
    }

    return _ParcelScaffold(
      title: 'Track Parcel',
      showBack: showBack,
      actions: const [
        Text('Help', style: TextStyle(color: _parcelPurple, fontWeight: FontWeight.w800)),
        SizedBox(width: 16),
      ],
      child: FutureBuilder<Map<String, dynamic>?>(
        future: _fetchParcelTracking(orderId!),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData) {
            return const Center(
              child: _ParcelEmptyState(message: 'Tracking details are not available.'),
            );
          }
          final data = snapshot.data!;
          final order = data['order'] is Map
              ? Map<String, dynamic>.from(data['order'] as Map)
              : <String, dynamic>{};
          final status = order['status']?.toString() ?? 'pending';

          final driver = order['driver'] is Map
              ? Map<String, dynamic>.from(order['driver'] as Map)
              : <String, dynamic>{};
          final parcel = order['parcel'] is Map
              ? Map<String, dynamic>.from(order['parcel'] as Map)
              : <String, dynamic>{};
          final pickup = parcel['pickup_address'] is Map
              ? Map<String, dynamic>.from(parcel['pickup_address'] as Map)
              : <String, dynamic>{};
          final drop = parcel['drop_address'] is Map
              ? Map<String, dynamic>.from(parcel['drop_address'] as Map)
              : <String, dynamic>{};
          final mapLat = _parcelAmount(drop['latitude'] ?? pickup['latitude']).toDouble();
          final mapLng = _parcelAmount(drop['longitude'] ?? pickup['longitude']).toDouble();

          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
            children: [
              _ParcelTrackingHero(
                status: status,
                statusText: data['status_text']?.toString() ?? 'Parcel status updated',
                orderId: '${order['order_number'] ?? order['id']}',
              ),
              const SizedBox(height: 12),
              _ParcelMockMap(
                label: 'Live route',
                lat: mapLat == 0 ? null : mapLat,
                lng: mapLng == 0 ? null : mapLng,
              ),
              const SizedBox(height: 18),
              _ParcelProgress(
                labels: const ['Booked', 'Assigned', 'Picked Up', 'Delivered'],
                active: _parcelStatusStep(status),
              ),
              const SizedBox(height: 18),
              if (driver.isNotEmpty) ...[
                _ParcelCard(
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: const Color(0xFFFFF4CC),
                        child: Text(
                          (driver['name']?.toString().isNotEmpty == true
                                  ? driver['name'].toString()[0]
                                  : 'D')
                              .toUpperCase(),
                          style: const TextStyle(
                            color: _parcelText,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              driver['name']?.toString() ?? 'Driver assigned',
                              style: const TextStyle(
                                color: _parcelText,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              driver['phone']?.toString() ?? 'Arriving shortly',
                              style: const TextStyle(color: _parcelMuted),
                            ),
                          ],
                        ),
                      ),
                      const Text('4.8 ★', style: TextStyle(color: _parcelGreen, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (parcel['pickup_otp'] != null &&
                  !const ['picked_up', 'on_the_way', 'delivered'].contains(status)) ...[
                _ParcelOtpStrip(
                  label: 'Pickup OTP',
                  otp: parcel['pickup_otp'].toString(),
                  caption: 'Share this with the driver at pickup',
                ),
                const SizedBox(height: 12),
              ],
              if (parcel['delivery_otp'] != null &&
                  const ['picked_up', 'on_the_way'].contains(status)) ...[
                _ParcelOtpStrip(
                  label: 'Delivery OTP',
                  otp: parcel['delivery_otp'].toString(),
                  caption: 'Share this at the destination',
                ),
                const SizedBox(height: 12),
              ],
              _ParcelInfoCard(title: 'Current Status', value: status.replaceAll('_', ' ')),
              const SizedBox(height: 12),
              if (status == 'delivered')
                FilledButton(
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(
                      builder: (_) => ParcelSuccessPage(booking: order),
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: _parcelYellow,
                    foregroundColor: _parcelText,
                  ),
                  child: const Text('View delivery success'),
                ),
            ],
          );
        },
      ),
    );
  }
}

Future<Map<String, dynamic>?> _fetchParcelTracking(int orderId) async {
  final response = await ApiService().get(ApiConstants.parcelOrderTrack(orderId));
  if (response is Map && response['success'] == true && response['data'] is Map) {
    return Map<String, dynamic>.from(response['data'] as Map);
  }
  return null;
}

int _parcelStatusStep(String status) {
  return switch (status) {
    'assigned' || 'accepted' || 'confirmed' => 2,
    'picked_up' => 3,
    'on_the_way' => 3,
    'delivered' => 4,
    _ => 1,
  };
}

class _ParcelTrackingHero extends StatelessWidget {
  const _ParcelTrackingHero({
    required this.status,
    required this.statusText,
    required this.orderId,
  });

  final String status;
  final String statusText;
  final String orderId;

  @override
  Widget build(BuildContext context) {
    final searching = status == 'pending' || status == 'payment_pending';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _parcelLine),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            height: 170,
            child: Stack(
              alignment: Alignment.center,
              children: [
                for (final size in const [156.0, 116.0, 76.0])
                  Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFFFF4CC), width: 2),
                    ),
                  ),
                Container(
                  width: 58,
                  height: 58,
                  decoration: const BoxDecoration(
                    color: _parcelYellow,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(8),
                  child: const _ParcelBoxIllustration(size: 42),
                ),
              ],
            ),
          ),
          Text(
            searching ? 'Searching Driver' : statusText,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _parcelText,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            searching
                ? 'Finding the best driver for your parcel'
                : 'Booking ID $orderId',
            textAlign: TextAlign.center,
            style: const TextStyle(color: _parcelMuted, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _ParcelOtpStrip extends StatelessWidget {
  const _ParcelOtpStrip({
    required this.label,
    required this.otp,
    required this.caption,
  });

  final String label;
  final String otp;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return _ParcelCard(
      child: Column(
        children: [
          Text(label, style: const TextStyle(color: _parcelText, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: otp
                .split('')
                .map((digit) => Container(
                      width: 42,
                      height: 46,
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _parcelLine),
                      ),
                      child: Text(
                        digit,
                        style: const TextStyle(
                          color: _parcelText,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 8),
          Text(caption, textAlign: TextAlign.center, style: const TextStyle(color: _parcelMuted)),
        ],
      ),
    );
  }
}

