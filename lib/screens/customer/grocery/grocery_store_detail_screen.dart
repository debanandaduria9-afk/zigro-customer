part of 'grocery.dart';

class GroceryStoreDetailScreen extends StatefulWidget {
  const GroceryStoreDetailScreen({
    super.key,
    required this.storeId,
    required this.storeSeed,
  });

  final int storeId;
  final Map<String, dynamic> storeSeed;

  @override
  State<GroceryStoreDetailScreen> createState() => _GroceryStoreDetailScreenState();
}

class _GroceryStoreDetailScreenState extends State<GroceryStoreDetailScreen> {
  final ApiService _api = ApiService();
  final TextEditingController _searchController = TextEditingController();
  Restaurant? _store;
  Map<String, List<MenuItem>> _itemsByCategory = const {};
  Map<String, String> _categoryImages = const {};
  List<Map<String, dynamic>> _offers = const [];
  int _offerIndex = 0;
  _GroceryProductSort _sort = _GroceryProductSort.recommended;
  String _storeSearchQuery = '';
  int? _selectedBrandId;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Map<String, List<MenuItem>> get _visibleItemsByCategory {
    final query = _storeSearchQuery.trim().toLowerCase();
    final filtered = <String, List<MenuItem>>{};
    for (final entry in _itemsByCategory.entries) {
      final items = entry.value.where((item) =>
          (_selectedBrandId == null || item.brandId == _selectedBrandId) &&
          (query.isEmpty ||
          item.name.toLowerCase().contains(query) ||
          (item.description ?? '').toLowerCase().contains(query) ||
          (item.brandName ?? '').toLowerCase().contains(query) ||
          entry.key.toLowerCase().contains(query))).toList();
      if (items.isNotEmpty) filtered[entry.key] = items;
    }
    return filtered;
  }

  List<_GroceryBrandFilter> get _brandFilters {
    final byId = <int, _GroceryBrandFilter>{};
    for (final items in _itemsByCategory.values) {
      for (final item in items) {
        final id = item.brandId;
        final name = item.brandName?.trim();
        if (id != null && id > 0 && name != null && name.isNotEmpty) {
          byId[id] = _GroceryBrandFilter(id: id, name: name, image: item.brandImage);
        }
      }
    }
    final values = byId.values.toList()..sort((a, b) => a.name.compareTo(b.name));
    return values;
  }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait<dynamic>([
        _api.get('${ApiConstants.restaurantDetails}/${widget.storeId}'),
        _api.get('${ApiConstants.restaurantDetails}/${widget.storeId}/menu'),
        _api.get('${ApiConstants.activeOffers}?restaurant_id=${widget.storeId}'),
      ]);
      final detailData = results[0] is Map ? results[0]['data'] : null;
      if (detailData is! Map || detailData['service_type'] != 'grocery') {
        throw ApiException('This merchant is not a InstaKart store.');
      }
      _store = Restaurant.fromJson(Map<String, dynamic>.from(detailData));

