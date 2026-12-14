import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../models.dart';
import '../../services/db.dart';
import '../../services/fare_service.dart';
import '../../theme.dart';
import 'cancel_sheet.dart';

class BoardingPassScreen extends StatefulWidget {
  final String bookingId;
  const BoardingPassScreen({super.key, required this.bookingId});
  @override
  State<BoardingPassScreen> createState() => _BoardingPassScreenState();
}

class _BoardingPassScreenState extends State<BoardingPassScreen> {
  Timer? _tick;
  bool _refreshing = false;
  int _qrSeconds = 60;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// Fetches a new single-use code once the current one runs out.
  void _maybeRefresh(Booking b, Trip? t) {
    if (_refreshing || t == null || b.status != BookingStatus.confirmed) return;
    final exp = b.qrExpiresAt;
    if (exp != null && exp.isAfter(DateTime.now())) return;
    _refreshing = true;
    () async {
      final r = await Db.routes.doc(t.routeId).get();
      _qrSeconds = (r.data()?['qrSeconds'] as num?)?.toInt() ?? 60;
      await FareService.refreshQr(b, _qrSeconds);
    }()
        .whenComplete(() => _refreshing = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.navy,
      appBar: AppBar(backgroundColor: C.navy, foregroundColor: Colors.white, title: Text('Boarding pass', style: display(20, color: Colors.white))),
      body: StreamBuilder<Booking?>(
        stream: Db.booking(widget.bookingId),
        builder: (context, bSnap) {
          final b = bSnap.data;
          if (b == null) return const Center(child: CircularProgressIndicator(color: Colors.white));
          return StreamBuilder<Trip?>(
            stream: Db.trip(b.tripId),
            builder: (context, tSnap) {
              final t = tSnap.data;
              _maybeRefresh(b, t);
              return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Container(
                    color: Colors.white,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      _header(b, t),
                      Padding(padding: const EdgeInsets.fromLTRB(20, 22, 20, 18), child: _body(b)),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Wrap(runSpacing: 12, children: [
                          _info('Pickup', '${t?.origin ?? b.origin}${t != null ? ', ${t.pickup}' : ''}'),
                          _info('Drop-off', b.destination),
                          _info('Driver', t?.driverName ?? 'Not assigned yet'),
                          _info('Car', t?.plate == null ? '—' : '${t!.vehicleModel ?? ''} · ${t.plate}'),
                        ]),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                if (b.status == BookingStatus.confirmed)
                  Text('Boarding from ${hm(b.departureAt.subtract(const Duration(minutes: 5)))}. Turn your screen brightness up.\n${rm(b.fare)} is charged only when the driver scans this.',
                      textAlign: TextAlign.center, style: const TextStyle(color: C.onNavyMuted, fontSize: 13, height: 1.5)),
                const SizedBox(height: 16),
                if (b.isActive)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(backgroundColor: Colors.transparent, foregroundColor: Colors.white, side: const BorderSide(color: Color(0xFF5A7BA3))),
                    onPressed: () => showCancelSheet(context, b, t),
                    child: const Text('Cancel booking'),
                  ),
              ]);
            },
          );
        },
      ),
    );
  }

  Widget _header(Booking b, Trip? t) {
    final (label, tone) = switch (b.status) {
      BookingStatus.confirmed => ('TRIP CONFIRMED', Tone.ok),
      BookingStatus.held => (t?.status == TripStatus.ready ? 'WAITING FOR A DRIVER' : 'WAITING FOR STUDENTS', Tone.warn),
      BookingStatus.boarded => ('BOARDED', Tone.ok),
      _ => (b.status.toUpperCase(), Tone.neutral),
    };
    return Container(
      color: tone.bg,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: tone.fg)),
            const SizedBox(height: 2),
            Text('${dayLabel(b.departureAt)} ${b.time}', style: display(24)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('Seat ${b.seatNo} of ${t?.capacity ?? 4}', style: const TextStyle(fontSize: 13, color: C.label)),
          Text(b.status == BookingStatus.boarded ? '${rm(b.fare)} paid' : '${rm(b.fare)} held', style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      ]),
    );
  }

  Widget _body(Booking b) {
    if (b.status == BookingStatus.confirmed && b.qrToken != null) {
      final left = b.qrExpiresAt == null ? 0 : b.qrExpiresAt!.difference(DateTime.now()).inSeconds.clamp(0, 999);
      return Column(children: [
        Semantics(
          label: 'QR code for this booking',
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(border: Border.all(color: C.border), borderRadius: BorderRadius.circular(14)),
            child: QrImageView(data: FareService.qrPayload(b), size: 210, eyeStyle: const QrEyeStyle(color: C.ink, eyeShape: QrEyeShape.square)),
          ),
        ),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.refresh, size: 16, color: C.label),
          const SizedBox(width: 6),
          Text(left > 0 ? 'Code refreshes in 0:${left.toString().padLeft(2, '0')} · single use' : 'Refreshing code…', style: const TextStyle(fontSize: 13, color: C.label)),
        ]),
      ]);
    }
    final (icon, text) = switch (b.status) {
      BookingStatus.held => (Icons.hourglass_top, 'Your QR pass appears here once enough students book and a driver accepts. Your ${rm(b.fare)} is only held until then.'),
      BookingStatus.boarded => (Icons.check_circle_outline, 'Boarded${b.boardedAt != null ? ' at ${hm(b.boardedAt!)}' : ''}. ${rm(b.fare)} fare paid. Have a good trip!'),
      BookingStatus.cancelled => (Icons.cancel_outlined, 'You cancelled this booking. The held fare went back to your wallet.'),
      BookingStatus.released => (Icons.undo, 'This trip didn’t run. Your ${rm(b.fare)} was released.'),
      BookingStatus.noShow => (Icons.person_off_outlined, 'Marked as no-show. Your hold was released.'),
      _ => (Icons.info_outline, b.status),
    };
    return Column(children: [
      Icon(icon, size: 48, color: C.navy),
      const SizedBox(height: 12),
      Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, height: 1.5, color: C.label)),
    ]);
  }

  Widget _info(String k, String v) => FractionallySizedBox(
        widthFactor: 0.5,
        child: Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k, style: const TextStyle(fontSize: 13, color: C.muted)),
            Text(v, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ]),
        ),
      );
}
