import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../services/app_image_cache.dart';

class AppCachedImage extends StatelessWidget {
  const AppCachedImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit,
    this.alignment = Alignment.center,
    this.errorBuilder,
    this.loadingBuilder,
    this.color,
    this.colorBlendMode,
    this.filterQuality = FilterQuality.low,
  });

  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final Alignment alignment;
  final ImageErrorWidgetBuilder? errorBuilder;
  final ImageLoadingBuilder? loadingBuilder;
  final Color? color;
  final BlendMode? colorBlendMode;
  final FilterQuality filterQuality;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final targetWidth = _cacheExtent(
          width,
          constraints.maxWidth,
          dpr,
        );
        final targetHeight = _cacheExtent(
          height,
          constraints.maxHeight,
          dpr,
        );

        return CachedNetworkImage(
          cacheManager: AppImageCache.instance,
          imageUrl: imageUrl,
          width: width,
          height: height,
          fit: fit,
          alignment: alignment,
          memCacheWidth: targetWidth,
          memCacheHeight: targetHeight,
          fadeInDuration: const Duration(milliseconds: 90),
          fadeOutDuration: const Duration(milliseconds: 60),
          imageBuilder: (context, provider) => Image(
            image: provider,
            width: width,
            height: height,
            fit: fit,
            alignment: alignment,
            color: color,
            colorBlendMode: colorBlendMode,
            filterQuality: filterQuality,
            gaplessPlayback: true,
          ),
          placeholder: (context, _) => loadingBuilder?.call(
                context,
                SizedBox(width: width, height: height),
                null,
              ) ??
              SizedBox(width: width, height: height),
          errorWidget: (context, _, error) => errorBuilder?.call(
                context,
                error,
                StackTrace.empty,
              ) ??
              SizedBox(width: width, height: height),
        );
      },
    );
  }

  static int? _cacheExtent(
    double? explicitExtent,
    double constrainedExtent,
    double devicePixelRatio,
  ) {
    final logicalExtent = explicitExtent != null && explicitExtent.isFinite
        ? explicitExtent
        : constrainedExtent.isFinite
            ? constrainedExtent
            : null;

    if (logicalExtent == null || logicalExtent <= 0) {
      return null;
    }

    return (logicalExtent * devicePixelRatio).round().clamp(1, 4096).toInt();
  }
}
