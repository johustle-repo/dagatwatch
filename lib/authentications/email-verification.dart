import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class VerifyEmailPage extends StatefulWidget {
  const VerifyEmailPage({super.key});

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  bool _busy = false;
  String? _msg;

  Timer? _poll;
  Timer? _cooldownTimer;
  int _cooldown = 0;

  @override
  void initState() {
    super.initState();
    // poll every 2s to catch verification while user returns from Mail app
    _poll = Timer.periodic(const Duration(seconds: 2), (_) => _checkAndRoute());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkAndRoute() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    try {
      await u.reload(); // <- IMPORTANT
      final verified = FirebaseAuth.instance.currentUser?.emailVerified ?? false;
      if (verified && mounted) {
        // Clear timers and go to the AuthGate (which routes by role)
        _poll?.cancel();
        Navigator.pushNamedAndRemoveUntil(context, '/auth', (_) => false);
      }
    } catch (_) {
      // ignore transient reload failures
    }
  }

  Future<void> _resend() async {
    if (_cooldown > 0) return;
    try {
      await FirebaseAuth.instance.currentUser?.sendEmailVerification();
      setState(() => _msg = 'Verification link sent. Check Inbox/Spam.');
      // 30s cooldown
      setState(() => _cooldown = 30);
      _cooldownTimer?.cancel();
      _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        if (_cooldown <= 1) {
          t.cancel();
          setState(() => _cooldown = 0);
        } else {
          setState(() => _cooldown--);
        }
      });
    } catch (e) {
      setState(() => _msg = 'Failed to send link. Try again shortly.');
    }
  }

  Future<void> _continue() async {
    setState(() => _busy = true);
    await _checkAndRoute();
    if (mounted) setState(() => _busy = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('If verified, you will continue automatically.')),
      );
    }
  }

  Future<void> _signOut() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = FirebaseAuth.instance.currentUser;
    final email = u?.email ?? 'your email';

    final maxW = MediaQuery.of(context).size.width;
    final cardWidth = maxW < 400 ? maxW - 32 : 420.0;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF3E0108), Color(0xFF730217)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints.tightFor(width: cardWidth),
                child: Card(
                  elevation: 10,
                  color: Colors.white,
                  surfaceTintColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: const Color(0xFF730217).withOpacity(.10),
                          child: const Icon(Icons.mark_email_unread, color: Color(0xFF730217), size: 30),
                        ),
                        const SizedBox(height: 12),
                        Text('Verify your email',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        Text('We sent a verification link to:', textAlign: TextAlign.center),
                        const SizedBox(height: 4),
                        SelectableText(email,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 12),

                        if (_msg != null)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0D1D50).withOpacity(.05),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFF0D1D50).withOpacity(.25)),
                            ),
                            child: Text(_msg!, textAlign: TextAlign.center),
                          ),

                        // Debug/readability: show current flag (helps during testing)
                        FutureBuilder(
                          future: FirebaseAuth.instance.currentUser?.reload().then(
                                (_) => FirebaseAuth.instance.currentUser?.emailVerified ?? false,
                          ),
                          builder: (_, snap) {
                            final v = snap.data == true ? 'VERIFIED' : 'NOT VERIFIED';
                            final color = snap.data == true ? Colors.green : Colors.orange;
                            return Padding(
                              padding: const EdgeInsets.only(top: 4, bottom: 8),
                              child: Text('Status: $v', style: TextStyle(color: color)),
                            );
                          },
                        ),

                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton(
                            onPressed: _busy ? null : _continue,
                            child: _busy
                                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Text("I've verified, continue"),
                          ),
                        ),
                        const SizedBox(height: 10),

                        TextButton(
                          onPressed: _cooldown > 0 ? null : _resend,
                          child: Text(_cooldown > 0 ? 'Resend in $_cooldown s' : 'Resend link'),
                        ),
                        const Divider(height: 28),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            TextButton.icon(onPressed: _signOut, icon: const Icon(Icons.logout, size: 18), label: const Text('Sign out')),
                            TextButton.icon(
                              onPressed: () => FirebaseAuth.instance.currentUser?.reload().then((_) => setState(() {})),
                              icon: const Icon(Icons.refresh, size: 18),
                              label: const Text('Refresh'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
