part of 'parcel.dart';

class ParcelServiceScreen extends StatefulWidget {
  const ParcelServiceScreen({super.key});

  @override
  State<ParcelServiceScreen> createState() => _ParcelServiceScreenState();
}

class _ParcelServiceScreenState extends State<ParcelServiceScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      const ParcelHomePage(),
      const ParcelBookingsPage(),
      const ParcelOffersPage(),
      const ParcelHelpPage(),
    ];

    return _parcelThemed(context, Scaffold(
      backgroundColor: _parcelBg,
      body: pages[_index],
      bottomNavigationBar: _ParcelBottomNav(
        index: _index,
        onChanged: (value) => setState(() => _index = value),
      ),
    ));
  }
}

