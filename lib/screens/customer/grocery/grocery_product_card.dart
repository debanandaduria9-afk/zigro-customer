part of 'grocery.dart';

class GroceryProductCard extends StatelessWidget {
  const GroceryProductCard({
    super.key,
    required this.name,
    required this.price,
    this.originalPrice,
    this.unit,
    this.image,
    this.images = const [],
    this.width = 140,
    this.discountPercent,
    this.quantity = 0,
    this.isAvailable = true,
    this.unavailableLabel = 'Not available',
    this.rating,
    this.totalOrders,
    this.tags = const [],
    this.stockQuantity,
    required this.onAdd,
    this.onRemove,
    this.onTap,
  });

  factory GroceryProductCard.fromMap(
    Map<String, dynamic> item, {
    required int quantity,
    required VoidCallback onAdd,
    VoidCallback? onRemove,
    VoidCallback? onTap,
    double width = 140,
  }) =>
      GroceryProductCard(
        name: item['name']?.toString() ?? '',
        price: double.tryParse(
              (item['discounted_price'] ?? item['price'] ?? 0).toString(),
            ) ??
            0,
        originalPrice: item['discounted_price'] == null
            ? null
            : double.tryParse(item['price']?.toString() ?? ''),
        unit: (item['unit'] ?? item['weight'] ?? item['quantity_label'])
            ?.toString(),
        image: (item['image_url'] ?? item['image'])?.toString(),
        images: _imagesFrom(item),
        discountPercent: _discountPercent(item),
        isAvailable:
            item['is_orderable_now'] != false && item['is_available'] != false,
        unavailableLabel: (item['availability_status'] == 'restaurant_closed')
            ? 'Product not available'
            : (item['availability_status'] == 'out_of_stock'
                ? 'Out of stock'
                : 'Not available'),
        rating: double.tryParse((item['rating'] ?? '').toString()),
        totalOrders: int.tryParse((item['total_orders'] ?? '').toString()),
        tags: _tagsFrom(item['tags']),
        stockQuantity: int.tryParse((item['stock_quantity'] ?? '').toString()),
        width: width,
        quantity: quantity,
        onAdd: onAdd,
        onRemove: onRemove,
        onTap: onTap,
      );

