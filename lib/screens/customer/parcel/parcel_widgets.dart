part of 'parcel.dart';

class _ParcelScaffold extends StatelessWidget {
  const _ParcelScaffold({
    required this.title,
    required this.child,
    this.showBack = false,
    this.actions = const [],
  });

  final String title;
  final Widget child;
  final bool showBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return _parcelThemed(
      context,
      ColoredBox(
        color: Colors.white,
        child: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 50,
                child: Row(
                  children: [
                    const SizedBox(width: 8),
                    if (showBack)
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                      )
                    else
                      const SizedBox(width: 48),
                    Expanded(
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: _parcelText,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    ...actions,
                    if (actions.isEmpty) const SizedBox(width: 56),
                  ],
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

class _ParcelHeader extends StatelessWidget {
  const _ParcelHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Change service',
          onPressed: () => Navigator.pushReplacementNamed(context, '/service-selector'),
          icon: const Icon(Icons.grid_view_rounded, color: _parcelPurple, size: 30),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Text(
            'Parcel Delivery',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _parcelText,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => Navigator.pushNamed(context, '/notifications'),
          icon: const Icon(Icons.notifications_none_rounded, size: 32),
        ),
      ],
    );
  }
}

class _ParcelBoxIllustration extends StatelessWidget {
  const _ParcelBoxIllustration({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        'assets/images/parcel.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => const Icon(
          Icons.inventory_2_rounded,
          color: _parcelText,
          size: 42,
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFF0F1F3)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0C000000),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7DA),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: _parcelAmber, size: 18),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _parcelText,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ParcelSectionHeader extends StatelessWidget {
  const _ParcelSectionHeader({required this.title, this.action});

  final String title;
  final String? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: _parcelText,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ),
        if (action != null)
          Text(
            action!,
            style: const TextStyle(
              color: _parcelAmber,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
      ],
    );
  }
}

class _ParcelEmptyState extends StatelessWidget {
  const _ParcelEmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _parcelLine),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: _parcelMuted,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ParcelBookingCard extends StatelessWidget {
  const _ParcelBookingCard({
    required this.status,
    required this.route,
    required this.id,
    this.orderId,
    this.details,
  });

  factory _ParcelBookingCard.fromBooking(Map<String, dynamic> booking) {
    final parcel = booking['parcel'] is Map
        ? Map<String, dynamic>.from(booking['parcel'] as Map)
        : <String, dynamic>{};
    final pickup = parcel['pickup_address'] is Map
        ? Map<String, dynamic>.from(parcel['pickup_address'] as Map)
        : <String, dynamic>{};
    final drop = parcel['drop_address'] is Map
        ? Map<String, dynamic>.from(parcel['drop_address'] as Map)
        : <String, dynamic>{};
    final pickupCity = pickup['city']?.toString();
    final dropCity = drop['city']?.toString();

    return _ParcelBookingCard(
      status: booking['status']?.toString() ?? 'pending',
      route: [
        if (pickupCity?.isNotEmpty == true) pickupCity else 'Pickup',
        if (dropCity?.isNotEmpty == true) dropCity else 'Drop',
      ].join(' \u2192 '),
      id: '#${booking['order_number'] ?? booking['id']}',
      orderId: int.tryParse('${booking['id']}'),
      details: [
        if (parcel['weight_kg'] != null) '${parcel['weight_kg']} kg',
        if (parcel['delivery_option'] != null)
          parcel['delivery_option'].toString().replaceAll('_', ' '),
        if (booking['created_at'] != null) booking['created_at'].toString(),
      ].join(' | '),
    );
  }

  final String status;
  final String route;
  final String id;
  final int? orderId;
  final String? details;

  @override
  Widget build(BuildContext context) {
    final normalizedStatus = status.toLowerCase();
    final color = normalizedStatus == 'delivered'
        ? _parcelGreen
        : normalizedStatus == 'cancelled'
            ? Colors.red
            : _parcelPurple;
    return InkWell(
      onTap: orderId == null
          ? null
          : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ParcelTrackingPage(
                    showBack: true,
                    orderId: orderId,
                  ),
                ),
              ),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _parcelLine),
          boxShadow: const [
            BoxShadow(
              color: Color(0x08000000),
              blurRadius: 10,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  id,
                  style: const TextStyle(
                    color: _parcelText,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  route,
                  style: const TextStyle(
                    color: _parcelText,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                if (details?.isNotEmpty == true)
                  Text(details!, style: const TextStyle(color: _parcelMuted, fontWeight: FontWeight.w800, height: 1.4)),
              ],
            ),
          ),
          Text(
            status,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ],
        ),
      ),
    );
  }
}

