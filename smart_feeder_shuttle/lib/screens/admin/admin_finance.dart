import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config.dart';
import '../../models.dart';
import '../../services/db.dart';
import '../../services/fare_service.dart';
import '../../theme.dart';
import 'admin_transactions.dart';

/// Trips per day against the break-even target, the month's P&L (proposal §4)
/// and driver settlements.
class AdminFinanceScreen extends StatelessWidget {
  const AdminFinanceScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text('Finance', style: display(22)),
          actions: [
            TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminTransactionsScreen())),
              child: const Text('Transactions'),
            ),
          ],
        ),
        body: StreamBuilder<List<Payout>>(
          stream: Db.allPayouts(),
          builder: (context, s) {
            final all = s.data ?? [];
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final days = [for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))];
            int tripsOn(DateTime d) => all.where((p) => DateUtils.isSameDay(p.createdAt, d)).length;

            final month = all.where((p) => p.createdAt.year == now.year && p.createdAt.month == now.month).toList();
            final gross = month.fold<double>(0, (a, p) => a + p.gross);
            final driverShare = month.fold<double>(0, (a, p) => a + p.driverShare);
            final commission = gross - driverShare;
            final processing = gross * AppConfig.processingPct / 100;
            final overhead = AppConfig.monthlyOverhead;
            final net = commission - processing - overhead;
            final pending = all.where((p) => p.status != 'settled').toList();

            return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('Completed trips per day · last 7 days', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  const Text('Dashed line: ${AppConfig.dailyTripTarget} trips/day, the proposal’s base case', style: TextStyle(fontSize: 12, color: C.muted)),
                  const SizedBox(height: 14),
                  _Bars(days: days, values: days.map(tripsOn).toList(), target: AppConfig.dailyTripTarget),
                ]),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('${DateFormat('MMMM').format(now)} so far', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  KeyValue('Fares collected (${month.length} trips)', rm(gross)),
                  KeyValue('Driver share (85%)', '− ${rm(driverShare)}'),
                  KeyValue('Platform commission (15%)', rm(commission), bold: true),
                  KeyValue('Payment processing (${AppConfig.processingPct.toStringAsFixed(0)}%)', '− ${rm(processing)}'),
                  KeyValue('Monthly overhead', '− ${rm(overhead)}'),
                  const Divider(),
                  KeyValue(net >= 0 ? 'Surplus' : 'Deficit', rm(net), bold: true, vColor: net >= 0 ? C.okFg : C.badFg),
                  const SizedBox(height: 8),
                  Note(_baseCase(), icon: Icons.calculate_outlined),
                ]),
              ),
              const SizedBox(height: 16),
              SectionTitle('Driver settlements', trailing: Text('${pending.length} pending', style: const TextStyle(fontSize: 13, color: C.muted))),
              if (all.isEmpty) const EmptyState('No completed trips yet.'),
              for (final p in all.take(40))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text('${DateFormat('d MMM').format(p.createdAt)} · ${p.boardings} pax · driver ${rm(p.driverShare)} · platform ${rm(p.platformShare)}',
                              style: const TextStyle(fontSize: 12, color: C.muted)),
                        ]),
                      ),
                      if (p.status == 'settled')
                        const Pill('Settled', Tone.ok)
                      else
                        TextButton(
                          onPressed: () => guard(context, () => FareService.settlePayout(p), success: 'Marked as settled.'),
                          child: const Text('Settle'),
                        ),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      );

  /// Proposal base case: 10 trips/day × 22 days × 3 students × RM6.
  static String _baseCase() {
    const trips = AppConfig.dailyTripTarget * AppConfig.operatingDaysPerMonth;
    const gross = trips * 3 * 6.0;
    final net = gross * 0.15 - gross * AppConfig.processingPct / 100 - AppConfig.monthlyOverhead;
    return 'Base case: $trips trips a month with 3 students each gives ${rm(gross)} in fares and a ${rm(net)} surplus.';
  }
}

class _Bars extends StatelessWidget {
  final List<DateTime> days;
  final List<int> values;
  final int target;
  const _Bars({required this.days, required this.values, required this.target});

  @override
  Widget build(BuildContext context) {
    const h = 140.0;
    final top = max(target + 2, values.fold<int>(0, max)).toDouble();
    return Semantics(
      label: 'Completed trips per day: ${[for (var i = 0; i < days.length; i++) '${DateFormat('EEE').format(days[i])} ${values[i]}'].join(', ')}',
      child: Column(children: [
        SizedBox(
          height: h,
          child: Stack(children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: h * target / top,
              child: Row(children: [
                Expanded(child: CustomPaint(painter: _Dash(), size: const Size(double.infinity, 2))),
                Text(' $target', style: const TextStyle(fontSize: 11, color: C.muted)),
              ]),
            ),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < days.length; i++)
                Expanded(
                  child: Tooltip(
                    message: '${DateFormat('EEE d MMM').format(days[i])}: ${values[i]} trips',
                    triggerMode: TooltipTriggerMode.tap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        if (i == days.length - 1 || values[i] > 0) Text('${values[i]}', style: const TextStyle(fontSize: 11, color: C.label)),
                        const SizedBox(height: 2),
                        Container(
                          height: max(2.0, (h - 18) * values[i] / top),
                          decoration: const BoxDecoration(color: C.navy, borderRadius: BorderRadius.vertical(top: Radius.circular(4))),
                        ),
                      ]),
                    ),
                  ),
                ),
            ]),
          ]),
        ),
        const Divider(height: 1, color: C.border),
        const SizedBox(height: 4),
        Row(children: [
          for (final d in days)
            Expanded(child: Text(DateFormat('EEE').format(d), textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: C.muted))),
        ]),
      ]),
    );
  }
}

class _Dash extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = C.amber
      ..strokeWidth = 2;
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, 1), Offset(min(x + 4, size.width), 1), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
