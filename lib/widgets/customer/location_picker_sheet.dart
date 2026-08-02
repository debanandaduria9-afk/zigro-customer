import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/address.dart' as app_address;
import '../../theme/zigro_theme.dart';

const Color _locationYellow = Color(0xFFF5B400);
const Color _locationYellowDark = Color(0xFFD99A00);
const Color _locationYellowSoft = Color(0xFFFFF8DB);
const Color _locationYellowBorder = Color(0xFFF3E2A1);

class CustomerManualLocationResult {
  const CustomerManualLocationResult({
    required this.city,
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  final String city;
  final String address;
  final double latitude;
  final double longitude;
}

class CustomerManualLocationSearchSheet extends StatefulWidget {
  const CustomerManualLocationSearchSheet({
    super.key,
    required this.loadSuggestions,
  });

  final Future<List<Map<String, dynamic>>> Function(String query)
      loadSuggestions;

  @override
  State<CustomerManualLocationSearchSheet> createState() =>
      _CustomerManualLocationSearchSheetState();
}

class _CustomerManualLocationSearchSheetState
    extends State<CustomerManualLocationSearchSheet> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  bool _isLoading = false;
  String _query = '';
  String? _error;
  List<Map<String, dynamic>> _suggestions = const <Map<String, dynamic>>[];

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final query = value.trim();
    setState(() {
      _query = query;
      _error = null;
    });
    if (query.length < 3) {
      setState(() {
        _isLoading = false;
        _suggestions = const <Map<String, dynamic>>[];
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () {
      _load(query);
    });
  }

  Future<void> _load(String query) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await widget.loadSuggestions(query);
      if (!mounted || query != _query) return;
      setState(() {
        _suggestions = results;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Unable to search locations right now.';
      });
    }
  }

  void _select(Map<String, dynamic> item) {
    final lat = _parseDouble(item['lat']);
    final lng = _parseDouble(item['lng']);
    if (lat == null || lng == null) return;
    final displayName = item['display_name']?.toString().trim();
    final city = item['city']?.toString().trim();
    Navigator.pop(
      context,
      CustomerManualLocationResult(
        city: city?.isNotEmpty == true
            ? city!
            : displayName?.split(',').first.trim() ?? _query,
        address: displayName?.isNotEmpty == true ? displayName! : _query,
        latitude: lat,
        longitude: lng,
      ),
    );
  }