  final String name;
  final double price;
  final double? originalPrice;
  final String? unit;
  final String? image;
  final List<String> images;
  final double width;
  final int? discountPercent;
  final int quantity;
  final bool isAvailable;
  final String unavailableLabel;
  final double? rating;
  final int? totalOrders;
  final List<String> tags;
  final int? stockQuantity;
  final VoidCallback onAdd;
  final VoidCallback? onRemove;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final discount = discountPercent ?? 0;
    final effectiveWidth = width.isFinite
        ? width
        : (MediaQuery.sizeOf(context).width - 48) / 3;
    final compact = effectiveWidth < 145;
    final imageHeight = compact ? 118.0 : 168.0;
    final carouselImages = images.isNotEmpty
        ? images
        : [
            if (image?.isNotEmpty == true) image!,
          ];
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        width: width.isFinite ? width : double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: const Color(0xFFE2E5E2)),
        ),
        child: InkWell(
          onTap: onTap,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
            SizedBox(
              height: imageHeight,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: const Color(0xFFF8F8FA),
                    child: _AutoProductImages(
                      images: carouselImages,
                      fit: BoxFit.cover,
                      fallback: _fallback(),
                    ),
                  ),
                  if (discount > 0)
                    Positioned(
                      left: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _groceryGreen,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '$discount% OFF',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
                    Padding(
                    padding: EdgeInsets.fromLTRB(7, compact ? 4 : 6, 7, 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      unit?.trim().isNotEmpty == true ? unit!.trim() : '1 unit',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF30343A),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: compact ? 3 : 5),
                    Wrap(
                      spacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '\u20B9${price.toStringAsFixed(0)}',
                          style: TextStyle(
                            color: Color(0xFF111827),
                            fontSize: compact ? 15 : 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (originalPrice != null)
                          Text(
                            '\u20B9${originalPrice!.toStringAsFixed(0)}',
                            style: const TextStyle(
                              color: Color(0xFF8E949A),
                              fontSize: 11,
                              decoration: TextDecoration.lineThrough,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                      ],
                    ),
                        if (discount > 0 && !compact) ...[
                      const SizedBox(height: 1),
                      Text(
                        '$discount% OFF on MRP',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF1B62B0),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                        SizedBox(height: compact ? 2 : 3),
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color(0xFF14181F),
                        fontSize: compact ? 11 : 13,
                        height: 1.13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (!compact && tags.isNotEmpty) ...[
                      SizedBox(height: compact ? 3 : 5),
                      Wrap(
                        spacing: 4,
                        runSpacing: 3,
                        children: tags
                            .take(2)
                            .map(
                              (tag) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF5F1D8),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: Text(
                                  tag,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: const Color(0xFF575030),
                                    fontSize: compact ? 8 : 9,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                    if (!compact &&
                        ((rating != null && rating! > 0) ||
                            (stockQuantity != null && stockQuantity! <= 5))) ...[
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (rating != null && rating! > 0)
                            _MetaChip(
                              icon: Icons.star_rounded,
                              iconColor: Color(0xFFFFC72C),
                              text:
                                  '${rating!.toStringAsFixed(1)}${(totalOrders ?? 0) > 0 ? ' ${_compactCount(totalOrders!)}' : ''}',
                            ),
                          if (stockQuantity != null && stockQuantity! <= 5)
                            _MetaChip(
                              icon: Icons.inventory_2_outlined,
                              iconColor: Color(0xFF697078),
                              text: '${stockQuantity!} left',
                            ),
                        ],
                      ),
                    ],
                    SizedBox(height: compact ? 6 : 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: _AddControl(
                        quantity: quantity,
                        isAvailable: isAvailable,
                        unavailableLabel: unavailableLabel,
                        onAdd: onAdd,
                        onRemove: onRemove,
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

  Widget _fallback() => const Center(
        child: Icon(
          Icons.shopping_basket_rounded,
          size: 54,
          color: Color(0xFFB5D8AA),
        ),
      );

  static int? _discountPercent(Map<String, dynamic> item) {
    final direct = int.tryParse(
      (item['discount_percent'] ?? item['discount_percentage'] ?? '')
          .toString(),
    );
    if (direct != null && direct > 0) return direct.clamp(1, 99);
    final original =
        double.tryParse((item['price'] ?? item['mrp'] ?? '').toString());
    final selling = double.tryParse(
      (item['discounted_price'] ?? item['final_price'] ?? '').toString(),
    );
    if (original == null ||
        selling == null ||
        original <= 0 ||
        selling >= original) {
      return null;
    }
    return ((original - selling) / original * 100).round().clamp(1, 99);
  }

  static List<String> _tagsFrom(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .map((tag) => tag?.toString().trim() ?? '')
        .where((tag) => tag.isNotEmpty)
        .toList(growable: false);
  }

  static List<String> _imagesFrom(Map<String, dynamic> item) {
    final images = <String>[];

    void addImage(dynamic value) {
      if (value == null) return;
      if (value is String) {
        final trimmed = value.trim();
        if (trimmed.isEmpty || trimmed == 'null') return;
        if (trimmed.startsWith('[') || trimmed.startsWith('{')) {
          try {
            addImage(jsonDecode(trimmed));
            return;
          } catch (_) {
            // Keep non-JSON URLs as-is.
          }
        }
        images.add(_resolveGroceryMediaUrl(trimmed));
        return;
      }
      if (value is Map) {
        for (final key in const [
          'url',
          'path',
          'image',
          'image_url',
          'thumbnail',
          'thumbnail_url',
          'file',
          'src',
        ]) {
          addImage(value[key]);
        }
        return;
      }
      if (value is List) {
        for (final image in value) {
          addImage(image);
        }
      }
    }

    for (final key in const [
      'images',
      'image_urls',
      'gallery',
      'gallery_images',
      'product_images',
      'media',
      'photos',
      'image_url',
      'image',
      'photo',
      'thumbnail',
      'thumb',
      'picture',
    ]) {
      addImage(item[key]);
    }

    final seen = <String>{};
    return images
        .where((image) => image.trim().isNotEmpty)
        .where((image) => seen.add(image))
        .toList(growable: false);
  }

  static String _compactCount(int value) {
    if (value >= 100000) {
      return '${(value / 100000).toStringAsFixed(value >= 1000000 ? 0 : 1)}L';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(value >= 10000 ? 0 : 1)}k';
    }
    return value.toString();
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.icon,
    required this.iconColor,
    required this.text,
  });

  final IconData icon;
  final Color iconColor;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: iconColor),
          const SizedBox(width: 2),
          Text(
            text,
            style: const TextStyle(
              color: Color(0xFF697078),
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      );
}

class _AutoProductImages extends StatefulWidget {
  const _AutoProductImages({
    required this.images,
    required this.fit,
    required this.fallback,
  });

  final List<String> images;
  final BoxFit fit;
  final Widget fallback;

  @override
  State<_AutoProductImages> createState() => _AutoProductImagesState();
}

class _AutoProductImagesState extends State<_AutoProductImages> {
  late final PageController _controller;
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
    _start();
  }

  @override
  void didUpdateWidget(covariant _AutoProductImages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.images.join('|') != widget.images.join('|')) {
      _index = 0;
      _timer?.cancel();
      _timer = null;
      if (_controller.hasClients) {
        _controller.jumpToPage(0);
      }
      _start();
    }
  }

  void _start() {
    if (widget.images.length < 2) return;
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_index + 1) % widget.images.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.images.isEmpty) return widget.fallback;
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _controller,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: widget.images.length,
          onPageChanged: (index) => setState(() => _index = index),
          itemBuilder: (_, index) => AppCachedImage(
            imageUrl: widget.images[index],
            fit: widget.fit,
            errorBuilder: (_, __, ___) => widget.fallback,
          ),
        ),
        if (widget.images.length > 1)
          Positioned(
            left: 6,
            bottom: 6,
            child: Row(
              children: List.generate(
                  widget.images.length > 5 ? 5 : widget.images.length, (dot) {
                final active = dot == (_index > 4 ? 4 : _index);
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.only(right: 3),
                  width: active ? 14 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: active
                        ? const Color(0xFF5D6570)
                        : const Color(0xFFD7DADF),
                    borderRadius: BorderRadius.circular(99),
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }
}

class _AddControl extends StatelessWidget {
  const _AddControl({
    required this.quantity,
    required this.isAvailable,
    required this.unavailableLabel,
    required this.onAdd,
    required this.onRemove,
  });

  final int quantity;
  final bool isAvailable;
  final String unavailableLabel;
  final VoidCallback onAdd;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    if (!isAvailable) {
      return Container(
        width: 84,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFD8DDD8)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          unavailableLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFF7A807A),
            fontSize: 9,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    if (quantity <= 0) {
      return SizedBox(
        width: 84,
        height: 38,
        child: OutlinedButton(
          onPressed: onAdd,
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: _groceryGreen,
            side: const BorderSide(color: _groceryGreen),
            padding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text(
            'ADD',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
        ),
      );
    }

    return Container(
      width: 92,
      height: 38,
      decoration: BoxDecoration(
        color: _groceryGreen,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          IconButton(
            onPressed: onRemove,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 28),
            icon: const Icon(Icons.remove, color: Colors.white, size: 16),
          ),
          Text(
            '$quantity',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          IconButton(
            onPressed: onAdd,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 28),
            icon: const Icon(Icons.add, color: Colors.white, size: 16),
          ),
        ],
      ),
    );
  }
}