      final menuResponse = results[1];
      final data = menuResponse is Map && menuResponse['data'] is Map
          ? Map<String, dynamic>.from(menuResponse['data'] as Map)
          : menuResponse is Map ? Map<String, dynamic>.from(menuResponse) : <String, dynamic>{};
      final raw = data['menu_items'] ?? data['items'] ?? data['menu'] ?? const [];
      final items = raw is List
          ? raw.whereType<Map>().map((e) => MenuItem.fromJson(Map<String, dynamic>.from(e))).toList()
          : <MenuItem>[];
      final grouped = <String, List<MenuItem>>{};
      for (final item in items) {
        final category = item.categoryName?.trim().isNotEmpty == true
            ? item.categoryName!.trim() : 'All Products';
        grouped.putIfAbsent(category, () => []).add(item);
      }
      _itemsByCategory = grouped;
      final rawCategories = data['categories'];
      if (rawCategories is List) {
        _categoryImages = {
          for (final rawCategory in rawCategories.whereType<Map>())
            if (rawCategory['name']?.toString().trim().isNotEmpty == true &&
                _categoryImage(rawCategory)?.isNotEmpty == true)
              rawCategory['name'].toString().trim(): _categoryImage(rawCategory)!,
        };
      }
      final offerData = results[2] is Map ? results[2]['data'] : null;
      _offers = offerData is List
          ? offerData.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : const [];
    } catch (error) {
      _error = error.toString().replaceFirst('ApiException: ', '');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _groceryThemed(context, Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded), onPressed: () => Navigator.pop(context)),
        actions: [
          const SizedBox(width: 6),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _groceryGreen))
          : _error != null ? _errorView() : _content(),
      bottomNavigationBar: _cartBar(),
    ));
  }

  Widget _content() {
    final store = _store!;
    final visibleItems = _visibleItemsByCategory;
    final logo = store.logoUrl.isNotEmpty
        ? store.logoUrl
        : (widget.storeSeed['logo_image'] ?? widget.storeSeed['logo'] ?? widget.storeSeed['image'])?.toString();
    return ListView(
      padding: const EdgeInsets.only(bottom: 112),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Container(
              width: 96, height: 96, clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: const Color(0xFFE8F4D8), borderRadius: BorderRadius.circular(22)),
              child: logo?.isNotEmpty == true
                  ? AppCachedImage(imageUrl: logo!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _logoFallback())
                  : _logoFallback(),
            ),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(store.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 25, height: 1.08, fontWeight: FontWeight.w800))),
                if (store.isVerified) const Icon(Icons.verified_rounded, color: _groceryGreen, size: 24),
              ]),
              const SizedBox(height: 7),
              Text(store.cuisine.join(', '), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Color(0xFF5F635F))),
              const SizedBox(height: 9),
              Wrap(spacing: 8, runSpacing: 5, crossAxisAlignment: WrapCrossAlignment.center, children: [
                const Icon(Icons.star_rounded, color: Color(0xFFFFB000), size: 19),
                Text(store.rating.toStringAsFixed(1), style: const TextStyle(fontWeight: FontWeight.w800)),
                const Text('•', style: TextStyle(color: Color(0xFF8B8E8B))),
                const Icon(Icons.schedule_rounded, color: _groceryGreen, size: 18),
                Text(store.deliveryEtaLabel),
                if (store.deliveryFee == 0) ...[
                  const Text('•', style: TextStyle(color: Color(0xFF8B8E8B))),
                  const Text('Free delivery', style: TextStyle(color: _groceryGreen, fontWeight: FontWeight.w800)),
                ],
              ]),
            ])),
          ]),
        ),
        if (_offers.isNotEmpty) ...[
          const SizedBox(height: 18),
          _offerCarousel(),
        ],
        const SizedBox(height: 22),
        Container(height: 1, color: const Color(0xFFF0F1EE)),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
          child: Row(children: [
            Expanded(child: Container(height: 48, padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(border: Border.all(color: const Color(0xFFDDE0DB)), borderRadius: BorderRadius.circular(10)),
              child: Row(children: [
                const Icon(Icons.search_rounded, color: Color(0xFF8D918D)),
                const SizedBox(width: 9),
                Expanded(child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _storeSearchQuery = value),
                  decoration: InputDecoration(
                    hintText: 'Search in ${store.name}',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                )),
                if (_storeSearchQuery.isNotEmpty)
                  IconButton(icon: const Icon(Icons.close_rounded, size: 18), onPressed: () => setState(() {
                    _searchController.clear();
                    _storeSearchQuery = '';
                  })),
              ]),
            )),
            const SizedBox(width: 10),
            OutlinedButton(onPressed: _showFilterSheet, child: const Icon(Icons.tune_rounded),
              style: OutlinedButton.styleFrom(foregroundColor: Colors.black, minimumSize: const Size(52, 48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), side: const BorderSide(color: Color(0xFFDDE0DB)))),
          ]),
        ),
        if (visibleItems.isNotEmpty) ...[
          if (_brandFilters.isNotEmpty) _brandRail(),
          _categoryRail(),
          ...visibleItems.entries.map(_categoryShelf),
        ] else
          const Padding(padding: EdgeInsets.all(50), child: Center(
            child: Text('This store has no approved InstaKart products yet.', textAlign: TextAlign.center))),
      ],
    );
  }

  Widget _facts(Restaurant store) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18),
    child: Row(children: [
      _fact(Icons.shopping_bag_outlined, 'Min. Order', '₹${store.minOrderAmount.toStringAsFixed(0)}'),
      const SizedBox(width: 8),
      _fact(Icons.delivery_dining_rounded, 'Delivery Fee', store.deliveryFee == 0 ? 'Free' : '₹${store.deliveryFee.toStringAsFixed(0)}'),
      const SizedBox(width: 8),
      _fact(Icons.payments_outlined, 'Payment', 'Online / COD'),
    ]),
  );

  Widget _fact(IconData icon, String label, String value) => Expanded(child: Container(
    height: 82, padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: Colors.white,
      borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE0E3DE))),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, color: _groceryGreen, size: 24), const SizedBox(height: 4),
      Text(label, maxLines: 1, style: const TextStyle(fontSize: 10)),
      Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
    ]),
  ));

  Widget _categoryRail() => SizedBox(
    height: 126,
    child: ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 4), scrollDirection: Axis.horizontal,
      itemCount: _itemsByCategory.length, separatorBuilder: (_, __) => const SizedBox(width: 12),
      itemBuilder: (_, index) {
        final entry = _itemsByCategory.entries.elementAt(index);
        final image = _categoryImages[entry.key];
        return SizedBox(width: 76, child: Column(children: [
          Container(width: 68, height: 68, clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(color: Color(0xFFF7F5EC), shape: BoxShape.circle),
            child: image?.isNotEmpty == true ? AppCachedImage(imageUrl: image!, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(Icons.shopping_basket_rounded, color: _groceryGreen))
              : const Icon(Icons.shopping_basket_rounded, color: _groceryGreen)),
          const SizedBox(height: 6),
          Text(entry.key, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, height: 1.1, fontWeight: FontWeight.w800)),
        ]));
      },
    ),
  );

  Widget _brandRail() => SizedBox(
    height: 104,
    child: ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
      scrollDirection: Axis.horizontal,
      itemCount: _brandFilters.length + 1,
      separatorBuilder: (_, __) => const SizedBox(width: 10),
      itemBuilder: (_, index) {
        final all = index == 0;
        final brand = all ? null : _brandFilters[index - 1];
        final selected = all ? _selectedBrandId == null : _selectedBrandId == brand!.id;
        return InkWell(
          onTap: () => setState(() => _selectedBrandId = all ? null : brand!.id),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 86,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFFEAF7DF) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected ? _groceryGreen : const Color(0xFFE0E3DE)),
            ),
            child: Column(children: [
              Expanded(child: all
                  ? const Icon(Icons.apps_rounded, color: _groceryGreen, size: 30)
                  : (brand!.image?.isNotEmpty == true
                      ? AppCachedImage(imageUrl: brand.image!, fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(Icons.sell_rounded, color: _groceryGreen))
                      : const Icon(Icons.sell_rounded, color: _groceryGreen))),
              const SizedBox(height: 5),
              Text(all ? 'All Brands' : brand!.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: selected ? _groceryGreen : Colors.black)),
            ]),
          ),
        );
      },
    ),
  );

  Widget _categoryShelf(MapEntry<String, List<MenuItem>> entry) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: Column(children: [
      Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Row(children: [
        Expanded(child: Text(entry.key, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800))),
        InkWell(
          onTap: () => Navigator.pushNamed(context, '/service/grocery/category-products', arguments: {
            'service_type': 'grocery',
            'store_id': _store!.id,
            'category': entry.key,
            'title': entry.key,
          }),
          child: const Row(children: [
            Text('View All', style: TextStyle(color: _groceryGreen, fontWeight: FontWeight.w800)),
            SizedBox(width: 4), Icon(Icons.arrow_forward_rounded, color: _groceryGreen, size: 19),
          ]),
        ),
      ])),
      const SizedBox(height: 10),
      SizedBox(height: entry.value.length > 4 ? 520 : 252, child: GridView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 18), scrollDirection: Axis.horizontal,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: entry.value.length > 4 ? 2 : 1,
          mainAxisSpacing: 8, crossAxisSpacing: 8, mainAxisExtent: 140),
        itemCount: _sorted(entry.value).take(8).length,
        itemBuilder: (_, i) {
          final item = _sorted(entry.value)[i];
          return Consumer<CartProvider>(builder: (context, cart, _) => GroceryProductCard(
            name: item.name,
            price: item.finalPrice,
            originalPrice: item.discountedPrice == null ? null : item.price,
            unit: item.description,
            image: item.imageUrl,
            images: item.imageUrls,
            isAvailable: item.isAvailable,
            unavailableLabel: item.unavailableLabel,
            rating: item.rating,
            totalOrders: item.totalOrders,
            tags: item.displayTags,
            stockQuantity: item.stockQuantity,
            width: double.infinity,
            quantity: cart.quantityForItem(item),
            onAdd: () => _add(item),
            onRemove: () => cart.decrementQuantity(item.id),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => GroceryProductDetailScreen(item: item, store: _store!),
            )),
          ));
        },
      )),
    ]),
  );

  List<MenuItem> _sorted(List<MenuItem> source) {
    final items = [...source];
    switch (_sort) {
      case _GroceryProductSort.priceLow:
        items.sort((a, b) => a.finalPrice.compareTo(b.finalPrice));
      case _GroceryProductSort.priceHigh:
        items.sort((a, b) => b.finalPrice.compareTo(a.finalPrice));
      case _GroceryProductSort.rating:
        items.sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
      case _GroceryProductSort.recommended:
        break;
    }
    return items;
  }

  void _showFilterSheet() {
    showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (sheetContext) => SafeArea(
      child: Padding(padding: const EdgeInsets.fromLTRB(18, 0, 18, 18), child: Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Sort products', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          for (final option in _GroceryProductSort.values)
            RadioListTile<_GroceryProductSort>(value: option, groupValue: _sort, activeColor: _groceryGreen,
              contentPadding: EdgeInsets.zero, title: Text(option.label), onChanged: (value) {
                if (value == null) return;
                setState(() => _sort = value);
                Navigator.pop(sheetContext);
              }),
        ])),
    ));
  }

  Widget _offerCarousel() => Column(children: [
    SizedBox(height: 126, child: PageView.builder(itemCount: _offers.length,
      onPageChanged: (index) => setState(() => _offerIndex = index), itemBuilder: (_, index) {
        final offer = _offers[index];
        final value = double.tryParse(offer['discount_value']?.toString() ?? '') ?? 0;
        final discount = offer['discount_type'] == 'percentage'
            ? '${value.toStringAsFixed(value % 1 == 0 ? 0 : 1)}% OFF'
            : '\u20B9${value.toStringAsFixed(0)} OFF';
        return Container(margin: const EdgeInsets.symmetric(horizontal: 18), padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: const LinearGradient(
            colors: [Color(0xFF075F31), Color(0xFF65B832)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
          child: Row(children: [
            const Icon(Icons.local_offer_rounded, color: Colors.white, size: 42), const SizedBox(width: 14),
            Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(discount, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
              Text(offer['title']?.toString() ?? offer['code']?.toString() ?? '', maxLines: 1,
                overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
              if (offer['code']?.toString().isNotEmpty == true)
                Text('Use code ${offer['code']}', style: const TextStyle(color: Color(0xFFE9FFD9), fontWeight: FontWeight.w800)),
            ])),
          ]));
      })),
    if (_offers.length > 1)
      Padding(
        padding: const EdgeInsets.only(top: 7),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            _offers.length,
            (index) => Container(
              width: index == _offerIndex ? 18 : 6,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: index == _offerIndex
                    ? _groceryGreen
                    : const Color(0xFFD4DDD0),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
      ),
  ]);

  String? _categoryImage(Map<dynamic, dynamic> category) {
    for (final key in const ['image_url', 'image', 'icon_url', 'icon']) {
      final value = category[key]?.toString().trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  void _add(MenuItem item) {
    if (_store == null) return;
    if (!item.isAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(item.unavailableLabel)),
      );
      return;
    }
    context.read<CartProvider>().addItem(item, _store!);
  }

  Widget _cartBar() => Consumer<CartProvider>(builder: (context, cart, _) {
    if (cart.itemCount == 0) return const SizedBox.shrink();
    return SafeArea(child: Container(
      margin: const EdgeInsets.fromLTRB(14, 8, 14, 10), padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      decoration: BoxDecoration(color: const Color(0xFFF7FBEF), borderRadius: BorderRadius.circular(22),
        boxShadow: const [BoxShadow(color: Color(0x18000000), blurRadius: 18, offset: Offset(0, 5))]),
      child: Row(children: [
        const Icon(Icons.shopping_basket_rounded, color: _groceryGreen, size: 36), const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('${cart.itemCount} Items | ₹${cart.subtotal.toStringAsFixed(0)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const Text('Your InstaKart cart', style: TextStyle(fontSize: 11, color: _groceryGreen)),
        ])),
        FilledButton(onPressed: () => Navigator.pushNamed(context, '/cart', arguments: {'service_type': 'grocery'}),
          style: FilledButton.styleFrom(backgroundColor: _groceryGreen, minimumSize: const Size(128, 50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25))),
          child: const Row(children: [Text('View Cart'), SizedBox(width: 7), Icon(Icons.arrow_forward_rounded)])),
      ]),
    ));
  });

  Widget _logoFallback() => const Icon(Icons.local_grocery_store_rounded, color: _groceryGreen, size: 42);

  Widget _errorView() => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
    Text(_error!, textAlign: TextAlign.center), const SizedBox(height: 12),
    FilledButton(onPressed: _load, style: FilledButton.styleFrom(backgroundColor: _groceryGreen), child: const Text('Try again')),
  ]));
}

class _GroceryBrandFilter {
  const _GroceryBrandFilter({required this.id, required this.name, this.image});
  final int id;
  final String name;
  final String? image;
}

enum _GroceryProductSort { recommended, priceLow, priceHigh, rating }

extension on _GroceryProductSort {
  String get label => switch (this) {
    _GroceryProductSort.recommended => 'Recommended',
    _GroceryProductSort.priceLow => 'Price: Low to High',
    _GroceryProductSort.priceHigh => 'Price: High to Low',
    _GroceryProductSort.rating => 'Rating',
  };
}
