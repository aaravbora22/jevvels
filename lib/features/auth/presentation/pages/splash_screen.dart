import 'package:flutter/material.dart';
import 'package:jevvels/features/auth/presentation/pages/auth_gate.dart';
import 'package:jevvels/features/app_lock/app_lock.dart';
import 'package:jevvels/core/ui/ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class JevvelsSplashScreen extends StatefulWidget {
  const JevvelsSplashScreen({super.key});

  @override
  State<JevvelsSplashScreen> createState() => _JevvelsSplashScreenState();
}

class _JevvelsSplashScreenState extends State<JevvelsSplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return; // the login ended: already on the login page
      if (Supabase.instance.client.auth.currentSession != null) {
        AppLock.instance
          ..lock()
          ..unlock();
      }
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const AuthGate(),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final gold = context.jevColors.accentText;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.diamond, size: 110, color: gold),
            const SizedBox(height: 20),
            Text(
              'Jevvels',
              style: context.jevText.display
                  .copyWith(color: gold, letterSpacing: 2),
            ),
          ],
        ),
      ),
    );
  }
}
