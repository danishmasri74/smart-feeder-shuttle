import 'package:flutter/material.dart';

import '../../models.dart';
import '../../services/account_service.dart';
import '../../services/db.dart';
import '../../theme.dart';
import '../session.dart';

/// Problem and safety reports for students and drivers. "Wrong charge" and
/// "Driver no-show" reports linked to a booking become refund requests for admins.
class ReportIssueScreen extends StatefulWidget {
  const ReportIssueScreen({super.key});
  @override
  State<ReportIssueScreen> createState() => _ReportIssueScreenState();
}

class _ReportIssueScreenState extends State<ReportIssueScreen> {
  static const categories = ['Safety', 'Driver behaviour', 'Vehicle', 'Wrong charge', 'Driver no-show', 'Other'];
  String _category = 'Safety';
  String? _bookingId;
  final _desc = TextEditingController();
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final user = Session.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Report an issue')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
        Material(
          color: C.badFg,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => showDialog(
              context: context,
              builder: (d) => AlertDialog(
                title: const Text('Call 999'),
                content: const Text('If you are in danger, call 999 now. Then tell campus security which trip and car you were in.'),
                actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))],
              ),
            ),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Row(children: [
                Icon(Icons.phone_in_talk_outlined, color: Colors.white, size: 26),
                SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('In danger now? Call 999', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                    Text('Then report it here so Facilities Management can follow up', style: TextStyle(color: C.badBg, fontSize: 12)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (user.role == Role.student)
          StreamBuilder<List<Booking>>(
            stream: Db.studentBookings(user.id),
            builder: (context, s) {
              final list = (s.data ?? []).reversed.take(10).toList();
              return DropdownButtonFormField<String?>(
                initialValue: _bookingId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Which trip?'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Not about a specific trip')),
                  for (final b in list) DropdownMenuItem(value: b.id, child: Text('${dayLabel(b.departureAt)} ${b.time} · ${b.route}', overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _bookingId = v),
              );
            },
          ),
        const SizedBox(height: 16),
        const Text('What happened?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: C.label)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final c in categories) ChoiceChip(label: Text(c), selected: _category == c, onSelected: (_) => setState(() => _category = c)),
        ]),
        const SizedBox(height: 16),
        TextField(controller: _desc, maxLines: 4, decoration: const InputDecoration(labelText: 'Tell us more', hintText: 'What happened, and when?', alignLabelWithHint: true)),
        const SizedBox(height: 12),
        const Text('Facilities Management reviews every report. Safety reports are escalated by the documented response policy.',
            style: TextStyle(fontSize: 12, color: C.muted, height: 1.5)),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  Booking? booking;
                  if (_bookingId != null) {
                    final d = await Db.bookings.doc(_bookingId).get();
                    if (d.exists) booking = Booking.from(d);
                  }
                  if (!context.mounted) return;
                  final ok = await guard(context,
                      () => AccountService.reportIncident(reporter: user, category: _category, description: _desc.text, booking: booking),
                      success: 'Report sent. We’ll get back to you.');
                  if (!context.mounted) return;
                  setState(() => _busy = false);
                  if (ok) Navigator.pop(context);
                },
          child: const Text('Submit report'),
        ),
      ]),
    );
  }
}
