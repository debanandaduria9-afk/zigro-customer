part of 'grocery.dart';

class GroceryCategoryProductsScreen extends StatefulWidget {
  const GroceryCategoryProductsScreen({
    super.key,
    this.categoryId,
    required this.categoryName,
    this.categoryImage,
    this.storeId,
  });

  final int? categoryId;
  final String categoryName;
  final String? categoryImage;
  final int? storeId;

  @override
  State<GroceryCategoryProductsScreen> createState() => _GroceryCategoryProductsScreenState();
}

class _GroceryProductHit {
  const _GroceryProductHit({required this.item, required this.store});

  final MenuItem item;
  final Restaurant store;
}

class _GroceryCategoryProductsScreenState extends State<GroceryCategoryProductsScreen> {
  final ApiService _api = ApiService();
  final LocationService _location = LocationService();
  final TextEditingController _search = TextEditingController();
  final List<_GroceryProductHit> _hits = [];
  bool _loading = true;
  String? _error;
  String _address = 'InstaKart delivery';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final stores = widget.storeId != null
          ? await _loadSingleStore(widget.storeId!)
          : await _loadNearbyStores();
      final hits = <_GroceryProductHit>[];
      for (final store in stores) {
        final items = await _loadStoreItems(store.id);
        for (final item in items.where(_matchesCategory)) {
          hits.add(_GroceryProductHit(item: item, store: store));
        }
      }
      _hits
        ..clear()
        ..addAll(hits);
    } catch (error) {
      _error = error.toString().replaceFirst('ApiException: ', '');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<List<Restaurant>> _loadSingleStore(int storeId) async {
    final response = await _api.get('${ApiConstants.restaurantDetails}/$storeId');
    final data = response is Map ? response['data'] : null;
    if (data is! Map || data['service_type'] != 'grocery') {
      throw ApiException('This merchant is not a InstaKart store.');
    }
    return [Restaurant.fromJson(Map<String, dynamic>.from(data))];
  }

  Future<List<Restaurant>> _loadNearbyStores() async {
    final saved = await _location.getSavedLocation();
    var lat = (saved?['lat'] as num?)?.toDouble();
    var lng = (saved?['lng'] as num?)?.toDouble();
    if (saved?['address']?.toString().trim().isNotEmpty == true) {
      _address = saved!['address'].toString();
    }
    if (lat == null || lng == null) {
      final current = await _location.getCurrentLocation();
      lat = current?.latitude;
      lng = current?.longitude;
    }
    if (lat == null || lng == null) {
      throw ApiException('Select a delivery address to browse InstaKart products.');
    }
    final response = await _api.get(ApiConstants.nearbyRestaurants, queryParams: {
      'lat': lat, 'lng': lng, 'radius': 100, 'service_type': 'grocery',
    }, includeAuth: false);
    final data = response is Map ? response['data'] : response;
    final raw = data is Map ? data['restaurants'] : data;
    return raw is List
        ? raw.whereType<Map>()
            .where((store) => store['service_type'] == 'grocery')
            .map((store) => Restaurant.fromJson(Map<String, dynamic>.from(store)))
            .toList()
        : <Restaurant>[];
  }

  Future<List<MenuItem>> _loadStoreItems(int storeId) async {
    final response = await _api.get('${ApiConstants.restaurantDetails}/$storeId/menu');
    final data = response is Map && response['data'] is Map
        ? Map<String, dynamic>.from(response['data'] as Map)
        : response is Map ? Map<String, dynamic>.from(response) : <String, dynamic>{};
    final raw = data['menu_items'] ?? data['items'] ?? data['menu'] ?? const [];
    return raw is List
        ? raw.whereType<Map>()
            .map((item) => MenuItem.fromJson(Map<String, dynamic>.from(item)))
            .toList()
        : <MenuItem>[];
  }

  bool _matchesCategory(MenuItem item) {
    final selectedId = widget.categoryId;
    if (selectedId != null &&
        (item.categoryId == selectedId ||
            item.globalCategoryId == selectedId ||
            item.globalSubcategoryId == selectedId)) {
      return true;
    }

    final category = widget.categoryName.trim().toLowerCase();
    if (category.isEmpty) return true;

    bool matches(String? value) => value?.trim().toLowerCase() == category;

    return matches(item.categoryName) ||
        matches(item.globalCategoryName) ||
        matches(item.subcategoryName);
  }

  List<_GroceryProductHit> get _visibleHits {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return _hits;
    return _hits.where((hit) {
      return hit.item.name.toLowerCase().contains(query) ||
          hit.store.name.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.categoryName.isEmpty ? 'InstaKart Products' : widget.categoryName;
    return _groceryThemed(context, Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded), onPressed: () => Navigator.pop(context)),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
          Text('Delivering to $_address', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xFF0F6B2D), fontWeight: FontWeight.w800)),
        ]),
        actions: [
          IconButton(onPressed: () => Navigator.pushNamed(context, '/assistant',
            arguments: const {'service_type': 'grocery'}), icon: const Icon(Icons.mic_none_rounded)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _groceryGreen))
          : _error != null ? _errorView() : _content(),
      bottomNavigationBar: _cartBar(),
    ));
  }

  Widget _content() {
    final products = _visibleHits;
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Row(children: [
          if (widget.categoryImage?.isNotEmpty == true) ...[
            Container(width: 58, height: 58, clipBehavior: Clip.antiAlias,
              decoration: const BoxDecoration(color: Color(0xFFF5F7F1), shape: BoxShape.circle),
              child: AppCachedImage(imageUrl: widget.categoryImage!, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Icons.shopping_basket_rounded, color: _groceryGreen))),
            const SizedBox(width: 12),
          ],
          Expanded(child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search in ${widget.categoryName}',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE1E5E2))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE1E5E2))),
            ),
          )),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            icon: const Icon(Icons.tune_rounded), tooltip: 'Filter',
            onSelected: (value) => setState(() {
              if (value == 'low') _hits.sort((a, b) => a.item.finalPrice.compareTo(b.item.finalPrice));
              if (value == 'high') _hits.sort((a, b) => b.item.finalPrice.compareTo(a.item.finalPrice));
              if (value == 'rating') _hits.sort((a, b) => (b.item.rating ?? 0).compareTo(a.item.rating ?? 0));
            }),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'low', child: Text('Price: Low to High')),
              PopupMenuItem(value: 'high', child: Text('Price: High to Low')),
              PopupMenuItem(value: 'rating', child: Text('Rating')),
            ],
          ),
        ]),
      )),
      if (products.isEmpty)
        const SliverFillRemaining(hasScrollBody: false, child: Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Text('No approved InstaKart products found in this category.', textAlign: TextAlign.center),
          ),
        ))
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 112),
          sliver: SliverGrid.builder(
            itemCount: products.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 6,
              crossAxisSpacing: 8,
              childAspectRatio: .48,
            ),
            itemBuilder: (context, index) {
              final hit = products[index];
              return Consumer<CartProvider>(builder: (context, cart, _) => GroceryProductCard(
                width: double.infinity,
                name: hit.item.name,
                price: hit.item.finalPrice,
                originalPrice: hit.item.discountedPrice == null ? null : hit.item.price,
                unit: hit.item.description,
                image: hit.item.imageUrl,
                images: hit.item.imageUrls,
                isAvailable: hit.item.isAvailable,
                unavailableLabel: hit.item.unavailableLabel,
                rating: hit.item.rating,
                totalOrders: hit.item.totalOrders,
                tags: hit.item.displayTags,
                stockQuantity: hit.item.stockQuantity,
                quantity: cart.quantityForItem(hit.item),
                onAdd: () => _addToCart(hit.item, hit.store),
                onRemove: () => cart.decrementQuantity(hit.item.id),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => GroceryProductDetailScreen(item: hit.item, store: hit.store),
                )),
              ));
            },
          ),
        ),
    ]);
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

  void _addToCart(MenuItem item, Restaurant store) {
    if (!item.isAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(item.unavailableLabel)),
      );
      return;
    }
    context.read<CartProvider>().addItem(item, store);
  }

  Widget _errorView() => Center(child: Padding(
    padding: const EdgeInsets.all(30),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text(_error!, textAlign: TextAlign.center),
      const SizedBox(height: 14),
      FilledButton(onPressed: _load, style: FilledButton.styleFrom(backgroundColor: _groceryGreen), child: const Text('Try again')),
    ]),
  ));
}
