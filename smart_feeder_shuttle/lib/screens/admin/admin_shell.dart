import 'package:flutter/material.dart';

import '../../services/fare_service.dart';
import 'admin_finance.dart';
import 'admin_home.dart';
import 'admin_routes.dart';
import 'admin_trips.dart';
import 'admin_users.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});
  static AdminShellState? of(BuildContext context) => context.findAncestorStateOfType<AdminShellState>();
  @override
  State<AdminShell> createState() => AdminShellState();
}

class AdminShellState extends State<AdminShell> {
  static const overview = 0, trips = 1, users = 2, finance = 3, routes = 4;
  int _tab = overview;
  void go(int tab) => setState(() => _tab = tab);

  @override
  void initState() {
    super.initState();
    FareService.expireOverdueTrips().catchError((_) => 0);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _tab, children: const [AdminHome(), AdminTripsScreen(), AdminUsersScreen(), AdminFinanceScreen(), AdminRoutesScreen()]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: go,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Overview'),
            NavigationDestination(icon: Icon(Icons.directions_car_outlined), selectedIcon: Icon(Icons.directions_car), label: 'Trips'),
            NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'Users'),
            NavigationDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'Finance'),
            NavigationDestination(icon: Icon(Icons.route_outlined), selectedIcon: Icon(Icons.route), label: 'Routes'),
          ],
        ),
      );
}
