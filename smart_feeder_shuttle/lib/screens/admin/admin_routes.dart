import 'package:flutter/material.dart';

import '../../models.dart';
import '../../services/account_service.dart';
import '../../services/db.dart';
import '../../theme.dart';

class AdminRoutesScreen extends StatelessWidget {
  const AdminRoutesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(automaticallyImplyLeading: false, title: Text('Routes & rules', style: display(22))),
        body: StreamBuilder<List<RouteInfo>>(
          stream: Db.allRoutes(),
          builder: (context, s) {
            final routes = s.data ?? [];
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            if (routes.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const EmptyState('No routes yet. Create the pilot route (Jalan Tandok ↔ Bangsar LRT) and the Pantai Endah ↔ Kerinchi expansion route.'),
                  FilledButton(
                    onPressed: () => guard(context, AccountService.seedRoutes, success: 'Routes created.'),
                    child: const Text('Create routes from proposal'),
                  ),
                ]),
              );
            }
            return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
              for (final r in routes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Expanded(child: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                        Switch(
                          value: r.active,
                          onChanged: (v) => guard(context, () => AccountService.updateRoute(r, {'active': v}), success: v ? 'Route live.' : 'Route paused.'),
                        ),
                      ]),
                      Text('${r.pickup} → ${r.dropoff}', style: const TextStyle(fontSize: 13, color: C.muted)),
                      const SizedBox(height: 10),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        Pill(rm(r.fare), Tone.info),
                        Pill('Min ${r.minPassengers} · max ${r.maxSeats}', Tone.info),
                        Pill('Cutoff ${r.cutoffMinutes} min', Tone.info),
                        Pill('${r.commissionPct.toStringAsFixed(0)}% platform', Tone.info),
                        Pill('QR ${r.qrSeconds}s', Tone.info),
                      ]),
                      const SizedBox(height: 10),
                      Text('Departures: ${r.departureTimes.join(', ')}', style: const TextStyle(fontSize: 13)),
                      const SizedBox(height: 10),
                      OutlinedButton(onPressed: () => _edit(context, r), child: const Text('Edit rules')),
                    ]),
                  ),
                ),
              const Note('Rule changes apply to new trips. Trips already booked keep the fare and seats they started with.', icon: Icons.info_outline),
            ]);
          },
        ),
      );

  Future<void> _edit(BuildContext context, RouteInfo r) async {
    final fare = TextEditingController(text: r.fare.toStringAsFixed(2));
    final minP = TextEditingController(text: '${r.minPassengers}');
    final maxS = TextEditingController(text: '${r.maxSeats}');
    final cutoff = TextEditingController(text: '${r.cutoffMinutes}');
    final comm = TextEditingController(text: r.commissionPct.toStringAsFixed(0));
    final times = TextEditingController(text: r.departureTimes.join(', '));
    Widget f(String l, TextEditingController c, {TextInputType t = TextInputType.number}) =>
        Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(controller: c, keyboardType: t, decoration: InputDecoration(labelText: l)));
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (sheet) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(sheet).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Edit ${r.shortLabel}', style: display(20)),
            const SizedBox(height: 12),
            f('Fare per seat (RM)', fare, t: const TextInputType.numberWithOptions(decimal: true)),
            Row(children: [Expanded(child: f('Min students', minP)), const SizedBox(width: 10), Expanded(child: f('Max seats', maxS))]),
            Row(children: [Expanded(child: f('Cutoff (minutes)', cutoff)), const SizedBox(width: 10), Expanded(child: f('Platform %', comm))]),
            f('Departure times (HH:mm, comma separated)', times, t: TextInputType.text),
            FilledButton(
              onPressed: () async {
                final list = times.text.split(',').map((e) => e.trim()).where((e) => RegExp(r'^\d{2}:\d{2}$').hasMatch(e)).toList()..sort();
                final ok = await guard(
                  sheet,
                  () => AccountService.updateRoute(r, {
                    'fare': double.tryParse(fare.text) ?? r.fare,
                    'minPassengers': int.tryParse(minP.text) ?? r.minPassengers,
                    'maxSeats': int.tryParse(maxS.text) ?? r.maxSeats,
                    'cutoffMinutes': int.tryParse(cutoff.text) ?? r.cutoffMinutes,
                    'commissionPct': double.tryParse(comm.text) ?? r.commissionPct,
                    'departureTimes': list,
                  }),
                  success: 'Route updated.',
                );
                if (ok && sheet.mounted) Navigator.pop(sheet);
              },
              child: const Text('Save rules'),
            ),
          ]),
        ),
      ),
    );
  }
}
