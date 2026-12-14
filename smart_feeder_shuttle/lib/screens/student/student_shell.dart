import 'package:flutter/material.dart';

import '../../services/fare_service.dart';
import 'home.dart';
import 'my_trips.dart';
import 'profile.dart';
import 'wallet.dart';

class StudentShell extends StatefulWidget {
  const StudentShell({super.key});
  /// Screens pushed on top of the tab bar (book seat, top up, notifications)
  /// are not its descendants, so the shell is looked up directly.
  static StudentShellState? of(BuildContext context) => StudentShellState._current;
  @override
  State<StudentShell> createState() => StudentShellState();
}

class StudentShellState extends State<StudentShell> {
  static const home = 0, trips = 1, wallet = 2, profile = 3;
  static StudentShellState? _current;
  int _tab = home;

  void go(int tab) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    setState(() => _tab = tab);
  }

  @override
  void dispose() {
    if (_current == this) _current = null;
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _current = this;
    // No server in the prototype: every client helps expire trips that missed their cutoff.
    FareService.expireOverdueTrips().catchError((_) => 0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _tab, children: const [StudentHome(), MyTripsScreen(), WalletScreen(), ProfileScreen()]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.confirmation_number_outlined), selectedIcon: Icon(Icons.confirmation_number), label: 'Trips'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet), label: 'Wallet'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
