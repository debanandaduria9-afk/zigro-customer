part of 'grocery.dart';

class GroceryServiceScreen extends StatefulWidget {
  const GroceryServiceScreen({super.key});

  @override
  State<GroceryServiceScreen> createState() => _GroceryServiceScreenState();
}

class _GroceryServiceScreenState extends State<GroceryServiceScreen> {
  final ApiService _api = ApiService();
  final LocationService _location = LocationService();
  final TextEditingController _searchController = TextEditingController();
  final PageController _bannerController = PageController();
  Timer? _bannerTimer;
  List<Map<String, dynamic>> _sections = const [];
  List<Map<String, dynamic>> _banners = const [];
  List<Map<String, dynamic>> _stores = const [];
  String _address = 'Select delivery address';
  String _searchQuery = '';
  int _bannerIndex = 0;
  bool _loading = true;
  String? _error;

  static const Set<String> _bannerSectionTypes = {
    'hero_banner',
    'banner_carousel',
    'banners',
    'banner_strip',
    'promotional_banners',
    'promo_banner',
    'offer_banner',
  };
  static const Set<String> _categorySectionTypes = {
    'categories',
    'cuisine_grid',
    'category_grid',
    'category_scroller',
    'shop_by_category',
    'shop_by_categories',
  };
  static const Set<String> _productSectionTypes = {
    'popular_dishes',
    'popular_items',
    'recommended_items',
    'best_sellers',
    'product_shelf',
    'product_shelves',
    'product_rail',
    'product_grid',
    'product_scroller',
    'product_shelf_grid',
    'product_shelf_scroller',
    'shelf_products',
    'menu_items',
    'featured_products',
    'featured_items',
    'products_for_you',
  };
  static const Set<String> _subcategoryProductSectionTypes = {
    'subcategory_product_sections',
    'subcategory_products',
    'sub_category_products',
    'subcategory_shelves',
  };
  static const Set<String> _storeSectionTypes = {
    'restaurant_grid',
    'featured_restaurants',
    'recommended_for_you',
    'nearby_restaurants',
    'popular_restaurants',
    'new_arrivals',
    'trending_near_you',
    'restaurant_discovery',
    'store_grid',
    'store_scroller',
    'nearby_stores',
    'popular_stores',
    'stores_near_you',
  };
  static const Set<String> _brandSectionTypes = {
    'shop_by_brand',
    'brands',
    'brand_grid',
    'shop_by_brands',
  };
  static const Set<String> _offerSectionTypes = {
    'admin_offers',
    'offers',
    'coupon_grid',
    'promo_codes',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _searchController.dispose();
    _bannerController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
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
        throw ApiException(
          'Select a delivery address to see nearby InstaKart stores.',
        );
      }
      _log(
        'load start lat=${lat.toStringAsFixed(6)} '
        'lng=${lng.toStringAsFixed(6)} radius=100',
      );
      final results = await Future.wait<dynamic>([
        _safeGroceryRequest(
          'home_sections',
          () => _api.get(
            ApiConstants.homeSections,
            queryParams: {
              'lat': lat,
              'lng': lng,
              'radius': 100,
              'service_type': 'grocery',
            },
            includeAuth: false,
          ),
          fallback: const {'success': false, 'data': <dynamic>[]},
        ),
        _safeGroceryRequest(
          'banners',
          () => _api.get(
            '${ApiConstants.bannersByType}/home',
            queryParams: const {'service_type': 'grocery'},
            includeAuth: false,
          ),
          fallback: const {'success': false, 'data': <dynamic>[]},
        ),
        _safeGroceryRequest(
          'nearby_stores',
          () => _api.get(
            ApiConstants.nearbyRestaurants,
            queryParams: {
              'lat': lat,
              'lng': lng,
              'radius': 100,
              'service_type': 'grocery',
            },
            includeAuth: false,
          ),
          fallback: const {
            'success': false,
            'data': {'restaurants': <dynamic>[]},
          },
        ),
      ]);
      final rawSections = _extract(results[0]);
      final rawBanners = _extract(results[1]);
      final rawStores = _extract(results[2], key: 'restaurants');

