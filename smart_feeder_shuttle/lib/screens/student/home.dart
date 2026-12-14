import 'package:flutter/material.dart';

import '../../models.dart';
import '../../services/db.dart';
import '../../theme.dart';
import '../session.dart';
import 'boarding_pass.dart';
import 'book_seat.dart';
import 'notifications.dart';
import 'student_shell.dart';

class StudentHome extends StatefulWidget {
  const StudentHome({super.key});
  @override
  State<StudentHome> createState() => _StudentHomeState();
}

class _StudentHomeState extends State<StudentHome> {
  String? _routeId;
  int _dayOffset = 0;

  String _greeting() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : (h < 18 ? 'Good afternoon' : 'Good evening');
  }

  @override
  Widget build(BuildContext context) {
    final user = Session.of(context);
    final firstName = user.name.split(' ').first;
    return StreamBuilder<List<Booking>>(
      stream: Db.studentBookings(user.id),
      builder: (context, bSnap) {
        final bookings = bSnap.data ?? [];
        final now = DateTime.now();
        final upcoming = bookings.where((b) => b.isActive && b.departureAt.isAfter(now.subtract(const Duration(minutes: 30)))).toList();
        return CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: Container(
              color: C.navy,
              padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 16, 20, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${_greeting()}, $firstName', style: const TextStyle(fontSize: 13, color: C.onNavyMuted)),
                      const SizedBox(height: 2),
                      Text('Where to?', style: display(22, color: Colors.white)),
                    ]),
                  ),
                  _WalletChip(uid: user.id),
                  const SizedBox(width: 8),
                  _Bell(uid: user.id),
                ]),
                if (upcoming.isNotEmpty) ...[const SizedBox(height: 16), _NextTripCard(booking: upcoming.first)],
              ]),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            sliver: SliverToBoxAdapter(
              child: StreamBuilder<List<RouteInfo>>(
                stream: Db.allRoutes(),
                builder: (context, rSnap) {
                  final routes = (rSnap.data ?? []).where((r) => r.active).toList();
                  if (rSnap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                  if (routes.isEmpty) return const EmptyState('No routes are running yet. An admin needs to set them up.');
                  final route = routes.firstWhere((r) => r.id == _routeId, orElse: () => routes.first);
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (routes.length > 1)
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: [for (final r in routes) ButtonSegment(value: r.id, label: Text(r.shortLabel))],
                        selected: {route.id},
                        onSelectionChanged: (s) => setState(() => _routeId = s.first),
                      ),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(child: Text('Departures · ${route.origin} → ${route.destination}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      for (final d in [0, 1])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(d == 0 ? 'Today' : 'Tomorrow'),
                            selected: _dayOffset == d,
                            onSelected: (_) => setState(() => _dayOffset = d),
                          ),
                        ),
                      const Spacer(),
                      Text('${rm(route.fare)} / seat', style: const TextStyle(fontSize: 13, color: C.muted)),
                    ]),
                    const SizedBox(height: 10),
                    _Departures(route: route, day: DateTime(now.year, now.month, now.day + _dayOffset), myBookings: bookings),
                    const SizedBox(height: 6),
                    Text(
                      'A trip goes ahead with at least ${students(route.minPassengers)} and a driver. If it doesn’t, your ${rm(route.fare)} comes back automatically.',
                      style: const TextStyle(fontSize: 12, color: C.muted, height: 1.5),
                    ),
                  ]);
                },
              ),
            ),
          ),
        ]);
      },
    );
  }
}

class _WalletChip extends StatelessWidget {
  final String uid;
  const _WalletChip({required this.uid});
  @override
  Widget build(BuildContext context) => StreamBuilder<Wallet>(
        stream: Db.wallet(uid),
        builder: (context, s) => Semantics(
          button: true,
          label: 'Wallet, ${rm(s.data?.available ?? 0)} available',
          child: InkWell(
            onTap: () => StudentShell.of(context)?.go(StudentShellState.wallet),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: C.navyMid, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                const Icon(Icons.account_balance_wallet_outlined, color: C.amber, size: 18),
                const SizedBox(width: 8),
                Text(rm(s.data?.available ?? 0), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
              ]),
            ),
          ),
        ),
      );
}

class _Bell extends StatelessWidget {
  final String uid;
  const _Bell({required this.uid});
  @override
  Widget build(BuildContext context) => StreamBuilder<List<AppNotification>>(
        stream: Db.userNotifications(uid),
        builder: (context, s) {
          final unread = (s.data ?? []).where((n) => !n.read).length;
          return Container(
            decoration: BoxDecoration(color: C.navyMid, borderRadius: BorderRadius.circular(12)),
            child: IconButton(
              tooltip: unread == 0 ? 'Notifications' : 'Notifications, $unread new',
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
              icon: Badge(isLabelVisible: unread > 0, backgroundColor: C.amber, smallSize: 9, child: const Icon(Icons.notifications_none, color: Colors.white)),
            ),
          );
        },
      );
}

