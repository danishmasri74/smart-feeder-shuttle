import 'package:flutter/material.dart';

import '../../models.dart';
import '../../services/db.dart';
import '../../services/fare_service.dart';
import '../../theme.dart';

class AdminTripsScreen extends StatefulWidget {
  const AdminTripsScreen({super.key});
  @override
  State<AdminTripsScreen> createState() => _AdminTripsScreenState();
}

class _AdminTripsScreenState extends State<AdminTripsScreen> {
  int _offset = 0;

  static (String, Tone) statusOf(Trip t) => switch (t.status) {
        TripStatus.open => ('Needs ${(t.minPassengers - t.booked).clamp(1, 9)} more', Tone.warn),
        TripStatus.ready => ('No driver yet', Tone.bad),
        TripStatus.confirmed => ('Confirmed', Tone.ok),
        TripStatus.inProgress => ('In progress', Tone.info),
        TripStatus.completed => ('Completed', Tone.neutral),
        TripStatus.expired => ('Expired', Tone.neutral),
        _ => (t.status, Tone.neutral),
      };

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day + _offset);
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, title: Text('Trips', style: display(22))),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(children: [
            for (final (o, label) in [(-1, 'Yesterday'), (0, 'Today'), (1, 'Tomorrow')])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(label: Text(label), selected: _offset == o, onSelected: (_) => setState(() => _offset = o)),
              ),
          ]),
        ),
        Expanded(
          child: StreamBuilder<List<Trip>>(
            stream: Db.tripsOn(day),
            builder: (context, s) {
              final trips = s.data ?? [];
              if (s.hasData && trips.isEmpty) return const EmptyState('No bookings for this day yet.\nTrips appear when the first student books.');
              return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                for (final t in trips)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      borderColor: t.status == TripStatus.ready ? C.badFg : C.border,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          SizedBox(width: 64, child: Text(t.time, style: display(22))),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(t.route, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 4),
                              Row(children: [
                                SeatBars(taken: t.booked, capacity: t.capacity, width: 16),
                                Text('${t.booked}/${t.capacity} · ${t.boardedCount} boarded', style: const TextStyle(fontSize: 12, color: C.muted)),
                              ]),
                            ]),
                          ),
                          Pill(statusOf(t).$1, statusOf(t).$2),
                        ]),
                        if (t.driverName != null) ...[
                          const SizedBox(height: 8),
                          Text('Driver: ${t.driverName} · ${t.plate}', style: const TextStyle(fontSize: 13, color: C.label)),
                        ],
                        if (t.status == TripStatus.ready) ...[
                          const SizedBox(height: 10),
                          FilledButton(
                            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                            onPressed: () => _assign(context, t),
                            child: Text('Assign a driver · cutoff ${hm(t.cutoffAt)}'),
                          ),
                        ],
                      ]),
                    ),
                  ),
              ]);
            },
          ),
        ),
      ]),
    );
  }

  Future<void> _assign(BuildContext context, Trip t) async {
    final drivers = await Db.users.where('role', isEqualTo: 'driver').get();
    final active = drivers.docs.map(AppUser.from).where((d) => d.isActive && d.vehicleId != null).toList()
      ..sort((a, b) => (b.available ? 1 : 0).compareTo(a.available ? 1 : 0));
    if (!context.mounted) return;
    if (active.isEmpty) return toast(context, 'No approved drivers yet.', error: true);
    final chosen = await showModalBottomSheet<AppUser>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (sheet) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
          Text('Assign driver · ${t.time}', style: display(20)),
          const SizedBox(height: 8),
          for (final d in active)
            ListTile(
              leading: Initials(d.name, size: 38),
              title: Text(d.name),
              subtitle: Text(d.available ? 'Available now' : 'Offline'),
              trailing: d.available ? const Pill('Available', Tone.ok) : null,
              onTap: () => Navigator.pop(sheet, d),
            ),
        ]),
      ),
    );
    if (chosen == null || !context.mounted) return;
    final vDoc = await Db.vehicles.doc(chosen.vehicleId).get();
    if (!context.mounted) return;
    await guard(context, () => FareService.accept(t, chosen, Vehicle.from(vDoc)), success: '${chosen.name} assigned. Students notified.');
  }
}