      _sections = rawSections
          .where(_matchesGroceryPayload)
          .where((section) => section['enabled'] != false)
          .toList(growable: false);
      _banners =
          rawBanners.where(_matchesGroceryPayload).toList(growable: false);
      _stores = rawStores.where(_matchesGroceryPayload).toList(growable: false);
      _syncBannerAutoplay();
      _logPayloadSummary(
        rawSections: rawSections,
        rawBanners: rawBanners,
        rawStores: rawStores,
      );
    } catch (error) {
      _error = error.toString().replaceFirst('ApiException: ', '');
      _log('load error $_error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _syncBannerAutoplay() {
    _bannerTimer?.cancel();
    _bannerTimer = null;
    _bannerIndex = 0;

    if (_headerBanners.length <= 1) return;

    _bannerTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_bannerController.hasClients) return;
      final banners = _headerBanners;
      if (banners.length <= 1) return;

      final next = (_bannerIndex + 1) % banners.length;
      _bannerController.animateToPage(
        next,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  Future<dynamic> _safeGroceryRequest(
    String label,
    Future<dynamic> Function() request, {
    required dynamic fallback,
  }) async {
    try {
      final response = await request();
      _log('$label success');
      return response;
    } catch (error) {
      _log(
        '$label failed: '
        '${error.toString().replaceFirst('ApiException: ', '')}',
      );
      return fallback;
    }
  }

  List<Map<String, dynamic>> _extract(dynamic response, {String? key}) {
    dynamic data = response is Map ? response['data'] : response;
    if (key != null && data is Map) data = data[key];
    return data is List
        ? data
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];
  }

  List<Map<String, dynamic>> _items(Map<String, dynamic> section) =>
      section['items'] is List
          ? (section['items'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : const [];

  bool _matchesGroceryPayload(Map<String, dynamic> item) {
    final serviceType = item['service_type']?.toString().trim();
    return serviceType == null ||
        serviceType.isEmpty ||
        serviceType == 'grocery';
  }

  String _sectionType(Map<String, dynamic> section) =>
      (section['type'] ?? section['section_type'] ?? '').toString();

  bool _bannerSection(Map<String, dynamic> section) =>
      _bannerSectionTypes.contains(_sectionType(section));

  bool _categorySection(Map<String, dynamic> section) =>
      _categorySectionTypes.contains(_sectionType(section));

  List<Map<String, dynamic>> get _categories {
    final section = _sections.cast<Map<String, dynamic>?>().firstWhere(
          (s) => s != null && _categorySection(s),
          orElse: () => null,
        );
    return section == null ? const [] : _items(section);
  }

  List<Map<String, dynamic>> get _headerBanners {
    for (final section in _sections) {
      if (_bannerSection(section) && _items(section).isNotEmpty) {
        return _items(section);
      }
    }
    return _banners;
  }

  String? _primaryHeaderBannerToken() {
    for (final section in _sections) {
      if (_bannerSection(section) && _items(section).isNotEmpty) {
        return section['token']?.toString();
      }
    }
    return null;
  }

  bool _productSection(Map<String, dynamic> section) {
    final type = _sectionType(section);
    return _productSectionTypes.contains(type) ||
        _items(section).any(_looksLikeProductItem);
  }

  bool _subcategoryProductSection(Map<String, dynamic> section) =>
      _subcategoryProductSectionTypes.contains(_sectionType(section));

  bool _storeSection(Map<String, dynamic> section) =>
      _storeSectionTypes.contains(_sectionType(section)) ||
      _items(section).any(_looksLikeStoreItem);

  bool _brandSection(Map<String, dynamic> section) =>
      _brandSectionTypes.contains(_sectionType(section)) ||
      _items(section).any(_looksLikeBrandItem);

  bool _offerSection(Map<String, dynamic> section) =>
      _offerSectionTypes.contains(_sectionType(section)) ||
      _items(section).any((item) => item['code'] != null);

  bool _looksLikeProductItem(Map<String, dynamic> item) {
    return item['price'] != null ||
        item['discounted_price'] != null ||
        item['menu_item_id'] != null ||
        item['master_menu_item_id'] != null;
  }

  bool _looksLikeStoreItem(Map<String, dynamic> item) {
    if (_looksLikeProductItem(item) || _looksLikeBrandItem(item)) return false;
    return item['restaurant_id'] != null ||
        item['logo_image'] != null ||
        item['delivery_time'] != null ||
        item['is_open'] != null ||
        item['rating'] != null;
  }

  bool _looksLikeBrandItem(Map<String, dynamic> item) {
    return item['brand_id'] != null ||
        item['brand_name'] != null ||
        item['brand_image'] != null;
  }

  void _log(String message) {
    debugPrint('[InstaKartHome] $message');
  }

  void _logPayloadSummary({
    required List<Map<String, dynamic>> rawSections,
    required List<Map<String, dynamic>> rawBanners,
    required List<Map<String, dynamic>> rawStores,
  }) {
    _log(
      'api rawSections=${rawSections.length} visibleSections=${_sections.length} '
      'rawBanners=${rawBanners.length} visibleBanners=${_banners.length} '
      'rawStores=${rawStores.length} visibleStores=${_stores.length}',
    );
    _logSectionList('raw-section', rawSections);
    _logSectionList('visible-section', _sections);
    if (_stores.isEmpty) {
      _log('nearby grocery stores empty for selected location');
    }
  }

  void _logSectionList(String label, List<Map<String, dynamic>> sections) {
    for (var index = 0; index < sections.length; index++) {
      final section = sections[index];
      final items = _items(section);
      _log(
        '$label[$index] type=${_sectionType(section)} '
        'family=${_sectionRenderFamily(section)} '
        'token=${section['token']} service_type=${section['service_type']} '
        'enabled=${section['enabled']} client_feed=${section['client_feed']} '
        'strict=${section['strict_items']} items=${items.length} '
        'title=${section['title']}',
      );
      if (items.isEmpty) {
        _log('$label[$index] empty items: will not render visible content');
      } else {
        _log(
          '$label[$index] firstItemKeys=${items.first.keys.take(12).join(',')}',
        );
      }
    }
  }

  String _sectionRenderFamily(Map<String, dynamic> section) {
    if (_bannerSection(section)) return 'banner';
    if (_categorySection(section)) return 'category';
    if (_subcategoryProductSection(section)) return 'subcategory-products';
    if (_productSection(section)) return 'product';
    if (_brandSection(section)) return 'brand';
    if (_offerSection(section)) return 'offer';
    if (_storeSection(section)) return 'store';
    if (_items(section).isEmpty) return 'empty';
    return 'unknown';
  }

  @override
  Widget build(BuildContext context) {
    return _groceryThemed(
        context,
        Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            bottom: false,
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: _groceryGreen))
                : RefreshIndicator(
                    color: _groceryGreen,
                    onRefresh: _load,
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(child: _header()),
                        if (_error != null)
                          SliverFillRemaining(
                              hasScrollBody: false, child: _errorView())
                        else if (_searchQuery.isNotEmpty)
                          SliverToBoxAdapter(child: _liveSearchResults())
                        else
                          ..._orderedContentSlivers(),
                      ],
                    ),
                  ),
          ),
          bottomNavigationBar: _GroceryHomeNav(onTap: _onNav),
        ));
  }

  List<Widget> _orderedContentSlivers() {
    final slivers = <Widget>[];
    final headerBannerToken = _primaryHeaderBannerToken();
    var renderedBenefits = false;
    var renderedStores = false;

    for (final section in _sections) {
      final token = section['token']?.toString();
      if (_bannerSection(section)) {
        if (token != null && token == headerBannerToken) continue;
        if (_items(section).isNotEmpty) {
          slivers.add(SliverToBoxAdapter(child: _bannerSectionWidget(section)));
        }
      } else if (_categorySection(section)) {
        if (_items(section).isNotEmpty) {
          slivers.add(SliverToBoxAdapter(child: _categoryRail(section)));
          if (!renderedBenefits) {
            slivers
                .add(const SliverToBoxAdapter(child: _GroceryBenefitsStrip()));
            renderedBenefits = true;
          }
        }
      } else if (_subcategoryProductSection(section)) {
        if (_items(section).isNotEmpty) {
          slivers.add(
            SliverToBoxAdapter(child: _subcategoryProductSections(section)),
          );
        }
      } else if (_productSection(section)) {
        if (_items(section).isNotEmpty) {
          slivers.add(SliverToBoxAdapter(child: _products(section)));
        }
      } else if (_brandSection(section)) {
        if (_items(section).isNotEmpty) {
          slivers.add(SliverToBoxAdapter(child: _brandsSection(section)));
        }
      } else if (_offerSection(section)) {
        if (_items(section).isNotEmpty) {
          slivers.add(SliverToBoxAdapter(child: _offersSection(section)));
        }
      } else if (_storeSection(section)) {
        if (_items(section).isNotEmpty) {
          renderedStores = true;
          slivers.add(SliverToBoxAdapter(child: _storesSection(section)));
        }
      } else if (_items(section).isNotEmpty) {
        if (_items(section).any(_looksLikeProductItem)) {
          slivers.add(SliverToBoxAdapter(child: _products(section)));
        } else if (_items(section).any(_looksLikeBrandItem)) {
          slivers.add(SliverToBoxAdapter(child: _brandsSection(section)));
        } else {
          renderedStores = true;
          slivers.add(SliverToBoxAdapter(child: _storesSection(section)));
        }
      }
    }

    if (!renderedBenefits && _categories.isNotEmpty) {
      slivers.insert(
          0, const SliverToBoxAdapter(child: _GroceryBenefitsStrip()));
      slivers.insert(0, SliverToBoxAdapter(child: _categoryRail()));
    }
    if (!renderedStores && _stores.isNotEmpty) {
      slivers.add(
        SliverToBoxAdapter(
          child: _storesSection({'title': 'Stores near you', 'items': _stores}),
        ),
      );
    }
    slivers.add(const SliverToBoxAdapter(child: SizedBox(height: 28)));
    return slivers;
  }

  Widget _header() {
    final banners = _headerBanners;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      child: Column(children: [
        Row(children: [
          const Icon(Icons.location_on_rounded, color: _groceryGreen, size: 32),
          const SizedBox(width: 7),
          Expanded(
            child: InkWell(
              onTap: _showLocationSelector,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Deliver to', style: TextStyle(fontSize: 12)),
                    Row(children: [
                      Expanded(
                        child: Text(
                          _address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
                    ]),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.pushNamed(context, '/notifications'),
            icon: const Icon(Icons.notifications_none_rounded, size: 30),
          ),
        ]),
        const SizedBox(height: 16),
        Container(
          height: 56,
          padding: const EdgeInsets.fromLTRB(18, 0, 6, 0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFFD9DDD7)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x12000000),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Row(children: [
            const Icon(Icons.search_rounded,
                color: Color(0xFF858985), size: 27),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (value) =>
                    setState(() => _searchQuery = value.trim().toLowerCase()),
                decoration: const InputDecoration(
                  hintText: 'Search for "Milk, Bread, Eggs..."',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (_searchQuery.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => setState(() {
                  _searchController.clear();
                  _searchQuery = '';
                }),
              )
            else
              Material(
                color: _groceryGreen,
                shape: const CircleBorder(),
                child: IconButton(
                  color: Colors.white,
                  icon: const Icon(Icons.mic_none_rounded),
                  onPressed: () => Navigator.pushNamed(
                    context,
                    '/assistant',
                    arguments: const {'service_type': 'grocery'},
                  ),
                ),
              ),
          ]),
        ),
        if (banners.isNotEmpty) ...[
          const SizedBox(height: 18),
          _heroCarousel(banners),
          const SizedBox(height: 8),
        ],
      ]),
    );
  }

  Widget _heroCarousel(List<Map<String, dynamic>> banners) => Column(children: [
        SizedBox(
          height: 205,
          child: PageView.builder(
            controller: _bannerController,
            itemCount: banners.length,
            onPageChanged: (index) => setState(() => _bannerIndex = index),
            itemBuilder: (_, index) => _hero(banners[index]),
          ),
        ),
        if (banners.length > 1) ...[
          const SizedBox(height: 8),
          Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(banners.length, (index) {
                final active = index == _bannerIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: active ? _groceryGreen : const Color(0xFFC9D7C4),
                    borderRadius: BorderRadius.circular(99),
                  ),
                );
              })),
        ],
      ]);

  Widget _hero(Map<String, dynamic> banner) {
    final image = _image(banner) ?? _resolveGroceryLottieUrl(banner);
    final title = banner['title']?.toString().trim() ?? '';
    final description = banner['description']?.toString().trim() ?? '';
    final layoutMode = banner['layout_mode']?.toString().trim().toLowerCase();
    final imageOnly = layoutMode == 'image_only' ||
        layoutMode == 'full_image' ||
        (title.isEmpty && description.isEmpty);
    return Container(
      height: 205,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
          color: const Color(0xFFE7F5DA),
          borderRadius: BorderRadius.circular(16)),
      child: Stack(fit: StackFit.expand, children: [
        if (image != null)
          _groceryBannerMedia(
            image,
            item: banner,
            fit: imageOnly ? BoxFit.contain : BoxFit.cover,
          ),
        if (!imageOnly) ...[
          DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [
            const Color(0xEAF0F8E5),
            const Color(0x18F0F8E5)
          ], stops: const [
            0,
            .72
          ]))),
          Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(width: 210, child: _heroTitle(title)),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      SizedBox(
                          width: 190,
                          child: Text(description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 14,
                                  height: 1.25,
                                  color: Color(0xFF111827),
                                  fontWeight: FontWeight.w600))),
                    ],
                  ])),
        ],
      ]),
    );
  }

  Widget _heroTitle(String title) {
    const baseStyle = TextStyle(
      fontSize: 27,
      height: 1.0,
      color: Color(0xFF111827),
      fontWeight: FontWeight.w900,
    );
    return _lastWordAccentText(title, style: baseStyle, maxLines: 3);
  }

  Widget _lastWordAccentText(
    String title, {
    required TextStyle style,
    int maxLines = 1,
  }) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return const SizedBox.shrink();

    final words = trimmed.split(RegExp(r'\s+'));
    if (words.length == 1) {
      return Text(
        trimmed,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: style.copyWith(color: _groceryGreen),
      );
    }

    final lastWord = words.removeLast();
    return RichText(
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: style,
        children: [
          TextSpan(text: '${words.join(' ')} '),
          TextSpan(
            text: lastWord,
            style: style.copyWith(color: _groceryGreen),
          ),
        ],
      ),
    );
  }

  Widget _bannerSectionWidget(Map<String, dynamic> section) {
    final banners = _items(section);
    if (banners.isEmpty) return const SizedBox.shrink();
    if (_sectionType(section) == 'hero_banner') {
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
        child: _hero(banners.first),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(children: [
        _sectionTitle(
          section['title']?.toString() ?? 'Offers',
          subtitle: _subtitle(section),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 120,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            scrollDirection: Axis.horizontal,
            itemCount: banners.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, index) {
              final banner = banners[index];
              return _BannerMiniCard(
                title: banner['title']?.toString() ?? 'Offer',
                description:
                    (banner['description'] ?? banner['subtitle'])?.toString(),
                image: _image(banner),
                banner: banner,
              );
            },
          ),
        ),
      ]),
    );
  }

  Widget _categoryRail([Map<String, dynamic>? section]) {
    final categories = section == null ? _categories : _items(section);
    if (categories.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(children: [
        if (section != null)
          _sectionTitle(
            section['title']?.toString() ?? 'Categories',
            subtitle: _subtitle(section),
          ),
        SizedBox(
          height: 145,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 6),
            itemCount: categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final category = categories[i];
              final image = _image(category);
              return InkWell(
                onTap: () => Navigator.pushNamed(
                  context,
                  '/service/grocery/category-products',
                  arguments: {
                    'service_type': 'grocery',
                    'category_id': category['id'],
                    'category': category['name'],
                    'title': category['name'],
                    'image': image,
                  },
                ),
                child: SizedBox(
                  width: 78,
                  child: Column(children: [
                    Container(
                      width: 72,
                      height: 72,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF6F4E9),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: image == null
                          ? const Icon(
                              Icons.shopping_basket_rounded,
                              color: _groceryGreen,
                              size: 34,
                            )
                          : AppCachedImage(
                              imageUrl: image,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(
                                Icons.shopping_basket_rounded,
                                color: _groceryGreen,
                              ),
                            ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      category['name']?.toString() ?? '',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ]),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }

  Widget _products(Map<String, dynamic> section) {
    final products = _items(section);
    return Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(children: [
          _sectionTitle(section['title']?.toString() ?? 'Products',
              subtitle: _subtitle(section),
              onViewAll: () => _openProductGrid(
                  section['title']?.toString() ?? 'Products', products)),
          const SizedBox(height: 10),
          SizedBox(
              height: 520,
              child: GridView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    mainAxisExtent: 140),
                itemCount: products.take(8).length,
                itemBuilder: (_, i) {
                  final raw = products[i];
                  final item = MenuItem.fromJson(raw);
                  return Consumer<CartProvider>(
                      builder: (context, cart, _) => GroceryProductCard.fromMap(
                            raw,
                            width: double.infinity,
                            quantity: cart.quantityForItem(item),
                            onAdd: () => _add(raw),
                            onRemove: () => cart.decrementQuantity(item.id),
                            onTap: () => _openProduct(raw),
                          ));
                },
              )),
        ]));
  }

  Widget _subcategoryProductSections(Map<String, dynamic> section) {
    final subcategories = _items(section)
        .where((item) => item['products'] is List)
        .toList(growable: false);
    if (subcategories.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        children: [
          _sectionTitle(
            section['title']?.toString() ?? 'Shop By Subcategory',
            subtitle: _subtitle(section),
          ),
          ...subcategories.map((subcategory) {
            final products = (subcategory['products'] as List)
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList(growable: false);
            if (products.isEmpty) return const SizedBox.shrink();

            final title = (subcategory['title'] ?? subcategory['name'])
                        ?.toString()
                        .trim()
                        .isNotEmpty ==
                    true
                ? (subcategory['title'] ?? subcategory['name']).toString()
                : 'Products';

            return Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Column(
                children: [
                  _sectionTitle(
                    title,
                    subtitle: _subtitle(subcategory),
                    onViewAll: () => _openProductGrid(title, products),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 520,
                    child: GridView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        mainAxisExtent: 140,
                      ),
                      itemCount: products.take(8).length,
                      itemBuilder: (_, i) {
                        final raw = products[i];
                        final item = MenuItem.fromJson(raw);
                        return Consumer<CartProvider>(
                          builder: (context, cart, _) =>
                              GroceryProductCard.fromMap(
                            raw,
                            width: double.infinity,
                            quantity: cart.quantityForItem(item),
                            onAdd: () => _add(raw),
                            onRemove: () => cart.decrementQuantity(item.id),
                            onTap: () => _openProduct(raw),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _storesSection(Map<String, dynamic> section) {
    final stores = _items(section);
    if (stores.isEmpty) return const SizedBox.shrink();
    return Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(children: [
          _sectionTitle(section['title']?.toString() ?? 'Stores near you',
              subtitle: _subtitle(section),
              onViewAll: () => Navigator.pushNamed(
                  context, '/service/grocery/nearby-stores',
                  arguments: stores)),
          const SizedBox(height: 10),
          SizedBox(
              height: 120,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                scrollDirection: Axis.horizontal,
                itemCount: stores.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => _StoreMiniCard(
                    store: stores[i], onTap: () => _openStore(stores[i])),
              )),
        ]));
  }

  Widget _brandsSection(Map<String, dynamic> section) {
    final brands = _items(section);
    if (brands.isEmpty) return const SizedBox.shrink();
    return Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(children: [
          _sectionTitle(section['title']?.toString() ?? 'Shop by Brand',
              subtitle: _subtitle(section),
              onViewAll: () => _showBrandsSheet(brands)),
          const SizedBox(height: 10),
          SizedBox(
              height: 112,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                scrollDirection: Axis.horizontal,
                itemCount: brands.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => _BrandMiniCard(
                    brand: brands[i],
                    onTap: () => _openBrandProducts(brands[i])),
              )),
        ]));
  }

  Widget _offersSection(Map<String, dynamic> section) {
    final offers = _items(section);
    if (offers.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(children: [
        _sectionTitle(
          section['title']?.toString() ?? 'Offers For You',
          subtitle: _subtitle(section),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 116,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            scrollDirection: Axis.horizontal,
            itemCount: offers.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, index) => _OfferMiniCard(offer: offers[index]),
          ),
        ),
      ]),
    );
  }

  Widget _sectionTitle(
    String title, {
    String? subtitle,
    VoidCallback? onViewAll,
  }) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                  child: SizedBox(
                height: 30,
                child: _lastWordAccentText(
                  title,
                  style: const TextStyle(
                    fontSize: 21,
                    color: Color(0xFF111827),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              )),
              if (onViewAll != null)
                GestureDetector(
                    onTap: onViewAll,
                    child: const Row(children: [
                      Text('View All',
                          style: TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          )),
                      SizedBox(width: 6),
                      Icon(Icons.chevron_right_rounded,
                          color: Color(0xFF6B7280), size: 18),
                    ])),
            ]),
            if (subtitle != null && subtitle.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFF6B7280),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _liveSearchResults() {
    final query = _searchQuery;
    final products = _sections
        .where(_productSection)
        .expand(_items)
        .where((item) =>
            (item['name']?.toString().toLowerCase() ?? '').contains(query))
        .take(24)
        .toList();
    final stores = _stores
        .where((store) =>
            (store['name']?.toString().toLowerCase() ?? '').contains(query))
        .take(8)
        .toList();
    final categories = _categories
        .where((category) =>
            (category['name']?.toString().toLowerCase() ?? '').contains(query))
        .take(8)
        .toList();
    final brands = _sections
        .where(_brandSection)
        .expand(_items)
        .where((brand) =>
            (brand['name']?.toString().toLowerCase() ?? '').contains(query))
        .take(8)
        .toList();

    if (products.isEmpty &&
        stores.isEmpty &&
        categories.isEmpty &&
        brands.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(
            child: Text('No InstaKart results found.',
                textAlign: TextAlign.center)),
      );
    }

    Widget resultTile({
      required Map<String, dynamic> item,
      required IconData fallbackIcon,
      required String fallbackSubtitle,
      required VoidCallback onTap,
    }) {
      final image = _image(item);
      final title = item['name']?.toString().trim();
      final subtitle = (_subtitle(item) ??
              item['store_name']?.toString().trim() ??
              item['category_name']?.toString().trim() ??
              fallbackSubtitle)
          .trim();

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE0E3DE)),
            ),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F4E9),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: image == null
                      ? Icon(fallbackIcon, color: _groceryGreen)
                      : AppCachedImage(
                          imageUrl: image,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              Icon(fallbackIcon, color: _groceryGreen),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title?.isNotEmpty == true ? title! : fallbackSubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle.isNotEmpty ? subtitle : fallbackSubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF6E756A),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right_rounded,
                    color: Color(0xFF9DA39A)),
              ],
            ),
          ),
        ),
      );
    }

    Widget resultSection(String title, List<Widget> children) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(title),
            const SizedBox(height: 8),
            ...children.expand((child) => [child, const SizedBox(height: 10)]),
          ],
        );

    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (categories.isNotEmpty)
          resultSection(
            'Categories',
            categories
                .map((category) => resultTile(
                      item: category,
                      fallbackIcon: Icons.shopping_basket_rounded,
                      fallbackSubtitle: 'Category',
                      onTap: () => Navigator.pushNamed(
                        context,
                        '/service/grocery/category-products',
                        arguments: {
                          'service_type': 'grocery',
                          'category_id': category['id'],
                          'category': category['name'],
                          'image': _image(category),
                        },
                      ),
                    ))
                .toList(),
          ),
        if (stores.isNotEmpty)
          resultSection(
            'Stores',
            stores
                .map((store) => resultTile(
                      item: store,
                      fallbackIcon: Icons.storefront_rounded,
                      fallbackSubtitle: 'Store',
                      onTap: () => _openStore(store),
                    ))
                .toList(),
          ),
        if (brands.isNotEmpty)
          resultSection(
            'Brands',
            brands
                .map((brand) => resultTile(
                      item: brand,
                      fallbackIcon: Icons.sell_rounded,
                      fallbackSubtitle: 'Brand',
                      onTap: () => _openBrandProducts(brand),
                    ))
                .toList(),
          ),
        if (products.isNotEmpty)
          resultSection(
            'Products',
            products
                .map((product) => resultTile(
                      item: product,
                      fallbackIcon: Icons.shopping_bag_rounded,
                      fallbackSubtitle: 'Product',
                      onTap: () => _openProduct(product),
                    ))
                .toList(),
          ),
      ]),
    );
  }

  void _openProductGrid(String title, List<Map<String, dynamic>> products) {
    Navigator.pushNamed(context, '/service/grocery/section-products',
        arguments: {
          'service_type': 'grocery',
          'title': title,
          'items': products,
        });
  }

  void _openBrandProducts(Map<String, dynamic> brand) {
    Navigator.pushNamed(context, '/service/grocery/brand-products', arguments: {
      'service_type': 'grocery',
      'brand_id': brand['brand_id'] ?? brand['id'],
      'brand': brand['name'],
      'title': brand['name'] ?? 'Brand Products',
      'image': _image(brand),
    });
  }

  void _showBrandsSheet(List<Map<String, dynamic>> brands) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          shrinkWrap: true,
          itemCount: brands.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final brand = brands[index];
            final image = _image(brand);
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 46,
                height: 46,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F7F4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE1E5E2)),
                ),
                child: image == null
                    ? const Icon(Icons.sell_rounded, color: _groceryGreen)
                    : AppCachedImage(
                        imageUrl: image,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                            Icons.sell_rounded,
                            color: _groceryGreen),
                      ),
              ),
              title: Text(
                brand['name']?.toString() ?? 'Brand',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(context);
                _openBrandProducts(brand);
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _showLocationSelector() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: foodflow.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) => CustomerLocationPickerSheet(
        loadSavedAddresses: _loadSavedAddresses,
        onUseCurrentLocation: _useCurrentLocation,
        onManualSearch: _searchLocationManually,
        onSavedAddressSelected: _useSavedAddress,
        onManageAddresses: () async {
          Navigator.pop(context);
          await Navigator.pushNamed(context, '/addresses');
          if (!mounted) return;
          await _load();
        },
        onAddAddress: () async {
          Navigator.pop(context);
          await Navigator.pushNamed(context, '/addresses/add');
          if (!mounted) return;
          await _load();
        },
      ),
    );
  }

  Future<List<app_address.Address>> _loadSavedAddresses() async {
    final response = await _api.get(ApiConstants.addresses);
    final data = response is Map ? response['data'] : response;
    final items = data is List
        ? data
        : data is Map && data['data'] is List
            ? data['data'] as List
            : const <dynamic>[];
    final addresses = items
        .whereType<Map>()
        .map((item) => app_address.Address.fromJson(
              Map<String, dynamic>.from(item),
            ))
        .toList();
    addresses.sort((a, b) {
      if (a.isDefault == b.isDefault) return b.id.compareTo(a.id);
      return a.isDefault ? -1 : 1;
    });
    return addresses;
  }

  Future<void> _useCurrentLocation() async {
    final position = await _location.getCurrentLocation();
    if (!mounted) return;
    if (position == null) {
      _showLocationMessage('Unable to fetch current location.');
      return;
    }

    final address = await _location.getAddressFromLatLng(
      position.latitude,
      position.longitude,
    );
    if (!mounted) return;

    final city = address?['city']?.trim();
    final label = address?['address']?.trim();
    await _applySelectedLocation(
      city: city?.isNotEmpty == true ? city! : 'Current location',
      address: label?.isNotEmpty == true ? label! : 'Current location',
      latitude: position.latitude,
      longitude: position.longitude,
    );
  }

  Future<void> _searchLocationManually() async {
    final selected = await showModalBottomSheet<CustomerManualLocationResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: foodflow.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) {
        return CustomerManualLocationSearchSheet(
          loadSuggestions: _location.getLocationSuggestions,
        );
      },
    );

    if (!mounted || selected == null) return;
    await _applySelectedLocation(
      city: selected.city,
      address: selected.address,
      latitude: selected.latitude,
      longitude: selected.longitude,
      closePicker: false,
    );
  }

  Future<void> _useSavedAddress(app_address.Address address) async {
    final lat = address.latitude;
    final lng = address.longitude;
    if (lat == null || lng == null) {
      _showLocationMessage(
        'Edit this address and pin the exact location first.',
      );
      return;
    }

    await _applySelectedLocation(
      city: address.city.trim().isNotEmpty ? address.city.trim() : address.name,
      address: address.fullAddress,
      latitude: lat,
      longitude: lng,
    );
  }

  Future<void> _applySelectedLocation({
    required String city,
    required String address,
    required double latitude,
    required double longitude,
    bool closePicker = true,
  }) async {
    await _location.saveLocation(
      city,
      latitude,
      longitude,
      address: address,
    );
    if (!mounted) return;
    if (closePicker && Navigator.canPop(context)) {
      Navigator.pop(context);
    }
    setState(() => _address = address);
    await _load();
  }

  void _showLocationMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _add(Map<String, dynamic> raw) async {
    final id = int.tryParse(raw['restaurant_id']?.toString() ?? '');
    if (id == null || id <= 0) return;
    try {
      final response = await _api.get('${ApiConstants.restaurantDetails}/$id');
      final data = response is Map ? response['data'] : null;
      if (data is! Map || !mounted) return;
      final store = Restaurant.fromJson(Map<String, dynamic>.from(data));
      final item = MenuItem.fromJson(raw);
      context.read<CartProvider>().addItem(item, store);
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(error.toString().replaceFirst('ApiException: ', ''))));
    }
  }

  Future<void> _openProduct(Map<String, dynamic> raw) async {
    final id = int.tryParse(raw['restaurant_id']?.toString() ?? '');
    if (id == null || id <= 0) return;
    try {
      final response = await _api.get('${ApiConstants.restaurantDetails}/$id');
      final data = response is Map ? response['data'] : null;
      if (data is! Map || data['service_type'] != 'grocery' || !mounted) return;
      final store = Restaurant.fromJson(Map<String, dynamic>.from(data));
      final item = MenuItem.fromJson(raw);
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => GroceryProductDetailScreen(item: item, store: store),
      ));
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(error.toString().replaceFirst('ApiException: ', ''))));
    }
  }

  void _openStore(Map<String, dynamic> store) {
    final id =
        int.tryParse((store['restaurant_id'] ?? store['id'])?.toString() ?? '');
    if (id != null)
      Navigator.pushNamed(context, '/service/grocery/store',
          arguments: {'store_id': id, 'store': store});
  }

  void _onNav(int index) {
    if (index == 1)
      Navigator.pushNamed(context, '/service/grocery/nearby-stores',
          arguments: _stores);
    if (index == 2)
      Navigator.pushNamed(context, '/cart',
          arguments: {'service_type': 'grocery'});
    if (index == 3)
      Navigator.pushNamed(context, '/orders',
          arguments: const {'service_type': 'grocery'});
    if (index == 4) Navigator.pushNamed(context, '/profile');
  }

  String? _image(Map<String, dynamic> item) {
    for (final key in const [
      'image_url',
      'image',
      'banner_image',
      'logo_image',
      'logo'
    ]) {
      final value = item[key]?.toString().trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  String? _subtitle(Map<String, dynamic> item) {
    final value = (item['subtitle'] ?? item['description'])?.toString().trim();
    return value?.isNotEmpty == true ? value : null;
  }

  Widget _errorView() => Center(
      child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.location_off_outlined, size: 48),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 14),
              FilledButton(
                  onPressed: _load,
                  style: FilledButton.styleFrom(backgroundColor: _groceryGreen),
                  child: const Text('Try again')),
            ],
          )));
}