class _NextTripCard extends StatelessWidget {
  final Booking booking;
  const _NextTripCard({required this.booking});
  @override
  Widget build(BuildContext context) {
    final b = booking;
    final mins = b.departureAt.difference(DateTime.now()).inMinutes;
    final when = mins < 0 ? 'now' : (mins < 60 ? 'in $mins min' : dayLabel(b.departureAt));
    return StreamBuilder<Trip?>(
      stream: Db.trip(b.tripId),
      builder: (context, s) {
        final t = s.data;
        final confirmed = b.status == BookingStatus.confirmed;
        final heading = confirmed ? 'NEXT TRIP · CONFIRMED' : (t?.status == TripStatus.ready ? 'NEXT TRIP · WAITING FOR DRIVER' : 'NEXT TRIP · NEEDS ${((t?.minPassengers ?? 3) - (t?.booked ?? 0)).clamp(1, 9)} MORE');
        return AppCard(
          borderColor: null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(heading, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: confirmed ? C.okFg : C.warnFg, letterSpacing: 0.4)),
                  const SizedBox(height: 4),
                  Text.rich(TextSpan(children: [
                    TextSpan(text: '${b.time} ', style: display(26)),
                    TextSpan(text: when, style: const TextStyle(fontSize: 14, color: C.muted)),
                  ])),
                ]),
              ),
              if (t?.driverName != null)
                Text('${t!.driverName}\n${t.plate}', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, color: C.muted, height: 1.5)),
            ]),
            const SizedBox(height: 8),
            Text('${b.route} · Seat ${b.seatNo}', style: const TextStyle(fontSize: 13, color: C.label)),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BoardingPassScreen(bookingId: b.id))),
              icon: Icon(confirmed ? Icons.qr_code_2 : Icons.schedule, size: 20),
              label: Text(confirmed ? 'Show QR pass' : 'View booking'),
            ),
          ]),
        );
      },
    );
  }
}

class _Departures extends StatelessWidget {
  final RouteInfo route;
  final DateTime day;
  final List<Booking> myBookings;
  const _Departures({required this.route, required this.day, required this.myBookings});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Trip>>(
      stream: Db.tripsOn(day),
      builder: (context, s) {
        final trips = {for (final t in s.data ?? <Trip>[]) t.id: t};
        final now = DateTime.now();
        final rows = <Widget>[];
        for (final time in route.departureTimes) {
          final p = time.split(':');
          final dep = DateTime(day.year, day.month, day.day, int.parse(p[0]), int.parse(p[1]));
          if (dep.isBefore(now)) continue;
          final id = Db.tripId(route.id, dep);
          final trip = trips[id];
          final mine = myBookings.where((b) => b.tripId == id && (b.isActive || b.status == BookingStatus.boarded)).firstOrNull;
          rows.add(_DepartureRow(route: route, departure: dep, trip: trip, mine: mine));
        }
        if (rows.isEmpty) return const EmptyState('No more departures on this day.');
        return Column(children: rows);
      },
    );
  }
}

class _DepartureRow extends StatelessWidget {
  final RouteInfo route;
  final DateTime departure;
  final Trip? trip;
  final Booking? mine;
  const _DepartureRow({required this.route, required this.departure, this.trip, this.mine});

  @override
  Widget build(BuildContext context) {
    final booked = trip?.booked ?? 0;
    final cap = trip?.capacity ?? route.maxSeats;
    final min = trip?.minPassengers ?? route.minPassengers;
    final status = trip?.status ?? TripStatus.open;
    final cutoff = departure.subtract(Duration(minutes: route.cutoffMinutes));
    final closed = status == TripStatus.expired || status == TripStatus.completed || status == TripStatus.inProgress ||
        (status != TripStatus.confirmed && DateTime.now().isAfter(cutoff));
    final full = booked >= cap;

    late final String badge, label;
    late final Tone tone;
    if (mine != null) {
      badge = 'Your trip';
      tone = Tone.ok;
      label = '$booked of $cap booked · you’re in';
    } else if (closed) {
      badge = 'Closed';
      tone = Tone.neutral;
      label = 'Booking closed';
    } else if (full) {
      badge = 'Full';
      tone = Tone.neutral;
      label = '$cap of $cap seats taken';
    } else if (status == TripStatus.confirmed) {
      badge = 'Confirmed';
      tone = Tone.ok;
      label = '${cap - booked} seat${cap - booked == 1 ? '' : 's'} left · driver assigned';
    } else if (booked >= min) {
      badge = 'Waiting for driver';
      tone = Tone.info;
      label = '$booked of $cap booked';
    } else if (booked == 0) {
      badge = 'Open';
      tone = Tone.info;
      label = 'Be the first to book';
    } else {
      badge = 'Needs ${min - booked} more';
      tone = Tone.warn;
      label = '$booked of $cap booked';
    }
    final enabled = mine != null || (!closed && !full);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          onTap: !enabled
              ? null
              : () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => mine != null ? BoardingPassScreen(bookingId: mine!.id) : BookSeatScreen(route: route, departure: departure),
                    ),
                  ),
          child: Row(children: [
            SizedBox(width: 68, child: Text(hm(departure), style: display(22))),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SeatBars(taken: booked, capacity: cap),
                const SizedBox(height: 6),
                Text(label, style: const TextStyle(fontSize: 13, color: C.muted)),
              ]),
            ),
            Pill(badge, tone),
          ]),
        ),
      ),
    );
  }
}
