import 'package:flutter/material.dart';

import '../../models.dart';
import '../../services/db.dart';
import '../../services/fare_service.dart';
import '../../theme.dart';
import '../session.dart';

class TopUpScreen extends StatefulWidget {
  const TopUpScreen({super.key});
  @override
  State<TopUpScreen> createState() => _TopUpScreenState();
}

class _TopUpScreenState extends State<TopUpScreen> {
  double _amount = 20;
  String _method = 'Online banking';
  final _custom = TextEditingController();
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final user = Session.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Top up')),
      body: StreamBuilder<Wallet>(
        stream: Db.wallet(user.id),
        builder: (context, s) {
          final w = s.data ?? Wallet(0, 0);
          return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
            const Note('Prototype: top-ups are simulated credits. No real money is charged or held.', tone: Tone.warn),
            const SizedBox(height: 16),
            AppCard(
              padding: const EdgeInsets.all(18),
              child: Column(children: [
                const Text('Amount to add', style: TextStyle(fontSize: 13, color: C.muted)),
                const SizedBox(height: 6),
                Text(rm(_amount), style: display(44)),
                const SizedBox(height: 4),
                Text('That’s about ${(_amount / 6).floor()} trips at RM6', style: const TextStyle(fontSize: 13, color: C.muted)),
              ]),
            ),
            const SizedBox(height: 16),
            Row(children: [
              for (final a in [10.0, 20.0, 50.0, 100.0]) ...[
                Expanded(
                  child: ChoiceChip(
                    showCheckmark: false,
                    label: SizedBox(width: double.infinity, child: Text('RM${a.toInt()}', textAlign: TextAlign.center)),
                    selected: _amount == a && _custom.text.isEmpty,
                    onSelected: (_) => setState(() {
                      _custom.clear();
                      _amount = a;
                    }),
                  ),
                ),
                if (a != 100) const SizedBox(width: 8),
              ],
            ]),
            const SizedBox(height: 16),
            TextField(
              controller: _custom,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Or enter an amount (RM6 – RM200)', prefixText: 'RM '),
              onChanged: (v) => setState(() => _amount = double.tryParse(v) ?? 0),
            ),
            const SizedBox(height: 16),
            const Text('Payment method (simulated)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: C.label)),
            const SizedBox(height: 8),
            RadioGroup<String>(
              groupValue: _method,
              onChanged: (v) => setState(() => _method = v!),
              child: Column(children: [
                for (final m in ['Online banking', 'E-wallet'])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      borderColor: _method == m ? C.navy : C.border,
                      child: RadioListTile<String>(value: m, title: Text(m, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('Test flow, auto-approved')),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            KeyValue('New balance', rm(w.available + _amount), bold: true),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      final ok = await guard(context, () => FareService.topUp(user.id, _amount), success: '${rm(_amount)} added via $_method (simulated).');
                      if (!context.mounted) return;
                      setState(() => _busy = false);
                      if (ok) Navigator.pop(context);
                    },
              child: Text('Add ${rm(_amount)}'),
            ),
          ]);
        },
      ),
    );
  }
}