class _StoreMiniCard extends StatelessWidget {
  const _StoreMiniCard({required this.store, required this.onTap});
  final Map<String, dynamic> store;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final image =
        (store['logo_image'] ?? store['image'] ?? store['logo'])?.toString();
    return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 132,
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE0E3DE))),
          child: Column(children: [
            Expanded(
                child: image?.isNotEmpty == true
                    ? AppCachedImage(
                        imageUrl: image!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                            Icons.storefront_rounded,
                            color: _groceryGreen,
                            size: 38))
                    : const Icon(Icons.storefront_rounded,
                        color: _groceryGreen, size: 38)),
            Text(store['name']?.toString() ?? 'Store',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
            const Text('View products',
                style: TextStyle(fontSize: 10, color: _groceryGreen)),
          ]),
        ));
  }
}

class _BannerMiniCard extends StatelessWidget {
  const _BannerMiniCard({
    required this.title,
    required this.image,
    this.banner,
    this.description,
  });

  final String title;
  final String? description;
  final String? image;
  final Map<String, dynamic>? banner;

  @override
  Widget build(BuildContext context) => Container(
        width: 260,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFFE7F5DA),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xFFDDE8D5)),
        ),
        child: Stack(fit: StackFit.expand, children: [
          _groceryBannerMedia(image,
              item: banner,
              fit: BoxFit.cover,
              fallback: const SizedBox.shrink()),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xEAF7FBEF),
                  const Color(0x40F7FBEF),
                ],
                stops: const [0, .75],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 160,
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF075A28),
                      fontSize: 18,
                      height: 1.08,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (description?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 6),
                  SizedBox(
                    width: 160,
                    child: Text(
                      description!.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF315E38),
                        fontSize: 12,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ]),
      );
}