  double? _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 18 + bottomInset),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 48,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9DDE5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Row(
                children: <Widget>[
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                    style: foodflow.softIconButton(
                      backgroundColor: Colors.white,
                      foregroundColor: foodflow.ink,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Search location',
                          style: TextStyle(
                            color: foodflow.ink,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Area, street, landmark, or pincode',
                          style: TextStyle(
                            color: foodflow.muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                height: 56,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: foodflow.softSurface(radius: 20),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.search_rounded,
                      color: _locationYellowDark,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        onChanged: _onQueryChanged,
                        onSubmitted: (value) {
                          final query = value.trim();
                          if (query.length >= 3) _load(query);
                        },
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: 'Search delivery location',
                          hintStyle: TextStyle(
                            color: foodflow.faint,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    if (_controller.text.isNotEmpty)
                      IconButton(
                        tooltip: 'Clear',
                        onPressed: () {
                          _controller.clear();
                          _onQueryChanged('');
                        },
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Flexible(child: _buildResults()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResults() {
    if (_query.length < 3) {
      return const _ManualSearchState(
        icon: Icons.travel_explore_rounded,
        title: 'Start typing',
        message: 'Enter at least 3 characters to find your delivery area.',
      );
    }

    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 30),
        child: Center(
          child: CircularProgressIndicator(color: _locationYellow),
        ),
      );
    }

    if (_error != null) {
      return _ManualSearchState(
        icon: Icons.wifi_off_rounded,
        title: 'Search failed',
        message: _error!,
      );
    }

    if (_suggestions.isEmpty) {
      return const _ManualSearchState(
        icon: Icons.location_off_outlined,
        title: 'No locations found',
        message: 'Try a nearby landmark, area name, or pincode.',
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      itemCount: _suggestions.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = _suggestions[index];
        final title = item['city']?.toString().trim().isNotEmpty == true
            ? item['city'].toString().trim()
            : item['display_name']?.toString().split(',').first.trim() ??
                'Location';
        final subtitle = item['display_name']?.toString() ?? '';
        return _ManualLocationSuggestionTile(
          title: title,
          subtitle: subtitle,
          onTap: () => _select(item),
        );
      },
    );
  }
}

class CustomerLocationPickerSheet extends StatefulWidget {
  const CustomerLocationPickerSheet({
    super.key,
    required this.loadSavedAddresses,
    required this.onUseCurrentLocation,
    required this.onManualSearch,
    required this.onSavedAddressSelected,
    required this.onManageAddresses,
    required this.onAddAddress,
  });

  final Future<List<app_address.Address>> Function() loadSavedAddresses;
  final Future<void> Function() onUseCurrentLocation;
  final Future<void> Function() onManualSearch;
  final Future<void> Function(app_address.Address address)
      onSavedAddressSelected;
  final Future<void> Function() onManageAddresses;
  final Future<void> Function() onAddAddress;

  @override
  State<CustomerLocationPickerSheet> createState() =>
      _CustomerLocationPickerSheetState();
}

class _CustomerLocationPickerSheetState
    extends State<CustomerLocationPickerSheet> {
  bool _isSyncingLocation = false;

  Future<void> _syncCurrentLocation() async {
    if (_isSyncingLocation) return;
    setState(() => _isSyncingLocation = true);
    try {
      await widget.onUseCurrentLocation();
    } finally {
      if (mounted) setState(() => _isSyncingLocation = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 18 + bottomInset),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 48,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9DDE5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _locationYellowSoft,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(
                      Icons.location_on_rounded,
                      color: _locationYellowDark,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Select location',
                          style: TextStyle(
                            color: foodflow.ink,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Delivery address',
                          style: TextStyle(
                            color: foodflow.muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                    style: foodflow.softIconButton(
                      backgroundColor: Colors.white,
                      foregroundColor: foodflow.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _LocationActionTile(
                icon: Icons.search_rounded,
                label: 'Search location manually',
                subtitle: 'Area, street, landmark, or pincode',
                onTap: () async {
                  Navigator.pop(context);
                  await widget.onManualSearch();
                },
              ),
              const SizedBox(height: 10),
              _LocationActionTile(
                icon: Icons.my_location_rounded,
                label: _isSyncingLocation
                    ? 'Syncing current location...'
                    : 'Use current location',
                subtitle: _isSyncingLocation
                    ? 'Please wait while GPS and address sync'
                    : 'Detect from GPS and keep full address',
                isLoading: _isSyncingLocation,
                onTap: _syncCurrentLocation,
              ),
              const SizedBox(height: 10),
              _LocationActionTile(
                icon: Icons.add_location_alt_outlined,
                label: 'Add new saved address',
                subtitle: 'Home, work, or another place',
                onTap: widget.onAddAddress,
              ),
              const SizedBox(height: 22),
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'SAVED LOCATIONS',
                      style: TextStyle(
                        color: foodflow.muted,
                        fontSize: 12,
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: widget.onManageAddresses,
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: const Text('Manage'),
                    style: TextButton.styleFrom(
                      foregroundColor: _locationYellowDark,
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              Flexible(
                child: FutureBuilder<List<app_address.Address>>(
                  future: widget.loadSavedAddresses(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: _locationYellow,
                          ),
                        ),
                      );
                    }

                    if (snapshot.hasError) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 18),
                        child: Text(
                          'Saved addresses could not be loaded.',
                          style: TextStyle(
                            color: foodflow.danger,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }

                    final addresses =
                        snapshot.data ?? const <app_address.Address>[];
                    if (addresses.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Text(
                          'No saved addresses yet.',
                          style: TextStyle(
                            color: foodflow.muted.withOpacity(0.9),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: addresses.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final address = addresses[index];
                        return _SavedAddressTile(
                          address: address,
                          onTap: () => widget.onSavedAddressSelected(address),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ManualSearchState extends StatelessWidget {
  const _ManualSearchState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: _locationYellowSoft,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(icon, color: _locationYellowDark, size: 30),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(
                color: foodflow.ink,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: foodflow.muted,
                  fontSize: 13,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ManualLocationSuggestionTile extends StatelessWidget {
  const _ManualLocationSuggestionTile({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: foodflow.softSurface(radius: 20),
        child: Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _locationYellowSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.location_on_outlined,
                color: _locationYellowDark,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: foodflow.ink,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: foodflow.muted,
                        fontSize: 12.5,
                        height: 1.3,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            const Icon(
              Icons.chevron_right_rounded,
              color: foodflow.faint,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationActionTile extends StatelessWidget {
  const _LocationActionTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
    this.isLoading = false,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final Future<void> Function() onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: foodflow.softSurface(radius: 20),
        child: Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _locationYellowSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: _locationYellowDark, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: foodflow.ink,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: foodflow.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (isLoading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: _locationYellow,
                ),
              )
            else
              const Icon(
                Icons.chevron_right_rounded,
                color: foodflow.faint,
                size: 22,
              ),
          ],
        ),
      ),
    );
  }
}

class _SavedAddressTile extends StatelessWidget {
  const _SavedAddressTile({
    required this.address,
    required this.onTap,
  });

  final app_address.Address address;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: foodflow.elevatedCard(
          radius: 22,
          borderColor: address.isDefault
              ? _locationYellowBorder
              : foodflow.line,
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _locationYellowSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                address.isDefault
                    ? Icons.home_rounded
                    : Icons.location_on_outlined,
                color: _locationYellowDark,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          address.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: foodflow.ink,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (address.isDefault) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _locationYellowSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'Default',
                            style: TextStyle(
                              color: _locationYellowDark,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    address.fullAddress,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: foodflow.muted,
                      fontSize: 12.5,
                      height: 1.3,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            const Icon(
              Icons.chevron_right_rounded,
              color: foodflow.faint,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}
