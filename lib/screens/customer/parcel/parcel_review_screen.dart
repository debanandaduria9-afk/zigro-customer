part of 'parcel.dart';

class ParcelReviewStep extends StatelessWidget {
  const ParcelReviewStep({super.key});

  @override
  Widget build(BuildContext context) {
    return _ParcelScaffold(
      title: 'Fare Summary',
      showBack: true,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
              children: [
                const _ParcelStepper(active: 4),
                const SizedBox(height: 18),
                const _ReviewBox(),
                const SizedBox(height: 12),
                FutureBuilder<Map<String, dynamic>?>(
                  future: _fetchParcelEstimate(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (!snapshot.hasData) {
                      return const _ErrorPanel(message: 'Could not calculate parcel charges.');
                    }
                    return _ChargeBox(pricing: snapshot.data!);
                  },
                ),
              ],
            ),
          ),
          _BottomButton(
            label: 'Continue to Payment',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ParcelPaymentStep(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<Map<String, dynamic>?> _fetchParcelEstimate() async {
  try {
    final response = await ApiService().post(
      ApiConstants.parcelEstimate,
      data: _parcelDraft.toPayload(),
    );
    if (response['success'] == true && response['data'] is Map) {
      return Map<String, dynamic>.from(response['data'] as Map);
    }
  } catch (_) {}
  return null;
}

