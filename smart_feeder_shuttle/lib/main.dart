import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'models.dart';
import 'screens/admin/admin_shell.dart';
import 'screens/auth/sign_in.dart';
import 'screens/driver/driver_shell.dart';
import 'screens/session.dart';
import 'screens/student/student_shell.dart';
import 'services/account_service.dart';
import 'services/db.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? setupError;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    setupError = e;
  }
  runApp(setupError == null ? const FeederApp() : SetupNeededApp(error: setupError));
}

/// One app for every role: the signed-in account's role picks the screens.
class FeederApp extends StatelessWidget {
  const FeederApp({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnap) {
        final authUser = authSnap.data;
        if (authSnap.connectionState == ConnectionState.waiting) return _app(const _Loading());
        if (authUser == null) return _app(const SignInScreen());
        return StreamBuilder<AppUser?>(
          stream: Db.user(authUser.uid),
          builder: (context, userSnap) {
            final user = userSnap.data;
            if (user == null) {
              return _app(_Loading(showSignOut: userSnap.connectionState == ConnectionState.active));
            }
            final home = switch (user.role) {
              Role.student => const StudentShell(),
              Role.driver => const DriverShell(),
              Role.admin => const AdminShell(),
            };
            return _app(home, user: user, key: ValueKey('${user.id}_${user.role.name}'));
          },
        );
      },
    );
  }

  Widget _app(Widget home, {AppUser? user, Key? key}) => MaterialApp(
        key: key,
        title: 'Feeder Shuttle',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        builder: user == null ? null : (context, child) => Session(user: user, child: child!),
        home: home,
      );
}

class _Loading extends StatelessWidget {
  final bool showSignOut;
  const _Loading({this.showSignOut = false});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CircularProgressIndicator(),
            if (showSignOut) ...[
              const SizedBox(height: 24),
              const Text('Setting up your account…', style: TextStyle(color: C.muted)),
              TextButton(onPressed: AccountService.signOut, child: const Text('Sign out')),
            ],
          ]),
        ),
      );
}

class SetupNeededApp extends StatelessWidget {
  final Object error;
  const SetupNeededApp({super.key, required this.error});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Firebase not configured', style: display(26)),
                const SizedBox(height: 12),
                const Text('Run "flutterfire configure" in the project folder, then restart the app. See README.md.'),
                const SizedBox(height: 12),
                Text('$error', style: const TextStyle(color: C.muted, fontSize: 12)),
              ]),
            ),
          ),
        ),
      );
}
