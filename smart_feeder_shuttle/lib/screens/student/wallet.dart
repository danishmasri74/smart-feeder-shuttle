import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models.dart';
import '../../services/db.dart';
import '../../services/fare_service.dart';
import '../../theme.dart';
import '../session.dart';
import 'top_up.dart';

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  static (String, Tone, String) txnStyle(String type) => switch (type) {
        TxnType.hold => ('H', Tone.info, ''),
        TxnType.fare => ('F', Tone.bad, '− '),
        TxnType.fee => ('!', Tone.bad, '− '),
        TxnType.release => ('R', Tone.ok, ''),
        TxnType.refund => ('↺', Tone.ok, '+ '),
        TxnType.topup => ('+', Tone.ok, '+ '),
        _ => ('·', Tone.neutral, ''),
      };

  @override
  Widget build(BuildContext context) {
    final user = Session.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('Wallet', style: display(22)), automaticallyImplyLeading: false),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
        StreamBuilder<Wallet>(
          stream: Db.wallet(user.id),
          builder: (context, s) {
            final w = s.data ?? Wallet(0, 0);
            return Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: C.navy, borderRadius: BorderRadius.circular(20)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Available credit', style: TextStyle(fontSize: 13, color: C.onNavyMuted)),
                const SizedBox(height: 4),
                Text(rm(w.available), style: display(38, color: Colors.white)),
                const SizedBox(height: 12),
                Text.rich(TextSpan(style: const TextStyle(fontSize: 13, color: C.onNavyMuted), children: [
                  const TextSpan(text: 'Held for bookings: '),
                  TextSpan(text: rm(w.reserved), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                ])),
                const SizedBox(height: 14),
                Row(children: [
                  for (final amt in [10, 20, 50]) ...[
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: C.amber,
                          foregroundColor: C.ink,
                          minimumSize: const Size.fromHeight(44),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                        onPressed: () => guard(context, () => FareService.topUp(user.id, amt.toDouble()), success: '${rm(amt)} added (simulated).'),
                        child: FittedBox(child: Text('+ RM$amt', maxLines: 1, softWrap: false)),
                      ),
                    ),
                    if (amt != 50) const SizedBox(width: 8),
                  ],
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  const Expanded(child: Text('Simulated credits. No real money is held.', style: TextStyle(fontSize: 12, color: C.onNavyMuted))),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: C.amber),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopUpScreen())),
                    child: const Text('Other amount ›', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ]),
              ]),
            );
          },
        ),
        const SizedBox(height: 20),
        const SectionTitle('Transactions'),
        StreamBuilder<List<Txn>>(
          stream: Db.userTxns(user.id),
          builder: (context, s) {
            final txns = s.data ?? [];
            if (txns.isEmpty) return const EmptyState('No transactions yet.');
            return Column(children: [
              for (final t in txns.take(50))
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE3E8EE)))),
                  child: Row(children: [
                    Builder(builder: (_) {
                      final (mark, tone, _) = txnStyle(t.type);
                      return Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(12)),
                        child: Text(mark, style: TextStyle(fontWeight: FontWeight.w700, color: tone.fg)),
                      );
                    }),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t.note, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        Text(DateFormat('d MMM, HH:mm').format(t.createdAt), style: const TextStyle(fontSize: 12, color: C.muted)),
                      ]),
                    ),
                    Text('${txnStyle(t.type).$3}${rm(t.amount)}', style: TextStyle(fontWeight: FontWeight.w700, color: txnStyle(t.type).$2.fg)),
                  ]),
                ),
            ]);
          },
        ),
      ]),
    );
  }
}
