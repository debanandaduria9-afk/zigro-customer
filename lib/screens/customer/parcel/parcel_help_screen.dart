part of 'parcel.dart';

class ParcelHelpPage extends StatefulWidget {
  const ParcelHelpPage({super.key, this.showBack = false});

  final bool showBack;

  @override
  State<ParcelHelpPage> createState() => _ParcelHelpPageState();
}

class _ParcelHelpPageState extends State<ParcelHelpPage> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  String _category = 'order_issue';
  String _priority = 'medium';
  bool _submitting = false;
  String? _status;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submitTicket() async {
    if (_subject.text.trim().isEmpty || _message.text.trim().isEmpty) {
      setState(() => _status = 'Add subject and issue details.');
      return;
    }
    setState(() {
      _submitting = true;
      _status = null;
    });
    try {
      final response = await ApiService().post(ApiConstants.supportTickets, data: {
        'subject': _subject.text.trim(),
        'message': _message.text.trim(),
        'category': _category,
        'priority': _priority,
        'requester_role': 'customer',
        'target_app': 'customer',
      });
      if (!mounted) return;
      if (response is Map && response['success'] == true) {
        _subject.clear();
        _message.clear();
        setState(() => _status = 'Support ticket created successfully.');
      } else {
        setState(() => _status = response['message']?.toString() ?? 'Could not create ticket.');
      }
    } catch (error) {
      if (mounted) setState(() => _status = error.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<List<Map<String, dynamic>>> _tickets() async {
    final response = await ApiService().get(ApiConstants.supportTickets);
    final data = response is Map ? response['data'] : null;
    if (data is! List) return const [];
    return data.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return _ParcelScaffold(
      title: 'Help & Support',
      showBack: widget.showBack,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        children: [
          const _SearchHelp(),
          const SizedBox(height: 14),
          const _ParcelSectionHeader(title: 'Parcel help'),
          const _HelpRow(text: 'Book with pickup, drop, details and payment.'),
          const _HelpRow(text: 'Track assigned driver, pickup OTP and delivery OTP.'),
          const _HelpRow(text: 'Use support for delayed pickup, OTP, payment or cancellation issues.'),
          const SizedBox(height: 18),
          _ParcelCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Report a parcel issue',
                  style: TextStyle(color: _parcelText, fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 12),
                _ParcelTextField(label: 'Subject', controller: _subject),
                DropdownButtonFormField<String>(
                  value: _category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const [
                    DropdownMenuItem(value: 'order_issue', child: Text('Parcel / order issue')),
                    DropdownMenuItem(value: 'payment_issue', child: Text('Payment issue')),
                    DropdownMenuItem(value: 'technical_support', child: Text('App issue')),
                    DropdownMenuItem(value: 'general_inquiry', child: Text('General inquiry')),
                  ],
                  onChanged: (value) => setState(() => _category = value ?? _category),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _priority,
                  decoration: const InputDecoration(labelText: 'Priority'),
                  items: const [
                    DropdownMenuItem(value: 'medium', child: Text('Medium')),
                    DropdownMenuItem(value: 'high', child: Text('High')),
                    DropdownMenuItem(value: 'urgent', child: Text('Urgent')),
                    DropdownMenuItem(value: 'low', child: Text('Low')),
                  ],
                  onChanged: (value) => setState(() => _priority = value ?? _priority),
                ),
                const SizedBox(height: 12),
                _ParcelTextField(label: 'Issue details', controller: _message, maxLines: 4),
                if (_status != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      _status!,
                      style: TextStyle(
                        color: _status!.contains('success') ? _parcelGreen : Colors.red,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                FilledButton(
                  onPressed: _submitting ? null : _submitTicket,
                  style: FilledButton.styleFrom(
                    backgroundColor: _parcelYellow,
                    foregroundColor: _parcelText,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(_submitting ? 'Submitting...' : 'Submit ticket'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const _ParcelSectionHeader(title: 'Recent tickets'),
          const SizedBox(height: 10),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _tickets(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final tickets = snapshot.data ?? const [];
              if (tickets.isEmpty) {
                return const _ParcelEmptyState(message: 'No support tickets yet.');
              }
              return Column(
                children: tickets.take(5).map((ticket) {
                  return _AddressChoice(
                    icon: Icons.support_agent_rounded,
                    title: ticket['ticket_number']?.toString() ?? 'Ticket',
                    address: '${ticket['subject'] ?? ''}\n${ticket['status'] ?? 'open'}',
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
