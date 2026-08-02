import 'package:flutter_cache_manager/flutter_cache_manager.dart';

class AppImageCache {
  AppImageCache._();

  static final CacheManager instance = CacheManager(
    Config(
      'renjo_image_cache_v1',
      stalePeriod: const Duration(days: 30),
      maxNrOfCacheObjects: 1200,
      repo: JsonCacheInfoRepository(databaseName: 'renjo_image_cache_v1'),
      fileService: HttpFileService(),
    ),
  );
}
