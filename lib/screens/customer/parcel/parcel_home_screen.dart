part of 'parcel.dart';

class ParcelHomePage extends StatelessWidget {
  const ParcelHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          const _ParcelHeader(),
          const SizedBox(height: 20),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _fetchServiceBanners('parcel'),
            builder: (context, snapshot) {
              final banners = snapshot.data ?? const <Map<String, dynamic>>[];
              if (banners.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: BannerCarousel(banners: banners),
              );
            },
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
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
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Deliver your parcel',
                            style: TextStyle(
                              color: _parcelText,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 5),
                          Text(
                            'Fast • Safe • Reliable',
                            style: TextStyle(
                              color: _parcelMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const _ParcelBoxIllustration(size: 92),
                  ],
                ),
                const SizedBox(height: 14),
                const _ParcelFeatureRow(
                  icon: Icons.location_on_rounded,
                  title: 'Doorstep Pickup',
                  subtitle: 'We pick from your location',
                ),
                const SizedBox(height: 12),
                const _ParcelFeatureRow(
                  icon: Icons.route_rounded,
                  title: 'Live Tracking',
                  subtitle: 'Track your parcel in real-time',
                ),
                const SizedBox(height: 12),
                const _ParcelFeatureRow(
                  icon: Icons.verified_user_rounded,
                  title: 'Safe Delivery',
                  subtitle: 'Secure and reliable delivery',
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ParcelPickupStep(),
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: _parcelYellow,
                    foregroundColor: _parcelText,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                  child: const Text('Book Parcel Now'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 0.70,
            children: [
              _QuickAction(
                icon: Icons.send_rounded,
                label: 'Send Parcel',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ParcelPickupStep(),
                  ),
                ),
              ),
              _QuickAction(
                icon: Icons.location_on_rounded,
                label: 'Track Parcel',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ParcelBookingsPage(),
                  ),
                ),
              ),
              _QuickAction(
                icon: Icons.calculate_rounded,
                label: 'Rate Calculator',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ParcelRateCalculatorPage(),
                  ),
                ),
              ),
              _QuickAction(
                icon: Icons.inventory_2_rounded,
                label: 'Bulk Booking',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const ParcelBulkBookingPage()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const _ParcelSectionHeader(title: 'Recent Bookings', action: 'See All'),
          const SizedBox(height: 14),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _fetchParcelBookings(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final bookings = snapshot.data ?? const <Map<String, dynamic>>[];
              if (bookings.isEmpty) {
                return const _ParcelEmptyState(message: 'No parcel bookings yet.');
              }
              return Column(
                children: bookings
                    .take(3)
                    .map((booking) => _ParcelBookingCard.fromBooking(booking))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

Future<List<Map<String, dynamic>>> _fetchParcelBookings() async {
  final response = await ApiService().get(ApiConstants.parcelOrders);
  final data = response is Map ? response['data'] : response;
  final items = data is Map && data['data'] is List
      ? data['data'] as List
      : data is List
          ? data
          : const <dynamic>[];
  return items.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
}

Future<List<Map<String, dynamic>>> _fetchServiceBanners(String serviceType) async {
  final response = await ApiService().get(
    '${ApiConstants.bannersByType}/home',
    queryParams: {'service_type': serviceType},
    includeAuth: false,
  );
  final data = response is Map ? response['data'] : null;
  if (data is! List) return const [];
  return data
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList();
}

