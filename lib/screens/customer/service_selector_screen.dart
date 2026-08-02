import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/api_constants.dart';
import '../../providers/localization_provider.dart';
import '../../services/api_service.dart';

class DeliveryService {
  const DeliveryService({
    required this.name,
    required this.shortName,
    required this.subtitle,
    required this.assetPath,
    required this.routeName,
    required this.color,
    required this.backgroundColor,
  });

  final String name;
  final String shortName;
  final String subtitle;
  final String assetPath;
  final String routeName;
  final Color color;
  final Color backgroundColor;
}

const List<DeliveryService> deliveryServices = [
  DeliveryService(
    name: 'Food Delivery',
    shortName: 'Food',
    subtitle: 'Delicious meals at your doorstep',
    assetPath: 'assets/images/food.webp',
    routeName: '/service/food',
    color: Color(0xFF6D28D9),
    backgroundColor: Color(0xFFE9D5FF),
  ),
  DeliveryService(
    name: 'InstaKart',
    shortName: 'InstaKart',
    subtitle: 'Daily essentials delivered fast',
    assetPath: 'assets/images/grocery.png',
    routeName: '/service/grocery',
    color: Color(0xFF138A2E),
    backgroundColor: Color(0xFFDDF3D7),
  ),
  DeliveryService(
    name: 'Parcel Delivery',
    shortName: 'Parcel',
    subtitle: 'Send anything anywhere',
    assetPath: 'assets/images/parcel.png',
    routeName: '/service/parcel',
    color: Color(0xFFF97316),
    backgroundColor: Color(0xFFFFD7A8),
  ),
];

String _serviceKey(DeliveryService service) {
  if (service.routeName.endsWith('/food')) return 'food';
  if (service.routeName.endsWith('/grocery')) return 'grocery';
  if (service.routeName.endsWith('/parcel')) return 'parcel';
  return service.shortName.toLowerCase();
}

String _localizedServiceName(
  LocalizationProvider localization,
  DeliveryService service,
) {
  return localization.t(
    'services.${_serviceKey(service)}',
    fallback: service.name,
  );
}

String _localizedServiceShortName(
  LocalizationProvider localization,
  DeliveryService service,
) {
  return localization.t(
    'services.${_serviceKey(service)}',
    fallback: service.shortName,
  );
}

String _localizedServiceSubtitle(
  LocalizationProvider localization,
  DeliveryService service,
) {
  return localization.t(
    'services.${_serviceKey(service)}Subtitle',
    fallback: service.subtitle,
  );
}

class ServiceSelectorScreen extends StatefulWidget {
  const ServiceSelectorScreen({super.key});

  @override
  State<ServiceSelectorScreen> createState() => _ServiceSelectorScreenState();
}

class _ServiceSelectorScreenState extends State<ServiceSelectorScreen> {
  List<DeliveryService>? _services;
  String? _error;
  bool _autoNavigated = false;

  @override
  void initState() {
    super.initState();
    _loadServices();
  }

  Future<void> _loadServices() async {
    if (mounted)
      setState(() {
        _services = null;
        _error = null;
      });
    try {
      final response = await ApiService().get(
        ApiConstants.services,
        includeAuth: false,
      );
      final data = response is Map ? response['data'] : null;
      if (data is! List) throw ApiException('Services are unavailable.');
      final available = <DeliveryService>[];
      for (final item in data.whereType<Map>()) {
        final route = '/service/${item['slug']}';
        for (final service in deliveryServices) {
          if (service.routeName == route) available.add(service);
        }
      }
      _services = available;
      if (available.length == 1 && mounted && !_autoNavigated) {
        _autoNavigated = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.of(context)
              .pushReplacementNamed(available.single.routeName);
        });
      }
    } catch (e) {
      _error = e.toString().replaceFirst('ApiException: ', '');
    } finally {
      if (mounted) setState(() {});
    }
  }

  Future<void> _openService(
    BuildContext context,
    DeliveryService service,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ServiceSwitchingScreen(service: service),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final localization = context.watch<LocalizationProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  Text(
                    localization.t(
                      'services.chooseService',
                      fallback: 'Choose a service',
                    ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: const Color(0xFF111827),
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    localization.t(
                      'services.whatUse',
                      fallback: 'What would you like to use?',
                    ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFF64748B),
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 28),
                  if (_services == null && _error == null)
                    const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error != null) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(_error!, textAlign: TextAlign.center),
                    ),
                    OutlinedButton(
                      onPressed: _loadServices,
                      child: Text(
                        localization.t(
                          'common.tryAgain',
                          fallback: 'Try again',
                        ),
                      ),
                    ),
                  ] else if (_services!.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        localization.t(
                          'services.unavailable',
                          fallback:
                              'No delivery services are currently available.',
                        ),
                        textAlign: TextAlign.center,
                      ),
                    )
                  else
                    for (final service in _services!) ...[
                      _ServiceCard(
                        service: service,
                        localization: localization,
                        onTap: () => _openService(context, service),
                      ),
                      const SizedBox(height: 16),
                    ],
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.history_rounded,
                        size: 18,
                        color: Color(0xFF64748B),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        localization.t(
                          'storefront.youCanChangeService',
                          fallback: 'You can change service anytime',
                        ),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: const Color(0xFF64748B),
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ServiceSwitchingScreen extends StatefulWidget {
  const ServiceSwitchingScreen({super.key, required this.service});

  final DeliveryService service;

  @override
  State<ServiceSwitchingScreen> createState() => _ServiceSwitchingScreenState();
}

