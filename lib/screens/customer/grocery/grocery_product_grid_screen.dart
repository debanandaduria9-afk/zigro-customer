part of 'grocery.dart';

class GroceryProductGridScreen extends StatefulWidget {
  const GroceryProductGridScreen({
    super.key,
    required this.title,
    required this.products,
  });

  final String title;
  final List<Map<String, dynamic>> products;

  @override
  State<GroceryProductGridScreen> createState() => _GroceryProductGridScreenState();
}

class _GroceryProductGridScreenState extends State<GroceryProductGridScreen> {
  final ApiService _api = ApiService();
  final TextEditingController _search = TextEditingController();
  final Map<int, Restaurant> _stores = {};
  bool _loadingStores = false;

  @override
  void initState() {
    super.initState();
    _preloadStores();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _preloadStores() async {
    if (mounted) setState(() => _loadingStores = true);
    final ids = widget.products
        .map((item) => int.tryParse(item['restaurant_id']?.toString() ?? ''))
        .whereType<int>()
        .where((id) => id > 0)
        .toSet();
    for (final id in ids) {
      try {
        final response = await _api.get('${ApiConstants.restaurantDetails}/$id');
        final data = response is Map ? response['data'] : null;
        if (data is Map && data['service_type'] == 'grocery') {
          _stores[id] = Restaurant.fromJson(Map<String, dynamic>.from(data));
        }
      } catch (_) {
        // Store may have been disabled after the section payload was built.
      }
    }
    if (mounted) setState(() => _loadingStores = false);
  }

  List<Map<String, dynamic>> get _visibleProducts {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return widget.products;
    return widget.products
        .where((item) => (item['name']?.toString().toLowerCase() ?? '').contains(query))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final products = _visibleProducts;
    return _groceryThemed(context, Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded), onPressed: () => Navigator.pop(context)),
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(onPressed: () => Navigator.pushNamed(context, '/assistant',
            arguments: const {'service_type': 'grocery'}), icon: const Icon(Icons.mic_none_rounded)),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search ${widget.title}',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _loadingStores
                  ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 16, height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: _groceryGreen)))
                  : null,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE1E5E2))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE1E5E2))),
            ),
          ),
        ),
        Expanded(
          child: products.isEmpty
              ? const Center(child: Text('No approved InstaKart products found.'))
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 110),
                  itemCount: products.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 8,
                    childAspectRatio: .48,
                  ),
                  itemBuilder: (context, index) {
                    final raw = products[index];
                    final item = MenuItem.fromJson(raw);
                    final store = _stores[item.restaurantId];
                    return Consumer<CartProvider>(builder: (context, cart, _) => GroceryProductCard.fromMap(
                      raw,
                      width: double.infinity,
                      quantity: cart.quantityForItem(item),
                      onAdd: store == null ? () => ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Store is unavailable right now.')),
                      ) : () {
                        if (!item.isAvailable) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(item.unavailableLabel)),
                          );
                          return;
                        }
                        cart.addItem(item, store);
                      },
                      onRemove: () => cart.decrementQuantity(item.id),
                      onTap: store == null ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => GroceryProductDetailScreen(item: item, store: store),
                      )),
                    ));
                  },
                ),
        ),
      ]),
      bottomNavigationBar: _cartBar(),
    ));
  }

  Widget _cartBar() => Consumer<CartProvider>(builder: (context, cart, _) {
    if (cart.itemCount == 0) return const SizedBox.shrink();
    return SafeArea(child: Container(
      margin: const EdgeInsets.fromLTRB(18, 8, 18, 12),
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      decoration: BoxDecoration(color: const Color(0xFFF7FBEF), borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 18, offset: Offset(0, 5))]),
      child: Row(children: [
        const Icon(Icons.shopping_basket_rounded, color: _groceryGreen, size: 34),
        const SizedBox(width: 10),
        Expanded(child: Text('${cart.itemCount} Items | ₹${cart.subtotal.toStringAsFixed(0)}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
        FilledButton(onPressed: () => Navigator.pushNamed(context, '/cart', arguments: {'service_type': 'grocery'}),
          style: FilledButton.styleFrom(backgroundColor: _groceryGreen, minimumSize: const Size(126, 48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
          child: const Row(children: [Text('View Cart'), SizedBox(width: 6), Icon(Icons.arrow_forward_rounded)])),
      ]),
    ));
  });
}
