import 'package:flutter/material.dart';

import '../../models.dart';
import '../../services/db.dart';
import '../../services/fare_service.dart';
import '../../theme.dart';
import 'driver_scan.dart';
import 'driver_shell.dart';

/// Passenger list, boarding, start and complete for one accepted trip.
class DriverTripScreen extends StatelessWidget {
  final String tripId;
  const DriverTripScreen({super.key, required this.tripId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.driverDark,
      appBar: AppBar(backgroundColor: C.driverDark, foregroundColor: Colors.white, title: Text('Trip', style: display(20, color: Colors.white))),
      body: StreamBuilder<Trip?>(
        stream: Db.trip(tripId),
        builder: (context, tSnap) {
          final t = tSnap.data;
          if (t == null) return const Center(child: CircularProgressIndicator());
          return StreamBuilder<List<Booking>>(
            stream: Db.tripBookings(tripId),
            builder: (context, bSnap) {
              final bookings = (bSnap.data ?? []).where((b) => b.isActive || b.status == BookingStatus.boarded || b.status == BookingStatus.noShow).toList();
              final inProgress = t.status == TripStatus.inProgress;
              final done = t.status == TripStatus.completed;
              final gross = t.boardedCount * t.fare;
              return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                DarkCard(
                  border: inProgress ? C.amber : null,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text('${dayLabel(t.departureAt)} ${t.time}', style: display(28, color: Colors.white))),
                      Pill(
                        done ? 'Completed' : (inProgress ? 'In progress' : 'Boarding'),
                        done ? Tone.neutral : (inProgress ? Tone.warn : Tone.ok),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Text(t.route, style: const TextStyle(color: Colors.white, fontSize: 15)),
                    Text('Pickup: ${t.pickup} · Drop-off: ${t.dropoff}', style: darkMuted),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: _mini('Boarded', '${t.boardedCount} / ${bookings.length}')),
                      Expanded(child: _mini('Fares collected', rm(gross))),
                      Expanded(child: _mini('Your 85%', rm(gross * (100 - t.commissionPct) / 100))),
                    ]),
                  ]),
                ),
                const SizedBox(height: 18),
                const Text('Passengers', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (bookings.isEmpty) const Text('No passengers.', style: darkMuted),
                for (final b in bookings)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: DarkCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(children: [
                        Initials(b.studentName, size: 38, bg: const Color(0xFF2C3E54), fg: Colors.white),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(b.studentName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                            Text('Seat ${b.seatNo}', style: darkMuted),
                          ]),
                        ),
                        switch (b.status) {
                          BookingStatus.boarded => Pill('Boarded${b.boardedAt != null ? ' ${hm(b.boardedAt!)}' : ''}', Tone.ok),
                          BookingStatus.noShow => const Pill('No-show', Tone.bad),
                          _ => const Pill('Not scanned', Tone.neutral),
                        },
                      ]),
                    ),
                  ),
                const SizedBox(height: 16),
                if (!done) ...[
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: C.amber, foregroundColor: C.ink),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DriverScanScreen(trip: t))),
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('Scan student QR'),
                  ),
                  const SizedBox(height: 10),
                  if (!inProgress)
                    OutlinedButton(
                      style: _darkOutline,
                      onPressed: () => guard(context, () => FareService.start(t), success: 'Trip started. Drive safely.'),
                      child: const Text('Start trip'),
                    )
                  else
                    OutlinedButton(
                      style: _darkOutline,
                      onPressed: () => _confirmComplete(context, t, bookings),
                      child: const Text('Complete trip'),
                    ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => _delay(context, t),
                    child: const Text('Running late? Tell passengers', style: TextStyle(color: C.amber)),
                  ),
                ] else
                  const Text('Trip complete. Your share appears under Earnings once Facilities Management settles it.', style: darkMuted, textAlign: TextAlign.center),
              ]);
            },
          );
        },
      ),
    );
  }

  static final _darkOutline = OutlinedButton.styleFrom(
    backgroundColor: Colors.transparent,
    foregroundColor: Colors.white,
    minimumSize: const Size.fromHeight(52),
    side: const BorderSide(color: Color(0xFF3D536C)),
  );

  Widget _mini(String k, String v) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: const TextStyle(color: C.onDarkMuted, fontSize: 12)),
        Text(v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
      ]);

  Future<void> _confirmComplete(BuildContext context, Trip t, List<Booking> bookings) async {
    final unscanned = bookings.where((b) => b.status == BookingStatus.confirmed).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Complete this trip?'),
        content: Text(unscanned == 0
            ? 'All passengers were scanned. ${rm(t.boardedCount * t.fare)} in fares goes to settlement.'
            : '$unscanned passenger${unscanned == 1 ? ' was' : 's were'} not scanned and will be marked as no-show. Their hold is released, not charged.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Not yet')),
          FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(0, 44)), onPressed: () => Navigator.pop(d, true), child: const Text('Complete')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await guard(context, () => FareService.complete(t), success: 'Trip completed. Payout recorded.');
    }
  }

  Future<void> _delay(BuildContext context, Trip t) async {
    final mins = await showDialog<int>(
      context: context,
      builder: (d) => SimpleDialog(
        title: const Text('How late will you be?'),
        children: [for (final m in [5, 10, 15]) SimpleDialogOption(onPressed: () => Navigator.pop(d, m), child: Text('About $m minutes'))],
      ),
    );
    if (mins != null && context.mounted) {
      await guard(context, () => FareService.reportDelay(t, mins), success: 'Passengers told you’re $mins min late.');
    }
  }
}