class _ParcelStepper extends StatelessWidget {
  const _ParcelStepper({required this.active});

  final int active;

  @override
  Widget build(BuildContext context) {
    const labels = ['Pickup', 'Drop', 'Details', 'Fare'];
    const icons = [
      Icons.location_on_rounded,
      Icons.flag_rounded,
      Icons.inventory_2_rounded,
      Icons.receipt_long_rounded,
    ];
    return Row(
      children: List.generate(labels.length, (index) {
        final step = index + 1;
        final done = step < active;
        final selected = step == active;
        return Expanded(
          child: Column(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: done
                    ? _parcelGreen
                    : selected
                        ? _parcelYellow
                        : _parcelLine,
                child: Icon(
                  done ? Icons.check_rounded : icons[index],
                  size: 15,
                  color: done ? Colors.white : _parcelText,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                labels[index],
                style: TextStyle(
                    color: selected ? _parcelAmber : _parcelMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _ParcelField extends StatelessWidget {
  const _ParcelField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
          borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _parcelLine),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: _parcelMuted, fontSize: 12, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(value, style: const TextStyle(color: _parcelText, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          const Icon(Icons.keyboard_arrow_down_rounded, color: _parcelMuted),
        ],
      ),
    );
  }
}

class _ParcelTextField extends StatelessWidget {
  const _ParcelTextField({
    required this.label,
    required this.controller,
    this.keyboardType,
    this.maxLines = 1,
  });

  final String label;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: const Color(0xFFFBFBFC),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
    );
  }
}

class _DimensionRow extends StatelessWidget {
  const _DimensionRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: const [
        Expanded(child: _ParcelField(label: 'L', value: '20')),
        SizedBox(width: 8),
        Expanded(child: _ParcelField(label: 'W', value: '15')),
        SizedBox(width: 8),
        Expanded(child: _ParcelField(label: 'H', value: '10')),
      ],
    );
  }
}

class _DeliveryOptionSelector extends StatelessWidget {
  const _DeliveryOptionSelector({
    this.selected = 'standard',
    this.onChanged,
  });

  final String selected;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    const options = [
      ('standard', 'Standard', '3-5 Days'),
      ('express', 'Express', '1-2 Days'),
      ('same_day', 'Same Day', 'Within Same Day'),
    ];
    return Row(
      children: [
        for (var index = 0; index < options.length; index++) ...[
          Expanded(
            child: InkWell(
              onTap: onChanged == null ? null : () => onChanged!(options[index].$1),
          borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected == options[index].$1 ? _parcelYellow : _parcelLine,
                    width: selected == options[index].$1 ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(options[index].$2, style: const TextStyle(color: _parcelText, fontWeight: FontWeight.w800, fontSize: 12)),
                    const SizedBox(height: 5),
                    Text(options[index].$3, style: const TextStyle(color: _parcelMuted, fontWeight: FontWeight.w800, fontSize: 10)),
                  ],
                ),
              ),
            ),
          ),
          if (index != options.length - 1) const SizedBox(width: 8),
        ],
      ],
    );
  }
}

class _AddressChoice extends StatelessWidget {
  const _AddressChoice({
    required this.icon,
    required this.title,
    required this.address,
    this.selected = false,
  });

  final IconData icon;
  final String title;
  final String address;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: selected ? _parcelYellow : _parcelLine),
        boxShadow: selected
            ? const [
                BoxShadow(
                  color: Color(0x18FFC107),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: selected ? const Color(0xFFEAF7EE) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: selected ? _parcelGreen : _parcelMuted, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: _parcelText, fontWeight: FontWeight.w800)),
                const SizedBox(height: 5),
                Text(address, style: const TextStyle(color: _parcelMuted, fontSize: 12, fontWeight: FontWeight.w800, height: 1.35)),
              ],
            ),
          ),
          Icon(
            selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            color: selected ? _parcelGreen : _parcelLine,
          ),
        ],
      ),
    );
  }
}

class _ReviewBox extends StatelessWidget {
  const _ReviewBox();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _parcelLine),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ReviewLine(label: 'Package Type', value: _parcelDraft.packageType),
          _ReviewLine(label: 'Weight', value: '${_parcelDraft.weightKg} kg'),
          _ReviewLine(label: 'Dimensions', value: '${_parcelDraft.lengthCm} x ${_parcelDraft.widthCm} x ${_parcelDraft.heightCm} cm'),
          _ReviewLine(label: 'Delivery Type', value: _parcelDraft.deliveryOption),
          Divider(height: 28),
          _ReviewLine(label: 'Pickup Address', value: _parcelDraft.pickupAddress),
          _ReviewLine(label: 'Drop Address', value: _parcelDraft.dropAddress),
        ],
      ),
    );
  }
}

