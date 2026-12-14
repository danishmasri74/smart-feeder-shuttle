import 'package:flutter/material.dart';

import '../../theme.dart';
import '../session.dart';
import 'driver_earnings.dart';
import 'driver_profile.dart';
import 'driver_trips.dart';

/// Dark card used across the driver screens (high contrast in a car).
class DarkCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? border;
  final VoidCallback? onTap;
  const DarkCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.border, this.onTap});
  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: C.driverCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border ?? const Color(0xFF2C3E54)),
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(16), onTap: onTap, child: box));
  }
}

const darkText = TextStyle(color: Colors.white);
const darkMuted = TextStyle(color: C.onDarkMuted, fontSize: 13);

class DriverShell extends StatefulWidget {
  const DriverShell({super.key});
  @override
  State<DriverShell> createState() => _DriverShellState();
}

class _DriverShellState extends State<DriverShell> {
  int _tab = 0;
  @override
  Widget build(BuildContext context) {
    final user = Session.of(context);
    // Drivers can only see trips once an admin approves their documents.
    if (!user.isActive) return const DriverProfileScreen();
    const pages = [DriverTripsScreen(), DriverEarningsScreen(), DriverProfileScreen()];
    return Scaffold(
      backgroundColor: C.driverDark,
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: const Color(0xFF16222F),
          indicatorColor: C.amber,
          labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
              fontSize: 11, fontWeight: FontWeight.w700, color: s.contains(WidgetState.selected) ? Colors.white : C.onDarkMuted)),
          iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? C.navy : C.onDarkMuted)),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.directions_car_outlined), label: 'Trips'),
            NavigationDestination(icon: Icon(Icons.payments_outlined), label: 'Earnings'),
            NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
          ],
        ),
      ),
    );
  }
}
