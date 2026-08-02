part of 'parcel.dart';

class ParcelDetailsStep extends StatefulWidget {
  const ParcelDetailsStep({super.key});

  @override
  State<ParcelDetailsStep> createState() => _ParcelDetailsStepState();
}

class _ParcelDetailsStepState extends State<ParcelDetailsStep> {
  late final TextEditingController _length;
  late final TextEditingController _width;
  late final TextEditingController _height;
  late final TextEditingController _packageValue;
  late final TextEditingController _instruction;

  @override
  void initState() {
    super.initState();
    _length = TextEditingController(text: _parcelDraft.lengthCm);
    _width = TextEditingController(text: _parcelDraft.widthCm);
    _height = TextEditingController(text: _parcelDraft.heightCm);
    _packageValue = TextEditingController(text: _parcelDraft.packageValue);
    _instruction = TextEditingController(text: _parcelDraft.specialInstruction);
  }

  @override
  void dispose() {
    _length.dispose();
    _width.dispose();
    _height.dispose();
    _packageValue.dispose();
    _instruction.dispose();
    super.dispose();
  }

  void _continue() {
    if (!_parcelCategories.contains(_parcelDraft.packageType)) {
      _parcelDraft.packageType = _parcelCategories.first;
    }
    if (!_parcelWeightBands.any((item) => item.$1 == _parcelDraft.weightBand)) {
      _parcelDraft.weightBand = _parcelWeightBands.first.$1;
    }

    _parcelDraft
      ..weightKg = _parcelWeightForBand(_parcelDraft.weightBand)
      ..lengthCm = _length.text.trim()
      ..widthCm = _width.text.trim()
      ..heightCm = _height.text.trim()
      ..content = _parcelDraft.packageType
      ..packageValue = _packageValue.text.trim()
      ..specialInstruction = _instruction.text.trim();

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ParcelReviewStep(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _ParcelScaffold(
      title: 'Send Parcel',
      showBack: true,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
              children: [
                const _ParcelStepper(active: 3),
                const SizedBox(height: 14),
                _ParcelCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'What are you sending?',
                        style: TextStyle(
                          color: _parcelText,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _parcelCategories.contains(_parcelDraft.packageType)
                            ? _parcelDraft.packageType
                            : _parcelCategories.first,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xFFFBFBFC),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        items: _parcelCategories
                            .map((type) => DropdownMenuItem(value: type, child: Text(type)))
                            .toList(),
                        onChanged: (value) => setState(() {
                          _parcelDraft.packageType = value ?? _parcelCategories.first;
                        }),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Select weight',
                        style: TextStyle(
                          color: _parcelText,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _parcelWeightBands.any((item) => item.$1 == _parcelDraft.weightBand)
                            ? _parcelDraft.weightBand
                            : _parcelWeightBands.first.$1,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xFFFBFBFC),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        items: _parcelWeightBands
                            .map((item) => DropdownMenuItem(value: item.$1, child: Text(item.$2)))
                            .toList(),
                        onChanged: (value) => setState(() {
                          _parcelDraft.weightBand = value ?? _parcelWeightBands.first.$1;
                          _parcelDraft.weightKg = _parcelWeightForBand(_parcelDraft.weightBand);
                        }),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: _ParcelTextField(label: 'L', controller: _length, keyboardType: TextInputType.number)),
                          const SizedBox(width: 8),
                          Expanded(child: _ParcelTextField(label: 'W', controller: _width, keyboardType: TextInputType.number)),
                          const SizedBox(width: 8),
                          Expanded(child: _ParcelTextField(label: 'H', controller: _height, keyboardType: TextInputType.number)),
                        ],
                      ),
                      _ParcelTextField(label: 'Package value (optional)', controller: _packageValue, keyboardType: TextInputType.number),
                      SwitchListTile(
                        value: _parcelDraft.isFragile,
                        onChanged: (value) => setState(() => _parcelDraft.isFragile = value),
                        title: const Text('Fragile item'),
                        subtitle: const Text('Extra care during pickup and delivery'),
                        activeColor: _parcelAmber,
                        contentPadding: EdgeInsets.zero,
                      ),
                      SwitchListTile(
                        value: _parcelDraft.insuranceRequested,
                        onChanged: (value) => setState(() => _parcelDraft.insuranceRequested = value),
                        title: const Text('Add insurance'),
                        subtitle: const Text('Recommended for valuable parcels'),
                        activeColor: _parcelAmber,
                        contentPadding: EdgeInsets.zero,
                      ),
                      _ParcelTextField(label: 'Special instruction', controller: _instruction, maxLines: 3),
                      const SizedBox(height: 12),
                      _DeliveryOptionSelector(
                        selected: _parcelDraft.deliveryOption,
                        onChanged: (value) => setState(() {
                          _parcelDraft.deliveryOption = value;
                        }),
                      ),
                    ],
                  ),
                ),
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

