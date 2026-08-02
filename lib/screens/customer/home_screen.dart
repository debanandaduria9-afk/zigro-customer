import 'package:flutter/material.dart';

import 'home_screen_production.dart';
import 'service_selector_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ServiceSelectorScreen();
  }
}

class FoodServiceHomeScreen extends StatelessWidget {
  const FoodServiceHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomerHomeScreenProduction();
  }
}
