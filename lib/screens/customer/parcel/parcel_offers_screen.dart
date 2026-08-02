part of 'parcel.dart';

class ParcelOffersPage extends StatelessWidget {
  const ParcelOffersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const _ParcelScaffold(
      title: 'Offers',
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Parcel coupons and delivery deals will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _parcelMuted, fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }
}

