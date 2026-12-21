import 'package:flutter/material.dart';

import '../../services/account_service.dart';
import '../../theme.dart';
import 'register.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false, _hide = true;

  Future<void> _signIn() async {
    setState(() => _busy = true);
    await guard(context, () => AccountService.signIn(_email.text, _password.text));
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _forgot() async {
    if (_email.text.trim().isEmpty) return toast(context, 'Enter your email first.', error: true);
    if (!_email.text.contains('@')) {
      return toast(context, 'Username logins have no email. Ask an admin to reset your password.', error: true);
    }
    await guard(context, () => AccountService.resetPassword(_email.text), success: 'Password reset email sent.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.navy,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(28, 32, 28, 24),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(color: C.amber, borderRadius: BorderRadius.circular(16)),
                        child: const Icon(Icons.directions_car_outlined, color: C.navy, size: 30),
                      ),
                      const SizedBox(height: 16),
                      Text('Smart Car\nFeeder Shuttle', style: display(32, color: Colors.white, weight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      const Text('Shared rides between UniKL hostels and the LRT. RM6 a seat.',
                          style: TextStyle(fontSize: 15, height: 1.5, color: C.onNavyMuted)),
                    ]),
                  ),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(28, 28, 28, 28),
                      decoration: const BoxDecoration(color: C.ground, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
                      child: AutofillGroup(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Text('Sign in', style: display(22)),
                          const SizedBox(height: 4),
                          const Text('Students, drivers and staff all sign in here.', style: TextStyle(fontSize: 13, color: C.muted)),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email, AutofillHints.username],
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(labelText: 'Email or username', hintText: 'Students and drivers: your email'),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _password,
                            obscureText: _hide,
                            autofillHints: const [AutofillHints.password],
                            onSubmitted: (_) => _signIn(),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              suffixIcon: IconButton(
                                tooltip: _hide ? 'Show password' : 'Hide password',
                                icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                                onPressed: () => setState(() => _hide = !_hide),
                              ),
                            ),
                          ),
                          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _forgot, child: const Text('Forgot password?'))),
                          FilledButton(
                            onPressed: _busy ? null : _signIn,
                            child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Sign in'),
                          ),
                          const Spacer(),
                          const SizedBox(height: 24),
                          const Text('New here?', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 10),
                          _JoinOption(
                            icon: Icons.school_outlined,
                            title: 'I’m a UniKL student',
                            subtitle: 'Register with your @s.unikl.edu.my email',
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
                          ),
                          const SizedBox(height: 8),
                          _JoinOption(
                            icon: Icons.directions_car_outlined,
                            title: 'I want to drive',
                            subtitle: 'Apply with any email and your car details',
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen(asDriver: true))),
                          ),
                          const SizedBox(height: 12),
                          const Text('Facilities Management staff: your account is created by an existing admin.',
                              textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: C.muted, height: 1.5)),
                        ]),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _JoinOption extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  const _JoinOption({required this.icon, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: C.infoBg, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: C.navy, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              Text(subtitle, style: const TextStyle(fontSize: 12, color: C.muted)),
            ]),
          ),
          const Icon(Icons.chevron_right, color: C.muted),
        ]),
      );
}
