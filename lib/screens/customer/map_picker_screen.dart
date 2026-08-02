import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../models/address.dart' as app_address;
import '../../services/location_service.dart';
import '../../widgets/common/lucide_icon.dart';

class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({super.key, this.address});

  final app_address.Address? address;

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  static const LatLng _fallback = LatLng(28.6139, 77.2090);
  final _location = LocationService();
  late LatLng _selected;
  bool _resolving = false;
  bool _locating = false;
  GoogleMapController? _controller;

  @override
  void initState() {
    super.initState();
    final address = widget.address;
    _selected = address?.latitude != null && address?.longitude != null
        ? LatLng(address!.latitude!, address.longitude!)
        : _fallback;
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _returnSelection() async {
    if (_resolving) return;
    setState(() => _resolving = true);
    final current = widget.address;
    final resolved = await _location.getAddressFromLatLng(
      _selected.latitude,
      _selected.longitude,
    );
    if (!mounted) return;

    Navigator.pop(
      context,
      app_address.Address(
        id: current?.id ?? 0,
        userId: current?.userId ?? 0,
        name: current?.name ?? 'Pinned location',
        address: resolved?['address']?.trim().isNotEmpty == true
            ? resolved!['address']!
            : current?.address ?? 'Pinned location',
        city: resolved?['city']?.trim().isNotEmpty == true ? resolved!['city']! : current?.city ?? '',
        state: resolved?['state']?.trim().isNotEmpty == true ? resolved!['state']! : current?.state ?? '',
        pincode: resolved?['pincode']?.trim().isNotEmpty == true ? resolved!['pincode']! : current?.pincode ?? '',
        phone: current?.phone ?? '',
        latitude: _selected.latitude,
        longitude: _selected.longitude,
        isDefault: current?.isDefault ?? false,
        createdAt: current?.createdAt ?? DateTime.now(),
      ),
    );
  }

  Future<void> _detectMyLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    final position = await _location.getCurrentLocation();
    if (!mounted) return;
    if (position != null) {
      final target = LatLng(position.latitude, position.longitude);
      setState(() => _selected = target);
      await _controller?.animateCamera(CameraUpdate.newLatLngZoom(target, 16));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to detect current location.')),
      );
    }
    if (mounted) setState(() => _locating = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pick delivery pin'),
        actions: [
          TextButton(
            onPressed: _returnSelection,
            child: Text(_resolving ? 'Resolving...' : 'Use pin'),
          ),
        ],
      ),
      body: GoogleMap(
        initialCameraPosition: CameraPosition(target: _selected, zoom: 16),
        onMapCreated: (controller) => _controller = controller,
        onTap: (position) => setState(() => _selected = position),
        markers: {
          Marker(
            markerId: const MarkerId('delivery_pin'),
            position: _selected,
            draggable: true,
            onDragEnd: (position) => setState(() => _selected = position),
          ),
        },
        myLocationButtonEnabled: true,
        zoomControlsEnabled: false,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _resolving ? null : _returnSelection,
        icon: const AppIcon(AppIcons.check),
        label: Text(_resolving ? 'Resolving...' : 'Use pin'),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: OutlinedButton.icon(
            onPressed: _locating ? null : _detectMyLocation,
            icon: _locating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location_rounded, size: 18),
            label: Text(_locating ? 'Detecting...' : 'Detect my location'),
          ),
        ),
      ),
    );
  }
}
