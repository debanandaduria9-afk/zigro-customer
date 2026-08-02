part of 'grocery.dart';

class GroceryProductDetailScreen extends StatefulWidget {
  const GroceryProductDetailScreen({
    super.key,
    required this.item,
    required this.store,
  });

  final MenuItem item;
  final Restaurant store;

  @override
  State<GroceryProductDetailScreen> createState() =>
      _GroceryProductDetailScreenState();
}

class _GroceryProductDetailScreenState
    extends State<GroceryProductDetailScreen> {
  final ApiService _api = ApiService();
  final PageController _imageController = PageController();
  Timer? _imageTimer;
  List<MenuItem> _similarProducts = const [];
  List<MenuItem> _moreStoreProducts = const [];
  List<MenuItem> _recommendedProducts = const [];
  String? _refundPolicy;
  late bool _isFavorite;
  int _imageIndex = 0;
  int _selectedColorIndex = 0;
  int _selectedSizeIndex = 0;
  bool _loadingSimilar = true;

  MenuItem get item => widget.item;
  Restaurant get store => widget.store;

  @override
  void initState() {
    super.initState();
    _isFavorite = item.isFavorite;
    _startImageCarousel();
    _loadSimilarProducts();
    _loadRefundPolicy();
  }

  @override
  void dispose() {
    _imageTimer?.cancel();
    _imageController.dispose();
    super.dispose();
  }

  void _startImageCarousel() {
    if (item.imageUrls.length < 2) return;
    _imageTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || !_imageController.hasClients) return;
      final next = (_imageIndex + 1) % item.imageUrls.length;
      _imageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _loadSimilarProducts() async {
    setState(() => _loadingSimilar = true);
    try {
      final response = await _api.get(
        '${ApiConstants.restaurantDetails}/${store.id}/menu',
      );
      final data = response is Map && response['data'] is Map
          ? Map<String, dynamic>.from(response['data'] as Map)
          : response is Map
              ? Map<String, dynamic>.from(response)
              : <String, dynamic>{};
      final raw = data['menu_items'] ?? data['items'] ?? data['menu'] ?? const [];
      final allProducts = raw is List
          ? raw
              .whereType<Map>()
              .map((e) => MenuItem.fromJson(Map<String, dynamic>.from(e)))
              .where((product) => product.id != item.id)
              .where((product) => product.isAvailable)
              .toList(growable: false)
          : <MenuItem>[];
      final similar = allProducts
              .where((product) =>
                  item.categoryId == null ||
                  product.categoryId == item.categoryId ||
                  product.categoryName == item.categoryName)
              .take(12)
              .toList(growable: false);
      final similarIds = similar.map((product) => product.id).toSet();
      final moreStore = allProducts
          .where((product) => !similarIds.contains(product.id))
          .take(12)
          .toList(growable: false);
      final recommended = allProducts
          .where((product) =>
              product.isRecommended ||
              product.isBestseller ||
              (product.rating ?? 0) > 0)
          .take(12)
          .toList(growable: false);
      if (mounted) {
        setState(() {
          _similarProducts = similar;
          _moreStoreProducts = moreStore;
          _recommendedProducts = recommended;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _similarProducts = const [];
          _moreStoreProducts = const [];
          _recommendedProducts = const [];
        });
      }
    } finally {
      if (mounted) setState(() => _loadingSimilar = false);
    }
  }

  Future<void> _loadRefundPolicy() async {
    try {
      final response = await _api.get(ApiConstants.legalContent, includeAuth: false);
      final data = response is Map ? response['data'] : null;
      final refund = data is Map ? data['refund']?.toString().trim() : null;
      if (mounted && refund != null && refund.isNotEmpty) {
        setState(() => _refundPolicy = refund);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final quantity = cart.quantityForItem(item);
    final canOrder = item.isAvailable;

    return _groceryThemed(context, Scaffold(
      backgroundColor: const Color(0xFFF7F8FB),
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              _appBar(),
              SliverToBoxAdapter(child: _hero()),
              SliverToBoxAdapter(child: _highlights()),
              SliverToBoxAdapter(child: _colorVariants()),
              SliverToBoxAdapter(child: _sizeVariants()),
              SliverToBoxAdapter(child: _productInfo()),
              SliverToBoxAdapter(child: _storeAndPolicy()),
              SliverToBoxAdapter(child: _similarSection()),
              const SliverToBoxAdapter(child: SizedBox(height: 122)),
            ],
          ),
          if (cart.itemCount > 0)
            Positioned(
              left: 0,
              right: 0,
              bottom: 86 + MediaQuery.paddingOf(context).bottom,
              child: Center(child: _viewCartPill(cart)),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 14, 12),
          color: Colors.white,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _unitText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF111827),
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        Text(
                          '\u20B9${_selectedPrice.toStringAsFixed(0)}',
                          style: const TextStyle(
                            color: Color(0xFF111827),
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (item.discountedPrice != null)
                          Text(
                            'MRP \u20B9${item.price.toStringAsFixed(0)}',
                            style: const TextStyle(
                              color: Color(0xFF7A8087),
                              fontSize: 11,
                              decoration: TextDecoration.lineThrough,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                      ],
                    ),
                    const Text(
                      'Inclusive of all taxes',
                      style: TextStyle(
                        color: Color(0xFF7A8087),
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 152,
                height: 56,
                child: !canOrder
                    ? OutlinedButton(
                        onPressed: null,
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                        child: Text(
                          item.unavailableLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      )
                    : quantity == 0
                        ? FilledButton(
                            onPressed: () => _addToCart(item),
                            style: FilledButton.styleFrom(
                              backgroundColor: _groceryGreen,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            child: const Text(
                              'Add to cart',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )
                        : Container(
                            decoration: BoxDecoration(
                              color: _groceryGreen,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                IconButton(
                                  onPressed: () =>
                                      cart.decrementQuantity(item.id),
                                  icon: const Icon(
                                    Icons.remove,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  '$quantity',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => _addToCart(item),
                                  icon: const Icon(
                                    Icons.add,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    ));
  }

  SliverAppBar _appBar() => SliverAppBar(
        pinned: true,
        elevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        leading: IconButton.filledTonal(
          onPressed: () => Navigator.pop(context),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFF101318),
          ),
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 28),
        ),
        title: Text(
          item.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF171B21),
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton.filledTonal(
            onPressed: _toggleFavorite,
            style: IconButton.styleFrom(backgroundColor: Colors.white),
            icon: Icon(
              _isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: _isFavorite ? const Color(0xFFE32B42) : const Color(0xFF14181F),
            ),
          ),
          IconButton.filledTonal(
            onPressed: () => Navigator.pushNamed(context, '/service/grocery'),
            style: IconButton.styleFrom(backgroundColor: Colors.white),
            icon: const Icon(Icons.search_rounded),
          ),
          IconButton.filledTonal(
            onPressed: _shareProduct,
            style: IconButton.styleFrom(backgroundColor: Colors.white),
            icon: const Icon(Icons.ios_share_rounded),
          ),
          const SizedBox(width: 6),
        ],
      );

  Widget _hero() => Container(
        color: Colors.white,
        child: Column(
          children: [
            SizedBox(
              height: 330,
              width: double.infinity,
              child: item.imageUrls.isEmpty
                  ? _fallback()
                  : PageView.builder(
                      controller: _imageController,
                      itemCount: item.imageUrls.length,
                      onPageChanged: (index) => setState(() => _imageIndex = index),
                      itemBuilder: (_, index) => AppCachedImage(
                        imageUrl: item.imageUrls[index],
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => _fallback(),
                      ),
                    ),
            ),
            const SizedBox(height: 8),
            if (item.imageUrls.length > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(item.imageUrls.length, (index) {
                  final active = index == _imageIndex;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: active ? 16 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: active ? const Color(0xFF20242A) : const Color(0xFFD4D7DC),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  );
                }),
              ),
            const SizedBox(height: 16),
          ],
        ),
      );

  Widget _highlights() {
    final values = _highlightValues();
    if (values.isEmpty) return const SizedBox.shrink();
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: SizedBox(
        height: 62,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: values.length + 1,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            if (index == values.length) {
              return OutlinedButton(
                onPressed: _showDetailsSheet,
                style: OutlinedButton.styleFrom(
                  foregroundColor: _groceryGreen,
                  side: const BorderSide(color: _groceryGreen),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'View\ndetails',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                ),
              );
            }
            final entry = values[index];
            return Container(
              width: 116,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFEFF1F5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    entry.key,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF777E8A),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    entry.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF20242B),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _colorVariants() {
    if (item.colorVariants.isEmpty) return const SizedBox.shrink();
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Color options',
            style: TextStyle(
              color: Color(0xFF111827),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 86,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: item.colorVariants.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final variant = item.colorVariants[index];
                final selected = index == _selectedColorIndex;
                return InkWell(
                  onTap: () => setState(() => _selectedColorIndex = index),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 132,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFFEAF7DF)
                          : const Color(0xFFF8FAF7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected
                            ? _groceryGreen
                            : const Color(0xFFE1E7DE),
                        width: selected ? 1.4 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                      Container(
                        width: 42,
                        height: 42,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: _hexColor(variant.hex),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFD8DED5)),
                        ),
                        child: variant.image?.trim().isNotEmpty == true
                            ? AppCachedImage(
                                imageUrl: variant.image!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                              )
                            : null,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              variant.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF111827),
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _colorPriceLabel(variant),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _groceryGreen,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _sizeVariants() {
    if (item.variants.isEmpty) return const SizedBox.shrink();
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Size',
            style: TextStyle(
              color: Color(0xFF111827),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(item.variants.length, (index) {
              final variant = item.variants[index];
              final selected = index == _selectedSizeIndex;
              return ChoiceChip(
                selected: selected,
                label: Text(variant.name),
                selectedColor: const Color(0xFFEAF7DF),
                backgroundColor: Colors.white,
                side: BorderSide(
                  color: selected ? _groceryGreen : const Color(0xFFDDE3DA),
                ),
                labelStyle: TextStyle(
                  color: selected ? _groceryGreen : const Color(0xFF111827),
                  fontWeight: FontWeight.w800,
                ),
                onSelected: (_) => setState(() => _selectedSizeIndex = index),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _productInfo() => Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (item.preparationTime != null) ...[
                  const Icon(
                    Icons.schedule_rounded,
                    color: Color(0xFF6C727B),
                    size: 15,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${item.preparationTime} mins',
                    style: const TextStyle(
                      color: Color(0xFF6C727B),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                if (item.rating != null && item.rating! > 0) ...[
                  const Icon(
                    Icons.star_rounded,
                    color: Color(0xFFFFC72C),
                    size: 16,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '${item.rating!.toStringAsFixed(1)}${item.totalOrders > 0 ? ' (${item.totalOrders})' : ''}',
                    style: const TextStyle(
                      color: Color(0xFF6C727B),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Text(
              item.name,
              style: const TextStyle(
                color: Color(0xFF111827),
                fontSize: 21,
                height: 1.15,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _unitText,
              style: const TextStyle(
                color: Color(0xFF242A31),
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                Text(
                  '\u20B9${_selectedPrice.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (item.discountedPrice != null)
                  Text(
                    'MRP \u20B9${item.price.toStringAsFixed(0)}',
                    style: const TextStyle(
                      color: Color(0xFF8B929A),
                      fontSize: 13,
                      decoration: TextDecoration.lineThrough,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                if (item.discountPercent > 0)
                  Text(
                    '\u20B9${(item.price - item.finalPrice).toStringAsFixed(0)} OFF',
                    style: const TextStyle(
                      color: Color(0xFF1B62B0),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
            if (item.description?.trim().isNotEmpty == true) ...[
              const SizedBox(height: 12),
              Text(
                item.description!,
                style: const TextStyle(
                  color: Color(0xFF59606A),
                  fontSize: 13,
                  height: 1.35,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
            if (item.displayTags.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: item.displayTags.take(4).map(_tagChip).toList(),
              ),
            ],
          ],
        ),
      );

  Widget _storeAndPolicy() => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          children: [
            if (item.brandName?.trim().isNotEmpty == true)
              _navigationTile(
                image: item.brandImage,
                icon: Icons.sell_rounded,
                title: item.brandName!,
                subtitle: 'Explore brand products',
                onTap: () => Navigator.pushNamed(
                  context,
                  '/service/grocery/brand-products',
                  arguments: {
                    'service_type': 'grocery',
                    'brand_id': item.brandId,
                    'brand': item.brandName,
                    'title': item.brandName,
                    'image': item.brandImage,
                  },
                ),
              ),
            _navigationTile(
              image: store.logoUrl.isNotEmpty ? store.logoUrl : null,
              icon: Icons.storefront_rounded,
              title: store.name,
              subtitle: 'Explore all products',
              onTap: () => Navigator.pushNamed(
                context,
                '/service/grocery/store',
                arguments: {'store_id': store.id, 'store': store.toJson()},
              ),
            ),
            if (item.replacementAvailable)
              _navigationTile(
                icon: Icons.inventory_2_outlined,
                title: 'Replacement available',
                subtitle: item.replacementPolicy?.trim().isNotEmpty == true
                    ? 'View replacement policy'
                    : 'Available for eligible issues',
                onTap: () => _showPolicyPopup(
                  'Replacement policy',
                  item.replacementPolicy?.trim() ??
                      'Replacement is available for this product.',
                ),
              ),
            if (_refundPolicy?.trim().isNotEmpty == true)
              _navigationTile(
                icon: Icons.receipt_long_rounded,
                title: 'Refund policy',
                subtitle: 'View refund terms',
                onTap: () => _showPolicyPopup('Refund policy', _refundPolicy!.trim()),
              ),
          ],
        ),
      );

  Widget _similarSection() {
    if (_loadingSimilar) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator(color: _groceryGreen)),
      );
    }
    if (_similarProducts.isEmpty &&
        _moreStoreProducts.isEmpty &&
        _recommendedProducts.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      children: [
        _productListSection('Similar products', _similarProducts),
        _productListSection('More products in store', _moreStoreProducts),
        _productListSection('Recommended for you', _recommendedProducts),
      ],
    );
  }

  Widget _productListSection(String title, List<MenuItem> products) {
    if (products.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
      decoration: const BoxDecoration(color: Colors.white),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF111827),
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            itemCount: products.length,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 6,
              crossAxisSpacing: 8,
              childAspectRatio: .48,
            ),
            itemBuilder: (context, index) {
              final product = products[index];
              return Consumer<CartProvider>(
                builder: (context, cart, _) => GroceryProductCard(
                  width: double.infinity,
                  name: product.name,
                  price: product.finalPrice,
                  originalPrice:
                      product.discountedPrice == null ? null : product.price,
                  unit: _unitFor(product),
                  image: product.imageUrl,
                  images: product.imageUrls,
                  discountPercent: product.discountPercent.toInt(),
                  quantity: cart.quantityForItem(product),
                  isAvailable: product.isAvailable,
                  unavailableLabel: product.unavailableLabel,
                  rating: product.rating,
                  totalOrders: product.totalOrders,
                  tags: product.displayTags,
                  stockQuantity: product.stockQuantity,
                  onAdd: () => _addToCart(product),
                  onRemove: () => cart.decrementQuantity(product.id),
                  onTap: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(
                      builder: (_) => GroceryProductDetailScreen(
                        item: product,
                        store: store,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _navigationTile({
    String? image,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) =>
      Container(
        color: Colors.white,
        margin: const EdgeInsets.only(bottom: 1),
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: Container(
            width: 44,
            height: 44,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFFF5F7F4),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE7EAE6)),
            ),
            child: image?.isNotEmpty == true
                ? AppCachedImage(
                    imageUrl: image!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        Icon(icon, color: _groceryGreen),
                  )
                : Icon(icon, color: _groceryGreen),
          ),
          title: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF111827),
              fontWeight: FontWeight.w800,
            ),
          ),
          subtitle: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF69707A),
              fontSize: 12,
              fontWeight: FontWeight.w400,
            ),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
        ),
      );

  Widget _viewCartPill(CartProvider cart) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => Navigator.pushNamed(
            context,
            '/cart',
            arguments: {'service_type': 'grocery'},
          ),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 58,
            padding: const EdgeInsets.fromLTRB(14, 7, 18, 7),
            decoration: BoxDecoration(
              color: _groceryGreen,
              borderRadius: BorderRadius.circular(999),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  clipBehavior: Clip.antiAlias,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: item.imageUrl.isNotEmpty
                      ? AppCachedImage(
                          imageUrl: item.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.shopping_basket_rounded,
                            color: _groceryGreen,
                          ),
                        )
                      : const Icon(
                          Icons.shopping_basket_rounded,
                          color: _groceryGreen,
                        ),
                ),
                const SizedBox(width: 12),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'View cart',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${cart.itemCount} item${cart.itemCount == 1 ? '' : 's'}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 18),
                const Icon(Icons.chevron_right_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
      );

  Widget _tagChip(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F1D8),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFF575030),
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      );

  void _showDetailsSheet() {
    final rows = _detailsRows();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.46,
        maxChildSize: 0.92,
        builder: (context, controller) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
          ),
          child: Column(
            children: [
              Transform.translate(
                offset: const Offset(0, -58),
                child: IconButton.filled(
                  onPressed: () => Navigator.pop(sheetContext),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFF20242C),
                    foregroundColor: Colors.white,
                    fixedSize: const Size(48, 48),
                  ),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
              Expanded(
                child: ListView(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF7F8FA),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE6E9EE)),
                          ),
                          child: item.imageUrl.isNotEmpty
                              ? AppCachedImage(
                                  imageUrl: item.imageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => _fallback(),
                                )
                              : _fallback(),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            item.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF111827),
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    const Text(
                      'Highlights',
                      style: TextStyle(
                        color: Color(0xFF111827),
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _highlightValues()
                          .map((entry) => _sheetHighlight(entry.key, entry.value))
                          .toList(),
                    ),
                    const SizedBox(height: 28),
                    const Text(
                      'All details',
                      style: TextStyle(
                        color: Color(0xFF111827),
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _CollapsibleDetailPanel(title: 'Key Information', rows: rows),
                    if (item.description?.trim().isNotEmpty == true) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Description',
                        style: TextStyle(
                          color: Color(0xFF111827),
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.description!.trim(),
                        style: const TextStyle(
                          color: Color(0xFF4E5662),
                          fontSize: 14,
                          height: 1.4,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sheetHighlight(String label, String value) => Container(
        width: 128,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFFF8F9FC),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF717986),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF303741),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );

  Widget _detailPanel(String title, List<MapEntry<String, String>> rows) =>
      Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF7F8FB),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: Color(0xFF20242B),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_up_rounded),
                ],
              ),
            ),
            const Divider(height: 1),
            ...rows.map(
              (row) => Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 138,
                      child: Text(
                        row.key,
                        style: const TextStyle(
                          color: Color(0xFF303741),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        row.value,
                        style: const TextStyle(
                          color: Color(0xFF4E5662),
                          fontSize: 13,
                          height: 1.25,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  List<MapEntry<String, String>> _highlightValues() {
    final rows = <MapEntry<String, String>>[
      MapEntry('Quantity', _unitText),
      if (item.brandName?.trim().isNotEmpty == true)
        MapEntry('Brand', item.brandName!.trim()),
      if (item.categoryName?.trim().isNotEmpty == true)
        MapEntry('Category', item.categoryName!.trim()),
      ...item.customFields.entries.take(3),
      if (item.stockQuantity != null)
        MapEntry('Stock', '${item.stockQuantity} left'),
      if (item.sku?.trim().isNotEmpty == true)
        MapEntry('SKU', item.sku!.trim()),
      if (item.preparationTime != null)
        MapEntry('Delivery', '${item.preparationTime} mins'),
    ];
    return rows.take(6).toList(growable: false);
  }

  List<MapEntry<String, String>> _detailsRows() {
    final rows = <MapEntry<String, String>>[
      MapEntry('Product Name', item.name),
      MapEntry('Store', store.name),
      MapEntry('Quantity', _unitText),
      if (item.brandName?.trim().isNotEmpty == true)
        MapEntry('Brand', item.brandName!.trim()),
      if (item.categoryName?.trim().isNotEmpty == true)
        MapEntry('Category', item.categoryName!.trim()),
      ...item.customFields.entries,
      if (item.colorVariants.isNotEmpty)
        MapEntry(
          'Colors',
          item.colorVariants.map((variant) => variant.name).join(', '),
        ),
      MapEntry('Availability', item.isAvailable ? 'Available' : item.unavailableLabel),
      if (item.stockQuantity != null)
        MapEntry('Stock', '${item.stockQuantity} left'),
      if (item.sku?.trim().isNotEmpty == true)
        MapEntry('SKU', item.sku!.trim()),
      if (item.rating != null && item.rating! > 0)
        MapEntry('Rating', item.rating!.toStringAsFixed(1)),
    ];

    for (final option in [...item.variants, ...item.addOns]) {
      option.customFields.forEach((key, value) {
        if (key.trim().isNotEmpty && value.trim().isNotEmpty) {
          rows.add(MapEntry(key.trim(), value.trim()));
        }
      });
    }
    return rows;
  }

  Future<void> _toggleFavorite() async {
    final next = !_isFavorite;
    setState(() => _isFavorite = next);
    try {
      await _api.post(
        next
            ? ApiConstants.favoriteMenuItem(item.id)
            : ApiConstants.removeFavoriteMenuItem(item.id),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isFavorite = !next);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('ApiException: ', ''))),
      );
    }
  }

  Future<void> _shareProduct() async {
    final price = 'Rs ${item.finalPrice.toStringAsFixed(0)}';
    final storeName = store.name.trim().isEmpty ? 'this InstaKart store' : store.name.trim();
    await Share.share(
      '${item.name}\n$price at $storeName',
      subject: item.name,
    );
  }

  void _showPolicyPopup(String title, String content) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: Color(0xFF111827),
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                content,
                style: const TextStyle(
                  color: Color(0xFF4E5662),
                  fontSize: 14,
                  height: 1.4,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _addToCart(MenuItem product) {
    if (!product.isAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(product.unavailableLabel)),
      );
      return;
    }
    context.read<CartProvider>().addItem(
          product,
          store,
          selectedVariant: _selectedSize,
          selectedAddOns: [
            if (_selectedColor != null)
              MenuOption(
                name: 'Color: ${_selectedColor!.name}',
                price: _selectedColorPriceDelta,
              ),
          ],
        );
  }

  String get _unitText => _unitFor(item);

  ProductColorVariant? get _selectedColor => item.colorVariants.isEmpty
      ? null
      : item.colorVariants[
          _selectedColorIndex.clamp(0, item.colorVariants.length - 1)];

  MenuOption? get _selectedSize => item.variants.isEmpty
      ? null
      : item.variants[_selectedSizeIndex.clamp(0, item.variants.length - 1)];

  double get _selectedColorPriceDelta {
    final color = _selectedColor;
    if (color == null || color.priceMode != 'custom' || color.price == null) {
      return 0;
    }
    return (color.price! - item.finalPrice).clamp(0, double.infinity).toDouble();
  }

  double get _selectedPrice {
    final color = _selectedColor;
    final base =
        color != null && color.priceMode == 'custom' && color.price != null
            ? color.price!
            : item.finalPrice;
    return base + (_selectedSize?.price ?? 0);
  }

  String _unitFor(MenuItem product) {
    final description = product.description?.trim() ?? '';
    if (description.isNotEmpty && description.length <= 28) {
      return description;
    }
    return '1 unit';
  }

  Color _hexColor(String? value) {
    final raw = value?.replaceAll('#', '').trim() ?? '';
    if (raw.length != 6) return const Color(0xFFF4F6F2);
    final parsed = int.tryParse('FF$raw', radix: 16);
    return parsed == null ? const Color(0xFFF4F6F2) : Color(parsed);
  }

  String _colorPriceLabel(ProductColorVariant variant) {
    if (variant.priceMode == 'custom' && variant.price != null) {
      return 'Rs ${variant.price!.toStringAsFixed(0)}';
    }
    return 'Same price';
  }

  Widget _fallback() => const Center(
        child: Icon(
          Icons.shopping_basket_rounded,
          size: 88,
          color: Color(0xFFB5D8AA),
        ),
      );
}

class _CollapsibleDetailPanel extends StatefulWidget {
  const _CollapsibleDetailPanel({required this.title, required this.rows});

  final String title;
  final List<MapEntry<String, String>> rows;

  @override
  State<_CollapsibleDetailPanel> createState() => _CollapsibleDetailPanelState();
}

class _CollapsibleDetailPanelState extends State<_CollapsibleDetailPanel> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF7F8FB),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: const TextStyle(
                          color: Color(0xFF20242B),
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Icon(_expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded),
                  ],
                ),
              ),
            ),
            if (_expanded) ...[
              const Divider(height: 1),
              ...widget.rows.map(
                (row) => Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 138,
                        child: Text(
                          row.key,
                          style: const TextStyle(
                            color: Color(0xFF303741),
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          row.value,
                          style: const TextStyle(
                            color: Color(0xFF4E5662),
                            fontSize: 13,
                            height: 1.25,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      );
}