class _ReviewLine extends StatelessWidget {
  const _ReviewLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: _parcelMuted, fontWeight: FontWeight.w800)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(color: _parcelText, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChargeBox extends StatelessWidget {
  const _ChargeBox({required this.pricing});

  final Map<String, dynamic> pricing;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, dynamic)>[
      ('Base Fare', pricing['base_fare']),
      ('Distance / weight charge', pricing['weight_charge']),
      ('Platform Fee', pricing['platform_fee']),
      ('Insurance', pricing['insurance']),
      ('Tax', pricing['tax']),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _parcelLine),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          for (final row in rows)
            if (_parcelAmount(row.$2) > 0 || row.$1 == 'Base Fare' || row.$1 == 'Platform Fee' || row.$1 == 'Tax')
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.$1,
                        style: const TextStyle(
                          color: _parcelText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      formatCurrency(context, _parcelAmount(row.$2)),
                      style: const TextStyle(
                        color: _parcelText,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
          const Divider(height: 22),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Total Amount',
                  style: TextStyle(color: _parcelText, fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                formatCurrency(context, _parcelAmount(pricing['total'])),
                style: const TextStyle(
                  color: _parcelText,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ParcelCard extends StatelessWidget {
  const _ParcelCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _parcelLine),
      ),
      child: child,
    );
  }
}

class _PaymentChoice extends StatelessWidget {
  const _PaymentChoice({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.method,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String method;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        _parcelDraft.paymentMethod = method;
      },
      child: _AddressChoice(
        icon: icon,
        title: title,
        address: subtitle,
        selected: _parcelDraft.paymentMethod == method,
      ),
    );
  }
}

class _SuccessSummary extends StatelessWidget {
  const _SuccessSummary({required this.booking});

  final Map<String, dynamic> booking;

