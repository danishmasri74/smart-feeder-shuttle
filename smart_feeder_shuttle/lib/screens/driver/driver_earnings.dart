import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models.dart';
import '../../services/db.dart';
import '../../theme.dart';
import '../session.dart';
import 'driver_shell.dart';

class DriverEarningsScreen extends StatelessWidget {
  const DriverEarningsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = Session.of(context);
    return Scaffold(
      backgroundColor: C.driverDark,
      body: SafeArea(
        child: StreamBuilder<List<Payout>>(
          stream: Db.driverPayouts(user.id),
          builder: (context, s) {
            final all = s.data ?? [];
            final now = DateTime.now();
            final weekStart = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
            final week = all.where((p) => !p.createdAt.isBefore(weekStart)).toList();
            final weekShare = week.fold<double>(0, (a, p) => a + p.driverShare);
            final weekGross = week.fold<double>(0, (a, p) => a + p.gross);
            final pending = all.where((p) => p.status != 'settled').fold<double>(0, (a, p) => a + p.driverShare);
            final settled = all.where((p) => p.status == 'settled').fold<double>(0, (a, p) => a + p.driverShare);
            return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
              Text('Earnings', style: display(24, color: Colors.white)),
              const SizedBox(height: 16),
              DarkCard(
                border: C.amber,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('This week · your 85%', style: darkMuted),
                  const SizedBox(height: 4),
                  Text(rm(weekShare), style: display(36, color: C.amber)),
                  const SizedBox(height: 6),
                  Text('${week.length} trips · ${rm(weekGross)} in fares · ${rm(weekGross - weekShare)} platform fee (15%)', style: darkMuted),
                ]),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: Stat('Awaiting settlement', rm(pending), bg: C.driverCard, labelColor: C.onDarkMuted, valueColor: Colors.white)),
                const SizedBox(width: 10),
                Expanded(child: Stat('Settled to date', rm(settled), bg: C.driverCard, labelColor: C.onDarkMuted, valueColor: Colors.white)),
              ]),
              const SizedBox(height: 20),
              const Text('Completed trips', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              if (all.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Center(child: Text('Completed trips will show here.', style: darkMuted))),
              for (final p in all)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: DarkCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                          Text('${DateFormat('d MMM').format(p.createdAt)} · ${p.boardings} passengers · ${rm(p.gross)} gross', style: darkMuted),
                        ]),
                      ),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(rm(p.driverShare), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Pill(p.status == 'settled' ? 'Settled' : 'Pending', p.status == 'settled' ? Tone.ok : Tone.warn),
                      ]),
                    ]),
                  ),
                ),
              const SizedBox(height: 8),
              const Text('Settlements are recorded by Facilities Management. This prototype does not move real money.', style: darkMuted, textAlign: TextAlign.center),
            ]);
          },
        ),
      ),
    );
  }
}
