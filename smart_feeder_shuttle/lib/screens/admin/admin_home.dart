import 'package:flutter/material.dart';

import '../../models.dart';
import '../../services/account_service.dart';
import '../../services/db.dart';
import '../../services/fare_service.dart';
import '../../theme.dart';
import '../session.dart';
import 'admin_approval.dart';
import 'admin_shell.dart';
import 'admin_transactions.dart';

class AdminHome extends StatelessWidget {
  const AdminHome({super.key});

  @override
  Widget build(BuildContext context) {
    final user = Session.of(context);
    final today = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Facilities Management', style: TextStyle(fontSize: 12, color: C.muted, fontWeight: FontWeight.w500)),
          Text('Today’s operations', style: display(22)),
        ]),
        actions: [
          IconButton(tooltip: 'Sign out', onPressed: AccountService.signOut, icon: const Icon(Icons.logout)),
        ],
      ),
      body: StreamBuilder<List<Trip>>(
        stream: Db.tripsOn(today),
        builder: (context, s) {
          final trips = s.data ?? [];
          final running = trips.where((t) => t.status == TripStatus.confirmed || t.status == TripStatus.inProgress).length;
          final waiting = trips.where((t) => t.status == TripStatus.ready).length;
          final boardings = trips.fold<int>(0, (a, t) => a + t.boardedCount);
          final fares = trips.fold<double>(0, (a, t) => a + t.boardedCount * t.fare);
          return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
            Text('Signed in as ${user.name}', style: const TextStyle(fontSize: 13, color: C.muted)),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.9,
              children: [
                Stat('Trips today', '${trips.length}'),
                Stat('Running / confirmed', '$running'),
                Stat('Boardings', '$boardings'),
                Stat('Fares collected', rm(fares)),
              ],
            ),
            const SizedBox(height: 16),
            const SectionTitle('Needs attention'),
            if (waiting > 0)
              _Attention(
                icon: Icons.person_search_outlined,
                tone: Tone.warn,
                title: '$waiting trip${waiting == 1 ? '' : 's'} waiting for a driver',
                body: 'Minimum reached but no driver accepted yet. Assign one before the cutoff.',
                onTap: () => AdminShell.of(context)?.go(AdminShellState.trips),
              ),
            StreamBuilder<List<AppUser>>(
              stream: Db.usersWithRole(Role.driver),
              builder: (context, d) {
                final pending = (d.data ?? []).where((u) => u.status == 'pending').toList();
                if (pending.isEmpty) return const SizedBox.shrink();
                return _Attention(
                  icon: Icons.badge_outlined,
                  tone: Tone.info,
                  title: '${pending.length} driver application${pending.length == 1 ? '' : 's'}',
                  body: 'Check documents and approve or ask for changes.',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AdminApprovalScreen(driver: pending.first))),
                );
              },
            ),
            StreamBuilder<List<Incident>>(
              stream: Db.openIncidents(),
              builder: (context, d) {
                final open = d.data ?? [];
                if (open.isEmpty) return const SizedBox.shrink();
                final safety = open.where((i) => i.category == 'Safety').length;
                return _Attention(
                  icon: safety > 0 ? Icons.health_and_safety_outlined : Icons.receipt_long_outlined,
                  tone: safety > 0 ? Tone.bad : Tone.info,
                  title: '${open.length} open report${open.length == 1 ? '' : 's'}${safety > 0 ? ' · $safety safety' : ''}',
                  body: 'Refund requests and incident reports from students and drivers.',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminTransactionsScreen(initialTab: 1))),
                );
              },
            ),
            if (waiting == 0) const Padding(padding: EdgeInsets.only(bottom: 8), child: Note('No trips are waiting for a driver.', icon: Icons.check_circle_outline, tone: Tone.ok)),
            const SizedBox(height: 12),
            const SectionTitle('Tools'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.timer_off_outlined, color: C.navy),
                  title: const Text('Run expiry check now'),
                  subtitle: const Text('Expire trips past cutoff and release their holds'),
                  onTap: () async {
                    final n = await FareService.expireOverdueTrips();
                    if (context.mounted) toast(context, n == 0 ? 'Nothing to expire.' : '$n trip${n == 1 ? '' : 's'} expired. Holds released.');
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.receipt_long_outlined, color: C.navy),
                  title: const Text('Transactions & refunds'),
                  subtitle: const Text('Audit log of every wallet movement'),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminTransactionsScreen())),
                ),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

class _Attention extends StatelessWidget {
  final IconData icon;
  final Tone tone;
  final String title, body;
  final VoidCallback onTap;
  const _Attention({required this.icon, required this.tone, required this.title, required this.body, required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          onTap: onTap,
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: tone.fg, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(body, style: const TextStyle(fontSize: 13, color: C.muted)),
              ]),
            ),
            const Icon(Icons.chevron_right, color: C.muted),
          ]),
        ),
      );
}
