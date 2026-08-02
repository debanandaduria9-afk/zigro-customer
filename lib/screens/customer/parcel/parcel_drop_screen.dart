part of 'parcel.dart';

class ParcelDropStep extends StatefulWidget {
  const ParcelDropStep({super.key});

  @override
  State<ParcelDropStep> createState() => _ParcelDropStepState();
}

class _ParcelDropStepState extends State<ParcelDropStep> {
  final _location = LocationService();
  final _search = TextEditingController();
  late final TextEditingController _address;
  late final TextEditingController _city;
  late final TextEditingController _lat;
  late final TextEditingController _lng;
  late final TextEditingController _receiverName;
  late final TextEditingController _receiverPhone;
  List<Map<String, dynamic>> _suggestions = const [];
  bool _searching = false;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _address = TextEditingController(text: _parcelDraft.dropAddress);
    _city = TextEditingController(text: _parcelDraft.dropCity);
    _lat = TextEditingController(text: _parcelDraft.dropLat);
    _lng = TextEditingController(text: _parcelDraft.dropLng);
    _receiverName = TextEditingController(text: _parcelDraft.receiverName);
    _receiverPhone = TextEditingController(text: _parcelDraft.receiverPhone);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _search.dispose();
    _address.dispose();
    _city.dispose();
    _lat.dispose();
    _lng.dispose();
    _receiverName.dispose();
    _receiverPhone.dispose();
    super.dispose();
  }

  Future<void> _searchAddress() async {
    final query = _search.text.trim();
    if (query.length < 2) {
      setState(() {
        _suggestions = const [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    final suggestions = await _location.getLocationSuggestions(query);
    if (!mounted) return;
    setState(() {
      _suggestions = suggestions;
      _searching = false;
    });
  }

  void _queueSearch(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), _searchAddress);
  }

  void _selectSuggestion(Map<String, dynamic> suggestion) {
    setState(() {
      _address.text = suggestion['display_name']?.toString() ?? _search.text.trim();
      _city.text = suggestion['city']?.toString() ?? _city.text;
      _lat.text = (suggestion['lat'] as num?)?.toStringAsFixed(6) ?? _lat.text;
      _lng.text = (suggestion['lng'] as num?)?.toStringAsFixed(6) ?? _lng.text;
      _search.text = _address.text;
      _suggestions = const [];
    });
  }

  void _continue() {
    if (_address.text.trim().isEmpty ||
        double.tryParse(_lat.text.trim()) == null ||
        double.tryParse(_lng.text.trim()) == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Search or pin a drop address before continuing.')),
      );
      return;
    }
    if (_receiverName.text.trim().isEmpty || _receiverPhone.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add receiver name and phone before continuing.')),
      );
      return;
    }

    _parcelDraft
      ..dropAddress = _address.text.trim()
      ..dropCity = _city.text.trim()
      ..dropLat = _lat.text.trim()
      ..dropLng = _lng.text.trim()
      ..receiverName = _receiverName.text.trim()
      ..receiverPhone = _receiverPhone.text.trim();

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ParcelDetailsStep(),
      ),
    );
  }

  Future<void> _pickOnMap() async {
    final selected = await Navigator.of(context).push<app_address.Address>(
      MaterialPageRoute(
        builder: (_) => MapPickerScreen(
          address: app_address.Address(
            id: 0,
            userId: 0,
            name: 'Drop',
            address: _address.text.trim().isEmpty ? 'Drop pin' : _address.text.trim(),
            city: _city.text.trim(),
            state: '',
            pincode: '',
            phone: '',
            latitude: double.tryParse(_lat.text),
            longitude: double.tryParse(_lng.text),
            createdAt: DateTime.now(),
          ),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    setState(() {
      _lat.text = selected.latitude?.toStringAsFixed(6) ?? _lat.text;
      _lng.text = selected.longitude?.toStringAsFixed(6) ?? _lng.text;
      _address.text = selected.address;
      _city.text = selected.city;
    });
  }

  Future<void> _useCurrentLocation() async {
    final position = await _location.getCurrentLocation();
    if (!mounted || position == null) return;
    final address = await _location.getAddressFromLatLng(
      position.latitude,
      position.longitude,
    );
    setState(() {
      _lat.text = position.latitude.toStringAsFixed(6);
      _lng.text = position.longitude.toStringAsFixed(6);
      final resolved = address?['address']?.toString().trim();
      final city = address?['city']?.toString().trim();
      if (resolved != null && resolved.isNotEmpty) _address.text = resolved;
      if (city != null && city.isNotEmpty) _city.text = city;
    });
  }

  @override
  Widget build(BuildContext context) {
    return _ParcelScaffold(
      title: 'Drop Address',
      showBack: true,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              children: [
                const _ParcelStepper(active: 2),
                const SizedBox(height: 14),
                _ParcelMockMap(
                  label: 'Drop map',
                  lat: double.tryParse(_lat.text),
                  lng: double.tryParse(_lng.text),
                  onTap: _pickOnMap,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Drop Location',
                  style: TextStyle(
                    color: _parcelText,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _useCurrentLocation,
                        icon: const Icon(Icons.my_location_rounded, size: 16),
                        label: const Text('Current'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickOnMap,
                        icon: const Icon(Icons.map_rounded, size: 16),
                        label: const Text('Pin map'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  textInputAction: TextInputAction.done,
                  onChanged: _queueSearch,
                  decoration: InputDecoration(
                    labelText: 'Search drop address',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searching
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFFBFBFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: _parcelLine),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: _parcelLine),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: _parcelYellow, width: 1.4),
                    ),
                  ),
                ),
                if (_suggestions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ..._suggestions.map((suggestion) => _ParcelAddressSuggestion(
                        title: suggestion['city']?.toString() ?? 'Address',
                        subtitle: suggestion['display_name']?.toString() ?? '',
                        onTap: () => _selectSuggestion(suggestion),
                      )),
                ],
                const SizedBox(height: 12),
                _ParcelTextField(label: 'Drop Address', controller: _address, maxLines: 3),
                _ParcelTextField(label: 'Drop City', controller: _city),
                _ParcelTextField(label: 'Receiver Name', controller: _receiverName),
                _ParcelTextField(label: 'Receiver Phone', controller: _receiverPhone, keyboardType: TextInputType.phone),
              ],
            ),
          ),
          _BottomButton(
            label: 'Continue',
            onPressed: _continue,
          ),
        ],
      ),
    );
  }
}

