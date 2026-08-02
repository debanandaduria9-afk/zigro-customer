part of 'parcel.dart';

class ParcelBookingsPage extends StatefulWidget {
  const ParcelBookingsPage({super.key});

  @override
  State<ParcelBookingsPage> createState() => _ParcelBookingsPageState();
}

class _ParcelBookingsPageState extends State<ParcelBookingsPage> {
  int _selectedTab = 0;

  @override
  Widget build(BuildContext context) {
    return _ParcelScaffold(
      title: 'My Bookings',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        children: [
          _ParcelTabs(
            items: const ['All', 'Ongoing', 'Completed', 'Cancelled'],
            selectedIndex: _selectedTab,
            onSelected: (index) => setState(() => _selectedTab = index),
          ),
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
              final filteredBookings = _filterBookings(bookings);
              if (filteredBookings.isEmpty) {
                return const _ParcelEmptyState(message: 'No parcel bookings yet.');
              }
              return Column(
                children: filteredBookings
                    .map((booking) => _ParcelBookingCard.fromBooking(booking))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _filterBookings(List<Map<String, dynamic>> bookings) {
    if (_selectedTab == 0) return bookings;

    return bookings.where((booking) {
      final status = booking['status']?.toString().toLowerCase() ?? 'pending';
      if (_selectedTab == 1) {
        return !['delivered', 'cancelled'].contains(status);
      }
      if (_selectedTab == 2) return status == 'delivered';
      return status == 'cancelled';
    }).toList();
  }
}