  @override
  Widget build(BuildContext context) {
    final parcel = booking['parcel'] is Map
        ? Map<String, dynamic>.from(booking['parcel'] as Map)
        : <String, dynamic>{};
    final pickup = parcel['pickup_address'] is Map
        ? Map<String, dynamic>.from(parcel['pickup_address'] as Map)
        : <String, dynamic>{};
    final drop = parcel['drop_address'] is Map
        ? Map<String, dynamic>.from(parcel['drop_address'] as Map)
        : <String, dynamic>{};

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _parcelLine),
      ),
      child: Column(
        children: [
          _ReviewLine(label: 'Booking ID', value: '${booking['order_number'] ?? booking['id']}'),
          _ReviewLine(label: 'Delivery', value: '${booking['status'] ?? 'pending'} - ${formatCurrency(context, _parcelAmount(booking['total']))}'),
          _ReviewLine(label: 'Pickup', value: '${pickup['address'] ?? _parcelDraft.pickupAddress}'),
          _ReviewLine(label: 'Drop', value: '${drop['address'] ?? _parcelDraft.dropAddress}'),
        ],
      ),
    );
  }
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _parcelLine),
      ),
      child: Text(
        message,
        style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _ParcelInfoCard extends StatelessWidget {
  const _ParcelInfoCard({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _parcelLine),
      ),
      child: Row(
        children: [
          Expanded(child: Text(title, style: const TextStyle(color: _parcelMuted, fontWeight: FontWeight.w800))),
          Text(value, style: const TextStyle(color: _parcelText, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _ParcelProgress extends StatelessWidget {
  const _ParcelProgress({required this.labels, required this.active});

  final List<String> labels;
  final int active;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(labels.length, (index) {
        final selected = index < active;
        return Expanded(
          child: Column(
            children: [
              Icon(
                selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                color: selected ? _parcelGreen : _parcelLine,
              ),
              const SizedBox(height: 6),
              Text(
                labels[index],
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? _parcelGreen : _parcelMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _SearchHelp extends StatelessWidget {
  const _SearchHelp();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _parcelLine),
      ),
      child: const Row(
        children: [
          Icon(Icons.search_rounded, color: _parcelMuted),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Search for help topics...',
              style: TextStyle(color: _parcelMuted, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _ParcelAddressSuggestion extends StatelessWidget {
  const _ParcelAddressSuggestion({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _parcelLine),
          ),
          child: Row(
            children: [
              const Icon(Icons.place_rounded, color: _parcelAmber),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _parcelText,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _parcelMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HelpRow extends StatelessWidget {
  const _HelpRow({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.help_outline_rounded, size: 18),
      title: Text(text, style: const TextStyle(color: _parcelText, fontWeight: FontWeight.w800)),
      trailing: const Icon(Icons.chevron_right_rounded),
    );
  }
}

class _ParcelTabs extends StatelessWidget {
  const _ParcelTabs({
    required this.items,
    this.selectedIndex = 0,
    this.onSelected,
  });

  final List<String> items;
  final int selectedIndex;
  final ValueChanged<int>? onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final selected = index == selectedIndex;
          return InkWell(
            onTap: onSelected == null ? null : () => onSelected!(index),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: selected ? _parcelPurple : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border:
                    Border.all(color: selected ? _parcelPurple : _parcelLine),
              ),
              child: Text(
                items[index],
                style: TextStyle(
                  color: selected ? _parcelText : _parcelMuted,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BottomButton extends StatelessWidget {
  const _BottomButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(18),
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: _parcelYellow,
          foregroundColor: _parcelText,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          elevation: 0,
        ),
        child: Text(label),
      ),
    );
  }
}

class _ParcelBottomNav extends StatelessWidget {
  const _ParcelBottomNav({required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: index,
      onDestinationSelected: onChanged,
      backgroundColor: Colors.white,
      indicatorColor: const Color(0xFFFFF4CC),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded, color: _parcelAmber), label: 'Home'),
        NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long_rounded, color: _parcelAmber), label: 'Orders'),
        NavigationDestination(icon: Icon(Icons.favorite_border_rounded), selectedIcon: Icon(Icons.favorite_rounded, color: _parcelAmber), label: 'Offers'),
        NavigationDestination(icon: Icon(Icons.support_agent_rounded), selectedIcon: Icon(Icons.support_agent_rounded, color: _parcelAmber), label: 'Support'),
      ],
    );
  }
}

class _ParcelMockMap extends StatelessWidget {
  const _ParcelMockMap({
    this.height = 190,
    this.label = 'Live route',
    this.showRoute = true,
    this.lat,
    this.lng,
    this.onTap,
  });

  final double height;
  final String label;
  final bool showRoute;
  final double? lat;
  final double? lng;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final target = LatLng(lat ?? 28.6139, lng ?? 77.2090);
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFEFF4F0),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE4E8E6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(target: target, zoom: 15),
            markers: {
              Marker(
                markerId: const MarkerId('parcel_pin'),
                position: target,
              ),
            },
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            compassEnabled: false,
            onTap: (_) => onTap?.call(),
          ),
          Positioned(
            left: 12,
            top: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(.92),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  color: _parcelText,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const Positioned(
            right: 28,
            top: 42,
            child: Icon(Icons.location_on_rounded, color: _parcelYellow, size: 34),
          ),
          if (onTap != null)
            Positioned(
              right: 12,
              bottom: 12,
              child: FilledButton.icon(
                onPressed: onTap,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _parcelText,
                  elevation: 2,
                  minimumSize: const Size(0, 36),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.edit_location_alt_rounded, size: 16),
                label: const Text('Pick'),
              ),
            ),
        ],
      ),
    );
  }
}

class _ParcelMapPainter extends CustomPainter {
  const _ParcelMapPainter({required this.showRoute});

  final bool showRoute;

  @override
  void paint(Canvas canvas, Size size) {
    final road = Paint()
      ..color = Colors.white.withOpacity(.92)
      ..strokeWidth = 8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final thinRoad = Paint()
      ..color = const Color(0xFFD9E3DD)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    for (var y = 22.0; y < size.height; y += 38) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 20), thinRoad);
    }
    for (var x = 18.0; x < size.width; x += 46) {
      canvas.drawLine(Offset(x, 0), Offset(x - 28, size.height), thinRoad);
    }
    final roadPath = Path()
      ..moveTo(size.width * .08, size.height * .72)
      ..quadraticBezierTo(size.width * .36, size.height * .58, size.width * .42, size.height * .42)
      ..quadraticBezierTo(size.width * .54, size.height * .18, size.width * .88, size.height * .26);
    canvas.drawPath(roadPath, road);
    if (showRoute) {
      final route = Paint()
        ..color = const Color(0xFF1976D2)
        ..strokeWidth = 3.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(roadPath, route);
    }
  }

  @override
  bool shouldRepaint(covariant _ParcelMapPainter oldDelegate) =>
      oldDelegate.showRoute != showRoute;
}

class _ParcelFeatureRow extends StatelessWidget {
  const _ParcelFeatureRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF7DA),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: _parcelAmber, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: _parcelText, fontWeight: FontWeight.w800, fontSize: 13)),
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(color: _parcelMuted, fontWeight: FontWeight.w600, fontSize: 11)),
            ],
          ),
        ),
      ],
    );
  }
}
