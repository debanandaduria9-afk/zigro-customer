part of 'parcel.dart';

class ParcelSuccessPage extends StatelessWidget {
  const ParcelSuccessPage({super.key, required this.booking});

  final Map<String, dynamic> booking;

  @override
  Widget build(BuildContext context) {
    return _parcelThemed(context, Scaffold(
      backgroundColor: const Color(0xFFF1FAF0),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(
                  color: _parcelGreen,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_rounded, color: Colors.white, size: 58),
              ),
              const SizedBox(height: 26),
              const Text(
                'Your parcel is booked!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _parcelText,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                "Booking #${booking['order_number'] ?? booking['id']} is saved and ready to track.",
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _parcelMuted,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 24),
              _SuccessSummary(booking: booking),
              const Spacer(),
              FilledButton(
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => ParcelTrackingPage(
                      showBack: true,
                      orderId: int.tryParse('${booking['id']}'),
                    ),
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: _parcelPurple,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(52),
                ),
                child: const Text('Track Parcel'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  foregroundColor: _parcelText,
                ),
                child: const Text('Back to Home'),
              ),
            ],
          ),
        ),
      ),
    ));
  }
}