class _OfferMiniCard extends StatelessWidget {
  const _OfferMiniCard({required this.offer});
  final Map<String, dynamic> offer;

  @override
  Widget build(BuildContext context) {
    final title =
        (offer['title'] ?? offer['code'] ?? 'Offer').toString().trim();
    final description =
        (offer['description'] ?? offer['subtitle'] ?? '').toString().trim();
    final image = (offer['image'] ?? offer['promo_image'])?.toString();
    final code = offer['code']?.toString().trim();

    return Container(
      width: 242,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7DF),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFFFE5A8)),
      ),
      child: Row(children: [
        Container(
          width: 52,
          height: 52,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: image?.isNotEmpty == true
              ? AppCachedImage(
                  imageUrl: image!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(
                      Icons.local_offer_rounded,
                      color: _groceryGreen),
                )
              : const Icon(Icons.local_offer_rounded, color: _groceryGreen),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, height: 1.2),
                ),
              ],
              if (code?.isNotEmpty == true) ...[
                const SizedBox(height: 6),
                Text(
                  'Code: $code',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _groceryGreen,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ],
          ),
        ),
      ]),
    );
  }
}

class _BrandMiniCard extends StatelessWidget {
  const _BrandMiniCard({required this.brand, required this.onTap});
  final Map<String, dynamic> brand;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final image =
        (brand['image_url'] ?? brand['image'] ?? brand['logo'])?.toString();
    return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 110,
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE0E3DE))),
          child: Column(children: [
            Expanded(
                child: image?.isNotEmpty == true
                    ? AppCachedImage(
                        imageUrl: image!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                            Icons.sell_rounded,
                            color: _groceryGreen,
                            size: 34))
                    : const Icon(Icons.sell_rounded,
                        color: _groceryGreen, size: 34)),
            Text(brand['name']?.toString() ?? 'Brand',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
            const Text('Shop now',
                style: TextStyle(fontSize: 10, color: _groceryGreen)),
          ]),
        ));
  }
}

