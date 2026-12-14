import 'package:flutter/material.dart';

import '../../models.dart';
import '../../services/db.dart';
import '../../theme.dart';
import '../session.dart';
import 'boarding_pass.dart';
import 'cancel_sheet.dart';

class MyTripsScreen extends StatelessWidget {
  const MyTripsScreen({super.key});

  static (String, Tone) statusOf(Booking b, Trip? t) => switch (b.status) {
        BookingStatus.confirmed => ('Confirmed', Tone.ok),
        BookingStatus.held => t?.status == TripStatus.ready
            ? ('Waiting for driver', Tone.info)
            : ('Needs ${((t?.minPassengers ?? 3) - (t?.booked ?? 0)).clamp(1, 9)} more', Tone.warn),
        BookingStatus.boarded => ('Completed', Tone.ok),
        BookingStatus.released => ('Didn’t run', Tone.neutral),
        BookingStatus.cancelled => ('Cancelled', Tone.bad),
        BookingStatus.noShow => ('No-show', Tone.bad),
        _ => (b.status, Tone.neutral),
      };

  @override
  Widget build(BuildContext context) {
    final user = Session.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('My trips', style: display(22)), automaticallyImplyLeading: false),
      body: StreamBuilder<List<Booking>>(
        stream: Db.studentBookings(user.id),
        builder: (context, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final all = s.data!;
          final upcoming = all.where((b) => b.isActive).toList();
          final past = all.where((b) => !b.isActive).toList()..sort((a, b) => b.departureAt.compareTo(a.departureAt));
          return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
            const SectionTitle('Upcoming'),
            if (upcoming.isEmpty) const EmptyState('No upcoming trips. Book a seat from Home.'),
            for (final b in upcoming) _UpcomingCard(b),
            const SizedBox(height: 8),
            const SectionTitle('Past'),
            if (past.isEmpty) const EmptyState('Your completed and cancelled trips will show here.'),
            if (past.isNotEmpty)
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(children: [
                  for (final (i, b) in past.indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    InkWell(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BoardingPassScreen(bookingId: b.id))),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${dayLabel(b.departureAt)} ${b.time}', style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text(b.route, style: const TextStyle(fontSize: 12, color: C.muted)),
                            ]),
                          ),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Pill(statusOf(b, null).$1, statusOf(b, null).$2),
                            const SizedBox(height: 4),
                            Text(b.status == BookingStatus.boarded ? rm(b.fare) : 'Released', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          ]),
                        ]),
                      ),
                    ),
                  ],
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

class _UpcomingCard extends StatelessWidget {
  final Booking b;
  const _UpcomingCard(this.b);
  @override
  Widget build(BuildContext context) => StreamBuilder<Trip?>(
        stream: Db.trip(b.tripId),
        builder: (context, s) {
          final t = s.data;
          final (label, tone) = MyTripsScreen.statusOf(b, t);
          final confirmed = b.status == BookingStatus.confirmed;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text.rich(TextSpan(children: [
                        TextSpan(text: '${b.time} ', style: display(22)),
                        TextSpan(text: dayLabel(b.departureAt), style: const TextStyle(fontSize: 13, color: C.muted)),
                      ])),
                      const SizedBox(height: 2),
                      Text('${b.route} · Seat ${b.seatNo}', style: const TextStyle(fontSize: 13, color: C.muted)),
                    ]),
                  ),
                  Pill(label, tone),
                ]),
                if (!confirmed && t != null) ...[
                  const SizedBox(height: 10),
                  Text('${t.booked} of ${t.minPassengers} booked · ${rm(b.fare)} held · released at ${hm(t.cutoffAt)} if it doesn’t go ahead',
                      style: const TextStyle(fontSize: 12, color: C.muted)),
                ],
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: OutlinedButton(onPressed: () => showCancelSheet(context, b, t), child: const Text('Cancel'))),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BoardingPassScreen(bookingId: b.id))),
                      child: Text(confirmed ? 'Show QR pass' : 'Details'),
                    ),
                  ),
                ]),
              ]),
            ),
          );
        },
      );
}
