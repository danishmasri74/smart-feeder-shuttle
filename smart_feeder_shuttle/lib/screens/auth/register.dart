import 'package:flutter/material.dart';

import '../../config.dart';
import '../../services/account_service.dart';
import '../../theme.dart';

class RegisterScreen extends StatefulWidget {
  final bool asDriver;
  const RegisterScreen({super.key, this.asDriver = false});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _sid = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _car = TextEditingController();
  final _plate = TextEditingController();
  int _seats = 4;
  bool _agree = false, _busy = false;

  Future<void> _submit() async {
    if (!_agree) return toast(context, 'Please accept the policy to continue.', error: true);
    if (_name.text.trim().isEmpty) return toast(context, 'Enter your full name.', error: true);
    setState(() => _busy = true);
    final ok = await guard(context, () async {
      if (widget.asDriver) {
        await AccountService.registerDriver(
            name: _name.text, email: _email.text, phone: _phone.text, password: _password.text, carModel: _car.text, plate: _plate.text, seats: _seats);
      } else {
        await AccountService.registerStudent(name: _name.text, studentId: _sid.text, email: _email.text, password: _password.text);
      }
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Widget _field(String label, TextEditingController c, {String? hint, TextInputType? type, bool obscure = false, List<String>? autofill}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: c,
          keyboardType: type,
          obscureText: obscure,
          autofillHints: autofill,
          decoration: InputDecoration(labelText: label, hintText: hint),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final driver = widget.asDriver;
    return Scaffold(
      appBar: AppBar(title: Text(driver ? 'Apply to drive' : 'Create student account')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
          Text(
            driver
                ? 'Drivers come from an approved fleet partner. Facilities Management checks your documents before you get trips.'
                : 'Only UniKL students can book seats. Use your @${AppConfig.studentEmailDomain} email.',
            style: const TextStyle(fontSize: 13, color: C.muted, height: 1.5),
          ),
          const SizedBox(height: 16),
          _field(driver ? 'Full name (as on licence)' : 'Full name (as on student card)', _name, autofill: [AutofillHints.name]),
          if (!driver) _field('Student ID', _sid, type: TextInputType.number),
          _field(driver ? 'Email' : 'UniKL student email', _email,
              hint: driver ? null : 'name@${AppConfig.studentEmailDomain}', type: TextInputType.emailAddress, autofill: [AutofillHints.email]),
          if (driver) _field('Phone', _phone, type: TextInputType.phone, autofill: [AutofillHints.telephoneNumber]),
          _field('Password', _password, hint: 'At least 8 characters', obscure: true, autofill: [AutofillHints.newPassword]),
          if (driver) ...[
            const CapsLabel('Your car'),
            _field('Make and model', _car, hint: 'e.g. Perodua Bezza'),
            _field('Plate number', _plate, hint: 'e.g. VKL 4821'),
            Row(children: [
              const Expanded(child: Text('Passenger seats', style: TextStyle(fontWeight: FontWeight.w600, color: C.label))),
              SegmentedButton<int>(
                segments: const [ButtonSegment(value: 3, label: Text('3')), ButtonSegment(value: 4, label: Text('4'))],
                selected: {_seats},
                onSelectionChanged: (s) => setState(() => _seats = s.first),
              ),
            ]),
            const SizedBox(height: 14),
          ],
          CheckboxListTile(
            value: _agree,
            onChanged: (v) => setState(() => _agree = v ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(driver ? 'I agree to the 85% / 15% fare settlement terms.' : 'I agree to the fare, cancellation and no-show policy.',
                style: const TextStyle(fontSize: 13)),
          ),
          const SizedBox(height: 8),
          Note(
            driver
                ? 'After you apply, an admin reviews your licence, EVP permit, insurance and road tax.'
                : 'We email a verification link to your UniKL address.',
            icon: driver ? Icons.verified_user_outlined : Icons.mail_outline,
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _busy ? null : _submit, child: Text(driver ? 'Submit application' : 'Create account')),
        ]),
      ),
    );
  }
}
