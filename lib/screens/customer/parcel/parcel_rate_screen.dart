part of 'parcel.dart';

class ParcelRateCalculatorPage extends StatefulWidget {
  const ParcelRateCalculatorPage({super.key});

  @override
  State<ParcelRateCalculatorPage> createState() => _ParcelRateCalculatorPageState();
}

class _ParcelRateCalculatorPageState extends State<ParcelRateCalculatorPage> {
  final _location = LocationService();
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _fromLat = TextEditingController();
  final _fromLng = TextEditingController();
  final _toLat = TextEditingController();
  final _toLng = TextEditingController();
  String _packageType = _parcelCategories.first;
  String _weightBand = _parcelWeightBands.first.$1;
  List<Map<String, dynamic>> _fromSuggestions = const [];
  List<Map<String, dynamic>> _toSuggestions = const [];
  bool _loading = false;
  bool _searchingFrom = false;
  bool _searchingTo = false;
  Timer? _fromDebounce;
  Timer? _toDebounce;
  Map<String, dynamic>? _estimate;
  String? _error;

  @override
  void dispose() {
    _fromDebounce?.cancel();
    _toDebounce?.cancel();
    _from.dispose();
    _to.dispose();
    _fromLat.dispose();
    _fromLng.dispose();
    _toLat.dispose();
    _toLng.dispose();
    super.dispose();
  }

  Future<void> _searchAddress(String prefix) async {
    final controller = prefix == 'from' ? _from : _to;
    final query = controller.text.trim();
    if (query.length < 2) {
      setState(() {
        if (prefix == 'from') {
          _fromSuggestions = const [];
          _searchingFrom = false;
        } else {
          _toSuggestions = const [];
          _searchingTo = false;
        }
      });
      return;
    }
    setState(() {
      if (prefix == 'from') {
        _searchingFrom = true;
      } else {
        _searchingTo = true;
      }
    });
    final suggestions = await _location.getLocationSuggestions(query);
    if (!mounted) return;
    setState(() {
      if (prefix == 'from') {
        _fromSuggestions = suggestions;
        _searchingFrom = false;
      } else {
        _toSuggestions = suggestions;
        _searchingTo = false;
      }
    });
  }

  void _queueSearch(String prefix, String _) {
    final current = prefix == 'from' ? _fromDebounce : _toDebounce;
    current?.cancel();
    final timer = Timer(const Duration(milliseconds: 350), () => _searchAddress(prefix));
    if (prefix == 'from') {
      _fromDebounce = timer;
    } else {
      _toDebounce = timer;
    }
  }

  void _selectAddress(String prefix, Map<String, dynamic> suggestion) {
    setState(() {
      final address = suggestion['display_name']?.toString() ?? '';
      final lat = (suggestion['lat'] as num?)?.toStringAsFixed(6) ?? '';
      final lng = (suggestion['lng'] as num?)?.toStringAsFixed(6) ?? '';
      if (prefix == 'from') {
        _from.text = address;
        _fromLat.text = lat;
        _fromLng.text = lng;
        _fromSuggestions = const [];
      } else {
        _to.text = address;
        _toLat.text = lat;
        _toLng.text = lng;
        _toSuggestions = const [];
      }
    });
  }

  Future<void> _calculate() async {
    if (_from.text.trim().isEmpty || _to.text.trim().isEmpty ||
        double.tryParse(_fromLat.text.trim()) == null ||
        double.tryParse(_fromLng.text.trim()) == null ||
        double.tryParse(_toLat.text.trim()) == null ||
        double.tryParse(_toLng.text.trim()) == null) {
      setState(() => _error = 'Select pickup and drop from suggestions.');
      return;
    }
    setState(() { _loading = true; _error = null; _estimate = null; });
    try {
      final response = await ApiService().post(ApiConstants.parcelEstimate, data: {
        'pickup_address': _from.text.trim(),
        'pickup_lat': double.parse(_fromLat.text.trim()),
        'pickup_lng': double.parse(_fromLng.text.trim()),
        'drop_address': _to.text.trim(),
        'drop_lat': double.parse(_toLat.text.trim()),
        'drop_lng': double.parse(_toLng.text.trim()),
        'package_type': _packageType,
        'weight_band': _weightBand,
        'weight_kg': double.parse(_parcelWeightForBand(_weightBand)),
        'delivery_option': _parcelDraft.deliveryOption,
      });
      final data = response is Map ? response['data'] : null;
      if (data is! Map) throw ApiException('A rate could not be calculated.');
      _estimate = Map<String, dynamic>.from(data);
    } catch (e) {
      _error = e.toString().replaceFirst('ApiException: ', '');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ParcelScaffold(
      title: 'Rate Calculator',
      showBack: true,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
              children: [
                TextField(
                  controller: _from,
                  textInputAction: TextInputAction.done,
                  onChanged: (value) => _queueSearch('from', value),
                  decoration: InputDecoration(
                    labelText: 'Pickup address',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchingFrom
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFFBFBFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                if (_fromSuggestions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ..._fromSuggestions.map((suggestion) => _ParcelAddressSuggestion(
                        title: suggestion['city']?.toString() ?? 'Pickup',
                        subtitle: suggestion['display_name']?.toString() ?? '',
                        onTap: () => _selectAddress('from', suggestion),
                      )),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _to,
                  textInputAction: TextInputAction.done,
                  onChanged: (value) => _queueSearch('to', value),
                  decoration: InputDecoration(
                    labelText: 'Drop address',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchingTo
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFFBFBFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                if (_toSuggestions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ..._toSuggestions.map((suggestion) => _ParcelAddressSuggestion(
                        title: suggestion['city']?.toString() ?? 'Drop',
                        subtitle: suggestion['display_name']?.toString() ?? '',
                        onTap: () => _selectAddress('to', suggestion),
                      )),
                ],
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _packageType,
                  decoration: InputDecoration(
                    labelText: 'What are you sending?',
                    filled: true,
                    fillColor: const Color(0xFFFBFBFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  items: _parcelCategories
                      .map((type) => DropdownMenuItem(value: type, child: Text(type)))
                      .toList(),
                  onChanged: (value) => setState(() {
                    _packageType = value ?? _parcelCategories.first;
                  }),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _weightBand,
                  decoration: InputDecoration(
                    labelText: 'Select weight',
                    filled: true,
                    fillColor: const Color(0xFFFBFBFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  items: _parcelWeightBands
                      .map((item) => DropdownMenuItem(value: item.$1, child: Text(item.$2)))
                      .toList(),
                  onChanged: (value) => setState(() {
                    _weightBand = value ?? _parcelWeightBands.first.$1;
                  }),
                ),
                const SizedBox(height: 12),
                const _DeliveryOptionSelector(),
                if (_error != null) ...[const SizedBox(height: 12), _ErrorPanel(message: _error!)],
                if (_estimate != null) ...[
                  const SizedBox(height: 12),
                  _ParcelInfoCard(title: 'Estimated total', value: formatCurrency(context, _parcelAmount(_estimate!['total']))),
                  if (_parcelAmount(_estimate!['distance_km']) > 0)
                    _ParcelInfoCard(title: 'Distance', value: '${_estimate!['distance_km']} km'),
                ],
              ],
            ),
          ),
          _BottomButton(label: _loading ? 'Calculating...' : 'Calculate', onPressed: _loading ? null : _calculate),
          const Padding(
            padding: EdgeInsets.only(bottom: 20),
            child: Text(
              'Price may vary based on actual weight and dimensions.',
              style: TextStyle(color: _parcelMuted, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

