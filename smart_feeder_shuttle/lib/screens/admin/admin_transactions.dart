import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models.dart';
import '../../services/db.dart';
import '../../services/fare_service.dart';
import '../../theme.dart';
import '../student/wallet.dart';

/// The audit log of every wallet movement, plus open reports and refund requests.
class AdminTransactionsScreen extends StatelessWidget {
  final int initialTab;
  const AdminTransactionsScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        initialIndex: initialTab,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Transactions & reports'),
            bottom: const TabBar(tabs: [Tab(text: 'Ledger'), Tab(text: 'Reports & refunds')]),
          ),
          body: const TabBarView(children: [_Ledger(), _Reports()]),
        ),
      );
}

class _Ledger extends StatefulWidget {
  const _Ledger();
  @override
  State<_Ledger> createState() => _LedgerState();
}

class _LedgerState extends State<_Ledger> {
  String? _type;
  @override
  Widget build(BuildContext context) => StreamBuilder<List<Txn>>(
        stream: Db.recentTxns(limit: 150),
        builder: (context, s) {
          final list = (s.data ?? []).where((t) => _type == null || t.type == _type).toList();
          return ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final (v, l) in [(null, 'All'), (TxnType.fare, 'Fares'), (TxnType.hold, 'Holds'), (TxnType.release, 'Releases'), (TxnType.topup, 'Top-ups'), (TxnType.refund, 'Refunds')])
                  Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(l), selected: _type == v, onSelected: (_) => setState(() => _type = v))),
              ]),
            ),
            const SizedBox(height: 12),
            if (s.hasData && list.isEmpty) const EmptyState('No transactions.'),
            for (final t in list)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE3E8EE)))),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.note, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      Text('${DateFormat('d MMM HH:mm:ss').format(t.createdAt)} · ${t.id}', style: const TextStyle(fontSize: 11, color: C.muted), overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Text('${WalletScreen.txnStyle(t.type).$3}${rm(t.amount)}', style: TextStyle(fontWeight: FontWeight.w700, color: WalletScreen.txnStyle(t.type).$2.fg)),
                ]),
              ),
          ]);
        },
      );
}

class _Reports extends StatelessWidget {
  const _Reports();
  @override
  Widget build(BuildContext context) => StreamBuilder<List<Incident>>(
        stream: Db.openIncidents(),
        builder: (context, s) {
          final list = s.data ?? [];
          if (s.hasData && list.isEmpty) return const EmptyState('No open reports.');
          return ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
            for (final i in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  borderColor: i.category == 'Safety' ? C.badFg : C.border,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Pill(i.category, i.category == 'Safety' ? Tone.bad : (i.isRefundRequest ? Tone.warn : Tone.info)),
                      const Spacer(),
                      Text(DateFormat('d MMM HH:mm').format(i.createdAt), style: const TextStyle(fontSize: 12, color: C.muted)),
                    ]),
                    const SizedBox(height: 8),
                    Text(i.reporterName, style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (i.tripLabel != null) Text(i.tripLabel!, style: const TextStyle(fontSize: 13, color: C.muted)),
                    const SizedBox(height: 6),
                    Text(i.description, style: const TextStyle(fontSize: 14, height: 1.45)),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _decline(context, i),
                          child: Text(i.isRefundRequest ? 'Decline' : 'Mark resolved'),
                        ),
                      ),
                      if (i.isRefundRequest && i.bookingId != null) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                            onPressed: () => guard(context, () => FareService.approveRefund(i), success: 'Refund posted to the student’s wallet.'),
                            child: const Text('Approve refund'),
                          ),
                        ),
                      ],
                    ]),
                  ]),
                ),
              ),
          ]);
        },
      );

  Future<void> _decline(BuildContext context, Incident i) async {
    final c = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(i.isRefundRequest ? 'Decline refund' : 'Resolve report'),
        content: TextField(controller: c, maxLines: 3, decoration: const InputDecoration(hintText: 'Message to the reporter (optional)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Send')),
        ],
      ),
    );
    if (note != null && context.mounted) await guard(context, () => FareService.declineIncident(i, note), success: 'Report closed.');
  }
}
