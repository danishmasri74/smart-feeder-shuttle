import 'package:flutter/material.dart';

import '../../config.dart';
import '../../models.dart';
import '../../services/fare_service.dart';
import '../../theme.dart';

Future<void> showCancelSheet(BuildContext context, Booking b, Trip? t) {
  final confirmed = t?.status == TripStatus.confirmed;
  final fee = confirmed ? AppConfig.lateCancelFee : 0.0;
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Cancel the ${b.time} trip?', style: display(22)),
          const SizedBox(height: 6),
          Text('${b.route} · ${confirmed ? 'driver assigned' : 'not confirmed yet'}', style: const TextStyle(color: C.muted)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: C.ground, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              KeyValue('Held for this seat', rm(b.fare)),
              KeyValue('Cancellation fee', rm(fee)),
              const Divider(),
              KeyValue('Back to your wallet', rm(b.fare - fee), bold: true, vColor: C.okFg),
            ]),
          ),
          const SizedBox(height: 14),
          _rule(C.okFg, 'Free', ' until the ${t == null ? '' : hm(t.cutoffAt)} cutoff.'),
          _rule(C.warnFg, 'After the driver accepts:', ' late-cancellation fee of ${rm(AppConfig.lateCancelFee)}. Policy still to be confirmed.'),
          _rule(C.badFg, 'No-show:', ' not scanned before departure. Every fee or refund is logged for audit.'),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(sheet), child: const Text('Keep booking'))),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: C.badFg, minimumSize: const Size.fromHeight(48)),
                onPressed: () async {
                  final ok = await guard(sheet, () => FareService.cancel(b), success: 'Booking cancelled. ${rm(b.fare - fee)} released.');
                  if (ok && sheet.mounted) Navigator.pop(sheet);
                },
                child: const Text('Cancel seat'),
              ),
            ),
          ]),
        ]),
      ),
    ),
  );
}

Widget _rule(Color dot, String strong, String rest) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 8, height: 8, margin: const EdgeInsets.only(top: 6, right: 10), decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
        Expanded(
          child: Text.rich(TextSpan(style: const TextStyle(fontSize: 13, height: 1.5, color: C.label), children: [
            TextSpan(text: strong, style: const TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: rest),
          ])),
        ),
      ]),
    );
