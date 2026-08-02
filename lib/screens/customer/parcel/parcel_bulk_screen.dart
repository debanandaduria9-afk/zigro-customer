part of 'parcel.dart';

class ParcelBulkBookingPage extends StatelessWidget {
  const ParcelBulkBookingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _ParcelScaffold(
      title: 'Bulk Booking',
      showBack: true,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 28, 18, 24),
        children: [
          const Center(child: _ParcelBoxIllustration(size: 124)),
          const SizedBox(height: 24),
          const Text(
            'Send multiple parcels at once',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _parcelText,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Bulk upload is not enabled by admin yet. Create real parcel bookings one at a time.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _parcelMuted, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 26),
          FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ParcelPickupStep()),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: _parcelPurple,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
            ),
            child: const Text('Send Parcel'),
          ),
        ],
      ),
    );
  }
}

