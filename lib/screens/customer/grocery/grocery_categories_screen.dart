part of 'grocery.dart';

class GroceryCategoriesScreen extends StatefulWidget {
  const GroceryCategoriesScreen({super.key, this.stores = const []});

  final List<Map<String, dynamic>> stores;

  @override
  State<GroceryCategoriesScreen> createState() =>
      _GroceryCategoriesScreenState();
}

class _GroceryCategoriesScreenState extends State<GroceryCategoriesScreen> {
  final ApiService _api = ApiService();
  final LocationService _location = LocationService();
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _stores = const [];
  List<Map<String, dynamic>> _categories = const [];
  final Map<int, Set<String>> _storeCategoryNames = {};
  String _address = 'Nearby InstaKart stores';
  String _query = '';
  String? _selectedCategory;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.stores.isNotEmpty) {
      _stores = widget.stores;
      _loading = false;
    }
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final hasWarmStores = _stores.isNotEmpty;
    if (mounted)
      setState(() {
        _loading = !hasWarmStores;
        _error = null;
      });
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
            'Select a delivery address to see nearby InstaKart stores.');
      }

      final results = await Future.wait<dynamic>([
        _api.get(ApiConstants.nearbyRestaurants,
            queryParams: {
              'lat': lat,
              'lng': lng,
              'radius': 100,
              'service_type': 'grocery',
            },
            includeAuth: false,
            cachePolicy: ApiCachePolicy.discovery,
            cacheFirst: true,
            onCacheRefreshed: _applyFreshStores),
        _api.get(ApiConstants.menuData,
            queryParams: {
              'service_type': 'grocery',
            },
            includeAuth: false,
            cachePolicy: ApiCachePolicy.staticContent,
            cacheFirst: true,
            onCacheRefreshed: _applyFreshMenuData),
      ]);

      final stores = _extract(results[0], key: 'restaurants')
          .where((store) => store['service_type'] == 'grocery')
          .toList(growable: false);
      final menuData = results[1] is Map && results[1]['data'] is Map
          ? Map<String, dynamic>.from(results[1]['data'] as Map)
          : <String, dynamic>{};

      if (mounted) {
        setState(() {
          _stores = stores;
          _categories = _extract(menuData['categories']);
        });
      } else {
        _stores = stores;
        _categories = _extract(menuData['categories']);
      }
      _loadStoreCategoriesInBackground(stores);
    } catch (error) {
      if (_stores.isEmpty) {
        _error = error.toString().replaceFirst('ApiException: ', '');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _applyFreshStores(dynamic response) {
    if (!mounted) return;
    final stores = _extract(response, key: 'restaurants')
        .where((store) => store['service_type'] == 'grocery')
        .toList(growable: false);
    if (stores.isEmpty) return;
    setState(() => _stores = stores);
    _loadStoreCategoriesInBackground(stores);
  }

  void _applyFreshMenuData(dynamic response) {
    if (!mounted) return;
    final menuData = response is Map && response['data'] is Map
        ? Map<String, dynamic>.from(response['data'] as Map)
        : <String, dynamic>{};
    final categories = _extract(menuData['categories']);
    if (categories.isNotEmpty) {
      setState(() => _categories = categories);
    }
  }

  void _loadStoreCategoriesInBackground(List<Map<String, dynamic>> stores) {
    unawaited(_loadStoreCategories(stores.take(12).toList(growable: false)));
  }

  Future<void> _loadStoreCategories(List<Map<String, dynamic>> stores) async {
    final next = <int, Set<String>>{};
    for (final store in stores) {
      final id = int.tryParse(
          (store['id'] ?? store['restaurant_id'])?.toString() ?? '');
      if (id == null || id <= 0) continue;
      try {
        final response = await _api.get(
          '${ApiConstants.restaurantDetails}/$id/menu',
          includeAuth: false,
          cachePolicy: ApiCachePolicy.discovery,
          cacheFirst: true,
        );
        final data = response is Map && response['data'] is Map
            ? Map<String, dynamic>.from(response['data'] as Map)
            : response is Map
                ? Map<String, dynamic>.from(response)
                : <String, dynamic>{};
        final raw =
            data['menu_items'] ?? data['items'] ?? data['menu'] ?? const [];
        final names = raw is List
            ? raw
                .whereType<Map>()
                .map((item) =>
                    (item['category_name'] ?? item['category']?['name'] ?? '')
                        .toString()
                        .trim()
                        .toLowerCase())
                .where((name) => name.isNotEmpty)
                .toSet()
            : <String>{};
        next[id] = names;
      } catch (_) {
        next[id] = const {};
      }
    }
    if (!mounted) return;
    setState(() {
      _storeCategoryNames
        ..clear()
        ..addAll(next);
    });
  }

  List<Map<String, dynamic>> _extract(dynamic response, {String? key}) {
    dynamic data = response is Map ? response['data'] : response;
    if (key != null && data is Map) data = data[key];
    return data is List
        ? data
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
        : <Map<String, dynamic>>[];
  }

  List<Map<String, dynamic>> get _visibleStores {
    final query = _query.trim().toLowerCase();
    final category = _selectedCategory?.trim().toLowerCase();
    return _stores.where((store) {
      final name = store['name']?.toString().toLowerCase() ?? '';
      final cuisine = store['cuisine']?.toString().toLowerCase() ?? '';
      final matchesQuery =
          query.isEmpty || name.contains(query) || cuisine.contains(query);
      if (!matchesQuery) return false;
      if (category == null || category.isEmpty) return true;
      final id = int.tryParse(
          (store['id'] ?? store['restaurant_id'])?.toString() ?? '');
      final categories = id == null ? null : _storeCategoryNames[id];
      if (categories == null) return cuisine.contains(category);
      return categories.contains(category) || cuisine.contains(category);
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    return _groceryThemed(
        context,
        Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                onPressed: () => Navigator.pop(context)),
            title: const Text('Nearby Stores',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          body: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: _groceryGreen))
              : _error != null
                  ? _errorView()
                  : RefreshIndicator(
                      color: _groceryGreen,
                      onRefresh: _load,
                      child: CustomScrollView(slivers: [
                        SliverToBoxAdapter(child: _header()),
                        if (_visibleStores.isEmpty)
                          const SliverFillRemaining(
                              hasScrollBody: false,
                              child: Center(
                                child: Padding(
                                  padding: EdgeInsets.all(32),
                                  child: Text(
                                      'No nearby InstaKart stores found.',
                                      textAlign: TextAlign.center),
                                ),
                              ))
                        else
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                            sliver: SliverList.separated(
                              itemCount: _visibleStores.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final store = _visibleStores[index];
                                final id = int.tryParse(
                                    (store['id'] ?? store['restaurant_id'])
                                            ?.toString() ??
                                        '');
                                return RestaurantCard(
                                  restaurant: store,
                                  onTap: id == null
                                      ? () => ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                                content: Text(
                                                    'Store is unavailable right now.')),
                                          )
                                      : () => Navigator.pushNamed(
                                            context,
                                            '/service/grocery/store',
                                            arguments: {
                                              'store_id': id,
                                              'store': store
                                            },
                                          ),
                                );
                              },
                            ),
                          ),
                      ]),
                    ),
        ));
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.location_on_rounded,
                color: _groceryGreen, size: 24),
            const SizedBox(width: 6),
            Expanded(
                child: Text(_address,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800))),
          ]),
          const SizedBox(height: 14),
          Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFDDE0DB))),
            child: Row(children: [
              const Icon(Icons.search_rounded, color: Color(0xFF7B807B)),
              const SizedBox(width: 8),
              Expanded(
                  child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration(
                  hintText: 'Search nearby InstaKart stores',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              )),
              if (_query.isNotEmpty)
                IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() {
                          _searchController.clear();
                          _query = '';
                        })),
            ]),
          ),
          if (_categories.isNotEmpty) ...[
            const SizedBox(height: 14),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length + 1,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, index) {
                  if (index == 0) {
                    return _categoryChip(
                      label: 'All',
                      image: null,
                      selected: _selectedCategory == null,
                      onTap: () => setState(() => _selectedCategory = null),
                    );
                  }
                  final category = _categories[index - 1];
                  final name = category['name']?.toString() ?? '';
                  return _categoryChip(
                    label: name,
                    image: _image(category),
                    selected: _selectedCategory == name,
                    onTap: () => setState(() => _selectedCategory = name),
                  );
                },
              ),
            ),
          ],
        ]),
      );

  Widget _categoryChip({
    required String label,
    required String? image,
    required bool selected,
    required VoidCallback onTap,
  }) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
            width: 76,
            child: Column(children: [
              Container(
                width: 58,
                height: 58,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFFE3F4DE)
                      : const Color(0xFFF6F4E9),
                  shape: BoxShape.circle,
                  border: selected
                      ? Border.all(color: _groceryGreen, width: 2)
                      : null,
                ),
                child: image?.isNotEmpty == true
                    ? AppCachedImage(imageUrl: image!, fit: BoxFit.cover)
                    : Icon(Icons.storefront_rounded,
                        color:
                            selected ? _groceryGreen : const Color(0xFF7A8078)),
              ),
              const SizedBox(height: 6),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color:
                          selected ? _groceryGreen : const Color(0xFF222622))),
            ])),
      );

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

  Widget _errorView() => Center(
          child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          FilledButton(
              onPressed: _load,
              style: FilledButton.styleFrom(backgroundColor: _groceryGreen),
              child: const Text('Try again')),
        ]),
      ));
}