class _GroceryBenefitsStrip extends StatelessWidget {
  const _GroceryBenefitsStrip();
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(18, 10, 18, 0),
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFFFF0D8),
              Color(0xFFFFD79A),
              Color(0xFFFFA83D),
            ],
            stops: [0, .56, 1],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Color(0xFFFFE5B9)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33FF8A00),
              blurRadius: 18,
              offset: Offset(0, 10),
            ),
            BoxShadow(
              color: Color(0x66FFFFFF),
              blurRadius: 6,
              offset: Offset(-2, -2),
            ),
          ],
        ),
        child: const Row(children: [
          Expanded(
              child:
                  _Benefit(Icons.verified_user_rounded, 'Quality\nProducts')),
          Expanded(
              child: _Benefit(Icons.delivery_dining_rounded, 'Fast\nDelivery')),
          Expanded(
              child:
                  _Benefit(Icons.support_agent_rounded, 'Customer\nSupport')),
        ]),
      );
}

class _Benefit extends StatelessWidget {
  const _Benefit(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFFFC468),
                Color(0xFFFF7A00),
                Color(0xFFE85200),
              ],
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x55A84300),
                blurRadius: 10,
                offset: Offset(0, 5),
              ),
              BoxShadow(
                color: Color(0x88FFFFFF),
                blurRadius: 3,
                offset: Offset(-1, -1),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: 6,
                left: 8,
                child: Container(
                  width: 8,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(.42),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              Icon(icon, color: Colors.white, size: 19),
            ],
          ),
        ),
        const SizedBox(width: 7),
        Flexible(
            child: Text(text,
                style: const TextStyle(
                  color: Color(0xFF22150A),
                  fontSize: 10,
                  height: 1.08,
                  fontWeight: FontWeight.w900,
                ))),
      ]);
}

class _GroceryHomeNav extends StatelessWidget {
  const _GroceryHomeNav({required this.onTap});
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) => BottomAppBar(
      height: 76,
      padding: EdgeInsets.zero,
      color: Colors.white,
      child: Row(children: [
        _nav(0, Icons.home_rounded, 'Home', true),
        _nav(1, Icons.storefront_rounded, 'Nearby', false),
        Expanded(
            child: Transform.translate(
                offset: const Offset(0, -18),
                child: Material(
                    color: _groceryGreen,
                    shape: const CircleBorder(),
                    elevation: 5,
                    child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => onTap(2),
                        child: const SizedBox(
                            width: 66,
                            height: 66,
                            child: Icon(Icons.shopping_cart_rounded,
                                color: Colors.white, size: 31)))))),
        _nav(3, Icons.inventory_2_outlined, 'Orders', false),
        _nav(4, Icons.person_outline_rounded, 'Account', false),
      ]));
  Widget _nav(int i, IconData icon, String label, bool selected) => Expanded(
      child: InkWell(
          onTap: () => onTap(i),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon,
                color: selected ? _groceryGreen : const Color(0xFF666A66)),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    color: selected ? _groceryGreen : const Color(0xFF666A66),
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w400))
          ])));
}
