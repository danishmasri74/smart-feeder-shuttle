import 'package:flutter/material.dart';

import '../../models.dart';
import '../../services/account_service.dart';
import '../../services/db.dart';
import '../../services/fare_service.dart';
import '../../theme.dart';
import '../session.dart';
import 'driver_shell.dart';
import 'driver_trip.dart';

/// Trip requests (minimum reached, no driver yet) plus the driver's own trips.
class DriverTripsScreen extends StatelessWidget {
  const DriverTripsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = Session.of(context);
    return Scaffold(
      backgroundColor: C.driverDark,
      body: SafeArea(
        child: StreamBuilder<Vehicle?>(
          stream: Db.vehicle(user.vehicleId),
          builder: (context, vSnap) {
            final vehicle = vSnap.data;
            return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Hi, ${user.name.split(' ').first}', style: darkMuted),
                    Text('Trip requests', style: display(24, color: Colors.white)),
                  ]),
                ),
                if (vehicle != null) Pill(vehicle.plate, const Tone(Color(0xFF2C3E54), Colors.white)),
              ]),
              const SizedBox(height: 16),
              DarkCard(
                border: user.available ? C.amber : null,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: C.navy,
                  activeTrackColor: C.amber,
                  value: user.available,
                  onChanged: (v) => guard(context, () => AccountService.setAvailable(user.id, v)),
                  title: Text(user.available ? 'You’re available' : 'You’re offline', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  subtitle: Text(user.available ? 'New requests appear below' : 'Switch on to see trip requests', style: darkMuted),
                ),
              ),
              const SizedBox(height: 20),
              _MyTrips(uid: user.id),
              const SizedBox(height: 8),
              const Text('Open requests', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              if (!user.available)
                const _DarkEmpty('Go available to receive trip requests.')
              else if (vehicle == null)
                const _DarkEmpty('No vehicle linked to your account.')
              else
                StreamBuilder<List<Trip>>(
                  stream: Db.tripsWithStatus(TripStatus.ready),
                  builder: (context, s) {
                    final now = DateTime.now();
                    final list = (s.data ?? [])
                        .where((t) => !t.hasDriver && !t.rejectedBy.contains(user.id) && t.departureAt.isAfter(now) && t.booked <= vehicle.capacity)
                        .toList();
                    if (list.isEmpty) return const _DarkEmpty('No requests right now. Trips show up here once enough students book.');
                    return Column(children: [for (final t in list) _Request(trip: t, driver: user, vehicle: vehicle)]);
                  },
                ),
            ]);
          },
        ),
      ),
    );
  }
}

class _DarkEmpty extends StatelessWidget {
  final String text;
  const _DarkEmpty(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Center(child: Text(text, textAlign: TextAlign.center, style: darkMuted)),
      );
}

class _MyTrips extends StatelessWidget {
  final String uid;
  const _MyTrips({required this.uid});
  @override
  Widget build(BuildContext context) => StreamBuilder<List<Trip>>(
        stream: Db.driverTrips(uid),
        builder: (context, s) {
          final mine = (s.data ?? []).where((t) => t.status == TripStatus.confirmed || t.status == TripStatus.inProgress).toList()
            ..sort((a, b) => a.departureAt.compareTo(b.departureAt));
          if (mine.isEmpty) return const SizedBox.shrink();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Your trips', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final t in mine)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DarkCard(
                  border: C.amber,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DriverTripScreen(tripId: t.id))),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${dayLabel(t.departureAt)} ${t.time}', style: display(22, color: Colors.white)),
                        const SizedBox(height: 4),
                        Text(t.route, style: darkMuted),
                        Text('${t.boardedCount} of ${t.booked} boarded', style: darkMuted),
                      ]),
                    ),
                    Pill(t.status == TripStatus.inProgress ? 'In progress' : 'Boarding', t.status == TripStatus.inProgress ? Tone.warn : Tone.ok),
                    const Icon(Icons.chevron_right, color: C.onDarkMuted),
                  ]),
                ),
              ),
            const SizedBox(height: 12),
          ]);
        },
      );
}

class _Request extends StatelessWidget {
  final Trip trip;
  final AppUser driver;
  final Vehicle vehicle;
  const _Request({required this.trip, required this.driver, required this.vehicle});

  @override
  Widget build(BuildContext context) {
    final t = trip;
    final earn = t.booked * t.fare * (100 - t.commissionPct) / 100;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DarkCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${dayLabel(t.departureAt)} ${t.time}', style: display(26, color: Colors.white)),
                const SizedBox(height: 4),
                Text(t.route, style: const TextStyle(color: Colors.white, fontSize: 14)),
                Text('Pickup: ${t.pickup}', style: darkMuted),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(rm(earn), style: display(20, color: C.amber)),
              const Text('your 85%', style: darkMuted),
            ]),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            SeatBars(taken: t.booked, capacity: t.capacity),
            const SizedBox(width: 6),
            Text('${students(t.booked)} booked', style: darkMuted),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(backgroundColor: Colors.transparent, foregroundColor: Colors.white, side: const BorderSide(color: Color(0xFF3D536C))),
                onPressed: () => guard(context, () => FareService.reject(t, driver.id), success: 'Request declined.'),
                child: const Text('Decline'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: C.amber, foregroundColor: C.ink, minimumSize: const Size.fromHeight(48)),
                onPressed: () async {
                  final ok = await guard(context, () => FareService.accept(t, driver, vehicle), success: 'Trip accepted. Students have been notified.');
                  if (ok && context.mounted) {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => DriverTripScreen(tripId: t.id)));
                  }
                },
                child: const Text('Accept trip'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
