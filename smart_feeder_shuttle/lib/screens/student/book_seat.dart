import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models.dart';
import '../../services/account_service.dart';
import '../../services/db.dart';
import '../../services/fare_service.dart';
import '../../theme.dart';
import '../session.dart';
import 'student_shell.dart';
import 'top_up.dart';

class BookSeatScreen extends StatefulWidget {
  final RouteInfo route;
  final DateTime departure;
  const BookSeatScreen({super.key, required this.route, required this.departure});
  @override
  State<BookSeatScreen> createState() => _BookSeatScreenState();
}

class _BookSeatScreenState extends State<BookSeatScreen> {
  bool _busy = false;
  bool _held = false; // seat is ours now; don't count it as someone else's while we navigate away

  Future<void> _hold() async {
    final user = Session.of(context);
    if (!AccountService.emailVerifiedOk) {
      return toast(context, 'Verify your UniKL email first. Check your inbox for the link.', error: true);
    }
    setState(() => _busy = true);
    try {
      await FareService.holdSeat(route: widget.route, departure: widget.departure, student: user);
      _held = true;
      if (!mounted) return;
      toast(context, 'Seat held. ${rm(widget.route.fare)} is reserved, not charged.');
      StudentShell.of(context)?.go(StudentShellState.trips);
    } on InsufficientCredit {
      if (mounted) toast(context, 'Not enough credit. Top up to book.', error: true);
    } on AppError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (e) {
      if (mounted) toast(context, 'Could not hold the seat: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.route;
    final user = Session.of(context);
    final tripId = Db.tripId(r.id, widget.departure);
    final cutoff = widget.departure.subtract(Duration(minutes: r.cutoffMinutes));
    return Scaffold(
      appBar: AppBar(title: const Text('Book a seat')),
      body: StreamBuilder<Trip?>(
        stream: Db.trip(tripId),
        builder: (context, tSnap) => StreamBuilder<Wallet>(
          stream: Db.wallet(user.id),
          builder: (context, wSnap) {
            final trip = tSnap.data;
            final wallet = wSnap.data;
            final booked = (trip?.booked ?? 0) - (_held ? 1 : 0);
            final cap = trip?.capacity ?? r.maxSeats;
            final fare = trip?.fare ?? r.fare;
            final afterYou = booked + 1;
            final confirmed = trip?.status == TripStatus.confirmed;
            final lowCredit = wallet != null && wallet.available < fare;
            final need = r.minPassengers - afterYou;
            final badge = confirmed
                ? 'Driver assigned'
                : (need > 0 ? 'You make it $afterYou of ${r.minPassengers}' : 'Minimum reached');
            return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${dayLabel(widget.departure)} · ${DateFormat('EEE d MMM').format(widget.departure)}', style: const TextStyle(fontSize: 13, color: C.muted)),
                        const SizedBox(height: 4),
                        Text(hm(widget.departure), style: display(34)),
                      ]),
                    ),
                    Pill(badge, confirmed || need <= 0 ? Tone.ok : Tone.warn),
                  ]),
                  const SizedBox(height: 12),
                  Text.rich(TextSpan(style: const TextStyle(fontSize: 14), children: [
                    const TextSpan(text: 'From  ', style: TextStyle(color: C.muted)),
                    TextSpan(text: r.origin, style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: ' · ${r.pickup}'),
                  ])),
                  const SizedBox(height: 6),
                  Text.rich(TextSpan(style: const TextStyle(fontSize: 14), children: [
                    const TextSpan(text: 'To  ', style: TextStyle(color: C.muted)),
                    TextSpan(text: r.destination, style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: ' · ${r.dropoff}'),
                  ])),
                  const Divider(height: 28),
                  Text('Passenger seats ($cap)', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: C.label)),
                  const SizedBox(height: 8),
                  Row(children: [
                    for (var i = 0; i < cap; i++)
                      Expanded(
                        child: Container(
                          height: 44,
                          margin: EdgeInsets.only(right: i == cap - 1 ? 0 : 8),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: i < booked ? C.border : (i == booked ? C.navy : Colors.transparent),
                            borderRadius: BorderRadius.circular(12),
                            border: i > booked ? Border.all(color: const Color(0xFF9AA8B6), width: 1.5) : null,
                          ),
                          child: Text(i < booked ? 'Booked' : (i == booked ? 'You' : 'Free'),
                              style: TextStyle(fontSize: 12, fontWeight: i == booked ? FontWeight.w700 : FontWeight.w400, color: i == booked ? Colors.white : C.label)),
                        ),
                      ),
                  ]),
                ]),
              ),
              const SizedBox(height: 12),
              if (lowCredit) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: C.badBg, borderRadius: BorderRadius.circular(18)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Row(children: [
                      Icon(Icons.error_outline, color: C.badFg),
                      SizedBox(width: 8),
                      Text('Not enough credit', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.badFg)),
                    ]),
                    const SizedBox(height: 8),
                    Text('This seat needs ${rm(fare)} held, but you have ${rm(wallet.available)} available. Top up at least ${rm(fare - wallet.available)} to book. Your seat isn’t held yet.',
                        style: const TextStyle(fontSize: 14, height: 1.5, color: Color(0xFF7A2A0E))),
                  ]),
                ),
                const SizedBox(height: 12),
              ],
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Column(children: [
                  KeyValue('Fare · 1 seat', rm(fare)),
                  KeyValue('Available credit', rm(wallet?.available ?? 0)),
                  const Divider(),
                  lowCredit
                      ? KeyValue('Short by', rm(fare - wallet.available), bold: true, vColor: C.badFg)
                      : KeyValue('Available after hold', rm((wallet?.available ?? 0) - fare), bold: true),
                ]),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('What happens next', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  for (final (i, text) in [
                    '${rm(fare)} is held from your wallet, not charged',
                    confirmed ? 'Driver already assigned to this trip' : (need > 0 ? '$need more student${need == 1 ? '' : 's'} book (minimum ${r.minPassengers})' : 'Minimum of ${students(r.minPassengers)} reached'),
                    'A driver accepts, and your QR pass is ready',
                    'Driver scans your QR, and ${rm(fare)} is charged',
                  ].indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: i == 0 ? C.navy : C.infoBg, shape: BoxShape.circle),
                          child: Text('${i + 1}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: i == 0 ? Colors.white : C.navy)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Text(text, style: const TextStyle(fontSize: 13, color: C.label, height: 1.4))),
                      ]),
                    ),
                  if (!confirmed)
                    Text('Not confirmed by ${hm(cutoff)}? Your ${rm(fare)} is released automatically.', style: const TextStyle(fontSize: 12, color: C.muted)),
                ]),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy || lowCredit || wallet == null ? null : _hold,
                child: Text('Hold seat · ${rm(fare)}'),
              ),
              if (lowCredit) ...[
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopUpScreen())),
                  child: const Text('Top up wallet'),
                ),
              ],
            ]);
          },
        ),
      ),
    );
  }
}
