part of 'parcel.dart';

class ParcelPaymentStep extends StatefulWidget {
  const ParcelPaymentStep({super.key});

  @override
  State<ParcelPaymentStep> createState() => _ParcelPaymentStepState();
}

class _ParcelPaymentStepState extends State<ParcelPaymentStep> {
  final _paymentService = FlexibleOrderPaymentService();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _paymentService.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final user = context.read<AuthProvider>().currentUser;
    final options = _paymentOptions(user);
    if (options.isEmpty) {
      setState(() => _error = 'No payment methods are enabled by admin.');
      return;
    }
    final method = _effectivePaymentMethod(options);
    _parcelDraft.paymentMethod = method;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final response = await ApiService().post(
        ApiConstants.parcelOrders,
        data: _parcelDraft.toPayload(),
      );
      if (!mounted) return;
      if (response['success'] == true && response['data'] is Map) {
        final booking = Map<String, dynamic>.from(response['data'] as Map);
        final orderId = int.tryParse('${booking['id']}');
        if (_isOnlineGateway(method) && orderId != null) {
          final paid = await _paymentService.pay(orderId: orderId, gateway: method);
          if (!paid) {
            throw ApiException('Payment was not completed.');
          }
        }
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ParcelTrackingPage(
              showBack: true,
              orderId: orderId,
            ),
          ),
        );
        return;
      }
      setState(() => _error = response['message']?.toString() ?? 'Could not book parcel.');
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  List<(IconData, String, String, String)> _paymentOptions(User? user) {
    final options = <(IconData, String, String, String)>[];
    if (user?.isCodEnabled ?? true) {
      options.add((Icons.payments_rounded, 'Cash on Delivery', 'Pay when the parcel is delivered', 'cod'));
    }
    options.add((Icons.wallet_rounded, 'Wallet', 'Pay using app wallet', 'wallet'));

    if (user?.isPaymentGatewayEnabled ?? false) {
      final enabled = user?.enabledPaymentGatewayKeys.toSet() ?? const <String>{};
      for (final gateway in user?.paymentGateways ?? const <PaymentGatewayOption>[]) {
        if (!gateway.enabled || !enabled.contains(gateway.key) || !_isOnlineGateway(gateway.key)) {
          continue;
        }
        options.add((Icons.credit_card_rounded, gateway.label, 'Pay securely with ${gateway.label}', gateway.key));
      }
    }

    return options;
  }

  String _effectivePaymentMethod(List<(IconData, String, String, String)> options) {
    final selected = _parcelDraft.paymentMethod;
    if (options.any((option) => option.$4 == selected)) return selected;
    return options.first.$4;
  }

  bool _isOnlineGateway(String method) => {'razorpay', 'stripe', 'cashfree'}.contains(method);

  @override
  Widget build(BuildContext context) {
    final paymentOptions = _paymentOptions(context.watch<AuthProvider>().currentUser);
    final selectedMethod = paymentOptions.isEmpty ? '' : _effectivePaymentMethod(paymentOptions);
    return _ParcelScaffold(
      title: 'Payment',
      showBack: true,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
              children: [
                const _ParcelStepper(active: 4),
                const SizedBox(height: 18),
                FutureBuilder<Map<String, dynamic>?>(
                  future: _fetchParcelEstimate(),
                  builder: (context, snapshot) {
                    final pricing = snapshot.data;
                    if (pricing == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _ParcelCard(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Estimated Charges',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            Text(
                              formatCurrency(context, _parcelAmount(pricing['total'])),
                              style: const TextStyle(
                                color: _parcelPurple,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                if (paymentOptions.isEmpty)
                  const _ErrorPanel(message: 'No payment methods are enabled by admin.'),
                for (final option in paymentOptions)
                  InkWell(
                    onTap: () => setState(() => _parcelDraft.paymentMethod = option.$4),
                    child: _AddressChoice(
                      icon: option.$1,
                      title: option.$2,
                      address: option.$3,
                      selected: selectedMethod == option.$4,
                    ),
                  ),
              ],
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(
                _error!,
                style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w800),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: FutureBuilder<Map<String, dynamic>?>(
              future: _fetchParcelEstimate(),
              builder: (context, snapshot) {
                final total = _parcelAmount(snapshot.data?['total']);
                return Row(
                  children: [
                    Expanded(
                      child: Text(
                        'To Pay\n${formatCurrency(context, total)}',
                        style: const TextStyle(
                          color: _parcelText,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                    ),
                    Expanded(
                      child: FilledButton(
                        onPressed: _submitting || paymentOptions.isEmpty ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: _parcelYellow,
                          foregroundColor: _parcelText,
                        ),
                        child: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Book Parcel'),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

