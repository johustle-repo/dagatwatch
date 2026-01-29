import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Listens to auth state, email verification, and routes to the right page.
/// Roles supported: admin | moderator | reporter (default)
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  @override
  void initState() {
    super.initState();
    FirebaseAuth.instance.authStateChanges().listen((user) async {
      if (!mounted) return;
      if (user == null) {
        Navigator.pushReplacementNamed(context, '/login');
        return;
      }
      await user.reload();
      if (!(user.emailVerified)) {
        Navigator.pushReplacementNamed(context, '/verify');
        return;
      }
      // Email verified -> fetch role, then go home (role-aware)
      final role = await _fetchRole(user.uid);
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/home', arguments: role ?? 'reporter');
    });
  }

  Future<String?> _fetchRole(String uid) async {
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      return doc.data()?['role'] as String?;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