class _ServiceSwitchingScreenState extends State<ServiceSwitchingScreen> {
  @override
  void initState() {
    super.initState();
    Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(widget.service.routeName);
    });
  }

  @override
  Widget build(BuildContext context) {
    final localization = context.watch<LocalizationProvider>();
    final screen = MediaQuery.sizeOf(context);
    final cardWidth = screen.width.clamp(0.0, 430.0);
    final cardHeight = screen.height.clamp(0.0, 640.0);
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SizedBox.expand(
        child: Center(
          child: SizedBox(
            width: cardWidth,
            height: cardHeight,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white,
                    widget.service.backgroundColor,
                    widget.service.backgroundColor.withOpacity(0.86),
                  ],
                  stops: const [0, 0.34, 1],
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: widget.service.color.withOpacity(0.18),
                    blurRadius: 34,
                    offset: const Offset(0, 22),
                  ),
                  BoxShadow(
                    color: Colors.white.withOpacity(0.9),
                    blurRadius: 0,
                    spreadRadius: 1,
                    offset: const Offset(0, 0),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 70, 28, 54),
                child: Column(
                  children: [
                    const Spacer(),
                    _FloatingServiceImage(
                      service: widget.service,
                      height: 250,
                    ),
                    const Spacer(flex: 2),
                    Text(
                      localization.t(
                        'storefront.switchingTo',
                        fallback: 'Switching to',
                      ),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: const Color(0xFF111827),
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _localizedServiceShortName(localization, widget.service),
                      style: Theme.of(context).textTheme.displaySmall?.copyWith(
                            color: const Color(0xFF111827),
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      localization.t(
                        'storefront.preparingExperience',
                        fallback: 'Preparing your experience...',
                      ),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: const Color(0xFF111827),
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                    const SizedBox(height: 32),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        minHeight: 4,
                        value: 0.62,
                        color: widget.service.color,
                        backgroundColor: Colors.white.withOpacity(0.75),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.service,
    required this.localization,
    required this.onTap,
  });

  final DeliveryService service;
  final LocalizationProvider localization;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 124,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: service.color.withOpacity(0.16),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
          const BoxShadow(
            color: Color(0x16000000),
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withOpacity(0.38),
                service.backgroundColor,
                service.backgroundColor.withOpacity(0.82),
              ],
              stops: const [0, 0.36, 1],
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  Positioned(
                    left: 12,
                    top: 18,
                    child: _SoftBubble(
                      color: service.color,
                      size: 38,
                      opacity: 0.11,
                    ),
                  ),
                  Positioned(
                    left: 86,
                    bottom: 8,
                    child: _SoftBubble(
                      color: service.color,
                      size: 22,
                      opacity: 0.12,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 112,
                          child: _FloatingServiceImage(
                            service: service,
                            height: 100,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _localizedServiceName(localization, service),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      color: const Color(0xFF111827),
                                      fontWeight: FontWeight.w900,
                                    ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _localizedServiceSubtitle(
                                  localization,
                                  service,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: const Color(0xFF111827),
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: service.color.withOpacity(0.16),
                                blurRadius: 14,
                                offset: const Offset(0, 7),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            color: service.color,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingServiceImage extends StatelessWidget {
  const _FloatingServiceImage({
    required this.service,
    required this.height,
  });

  final DeliveryService service;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Transform.translate(
          offset: Offset(0, height * 0.34),
          child: Container(
            width: height * 0.78,
            height: height * 0.16,
            decoration: BoxDecoration(
              color: service.color.withOpacity(0.20),
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(
                  color: service.color.withOpacity(0.20),
                  blurRadius: 18,
                  spreadRadius: 2,
                ),
              ],
            ),
          ),
        ),
        Image.asset(
          service.assetPath,
          height: height,
          fit: BoxFit.contain,
        ),
      ],
    );
  }
}

class _SoftBubble extends StatelessWidget {
  const _SoftBubble({
    required this.color,
    required this.size,
    required this.opacity,
  });

  final Color color;
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withOpacity(opacity),
        shape: BoxShape.circle,
      ),
    );
  }
}
