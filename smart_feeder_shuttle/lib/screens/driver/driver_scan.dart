import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../models.dart';
import '../../services/fare_service.dart';
import '../../theme.dart';
import '../session.dart';

/// Camera QR scanner. Each detected code is validated by [FareService.scan];
/// the result sheet shows accepted, already boarded, or why it was refused.
class DriverScanScreen extends StatefulWidget {
  final Trip trip;
  const DriverScanScreen({super.key, required this.trip});
  @override
  State<DriverScanScreen> createState() => _DriverScanScreenState();
}

class _DriverScanScreenState extends State<DriverScanScreen> {
  final _controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates, formats: const [BarcodeFormat.qrCode]);
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handle(String payload) async {
    if (_busy) return;
    setState(() => _busy = true);
    final driver = Session.of(context);
    ScanResult result;
    try {
      result = await FareService.scan(trip: widget.trip, payload: payload, driverId: driver.id);
    } catch (e) {
      result = ScanResult(ScanKind.invalid, 'Could not check this pass: $e');
    }
    if (!mounted) return;
    await showModalBottomSheet(context: context, backgroundColor: Colors.white, showDragHandle: true, builder: (_) => _ResultSheet(result));
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _manual() async {
    final c = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Enter pass code'),
        content: TextField(controller: c, decoration: const InputDecoration(hintText: 'FSQR|…')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Check')),
        ],
      ),
    );
    if (v != null && v.isNotEmpty) await _handle(v);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('Scan · ${widget.trip.time}', style: display(20, color: Colors.white)),
        actions: [
          IconButton(tooltip: 'Torch', onPressed: () => _controller.toggleTorch(), icon: const Icon(Icons.flashlight_on_outlined)),
          IconButton(tooltip: 'Type code instead', onPressed: _manual, icon: const Icon(Icons.keyboard_outlined)),
        ],
      ),
      body: Stack(fit: StackFit.expand, children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            final raw = capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;
            if (raw != null) _handle(raw);
          },
          errorBuilder: (context, error) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Camera unavailable (${error.errorCode.name}). Tap the keyboard icon to type the code.',
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
            ),
          ),
        ),
        IgnorePointer(
          child: Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(border: Border.all(color: C.amber, width: 3), borderRadius: BorderRadius.circular(24)),
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 32,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(14)),
            child: Text(
              _busy ? 'Checking pass…' : 'Point at the student’s QR pass. Each code works once and only for this trip.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ),
        ),
      ]),
    );
  }
}

class _ResultSheet extends StatelessWidget {
  final ScanResult r;
  const _ResultSheet(this.r);
  @override
  Widget build(BuildContext context) {
    final ok = r.kind == ScanKind.accepted;
    final (title, tone, icon) = switch (r.kind) {
      ScanKind.accepted => ('Boarding approved', Tone.ok, Icons.check_circle),
      ScanKind.duplicate => ('Already boarded', Tone.warn, Icons.replay),
      ScanKind.expired => ('Code expired', Tone.bad, Icons.timer_off_outlined),
      ScanKind.wrongTrip => ('Wrong trip', Tone.bad, Icons.alt_route),
      ScanKind.full => ('Car is full', Tone.bad, Icons.event_seat_outlined),
      ScanKind.invalid => ('Not accepted', Tone.bad, Icons.block),
    };
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              Icon(icon, color: tone.fg, size: 40),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: display(22, color: tone.fg)),
                  const SizedBox(height: 2),
                  Text(r.message, style: TextStyle(color: tone.fg, fontSize: 14)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          if (r.studentName != null) KeyValue('Student', r.studentName!),
          if (r.seatNo != null) KeyValue('Seat', '${r.seatNo}'),
          if (r.at != null) KeyValue('Scanned', DateFormat('HH:mm:ss').format(r.at!)),
          if (r.txnId != null) KeyValue('Transaction', r.txnId!),
          if (!ok && r.kind != ScanKind.duplicate) ...[
            const SizedBox(height: 8),
            const Note('No fare was charged. The attempt is logged for audit.', tone: Tone.info),
          ],
          const SizedBox(height: 16),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Scan next')),
        ]),
      ),
    );
  }
}
