// lib/screens/settings.dart
import 'dart:ui' show ImageFilter;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:daget_watch_app/widgets/drawerpage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

const String kThresholdsPath = 'config/thresholds';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseDatabase.instance;
  final _fs = FirebaseFirestore.instance;

  // threshold controllers (global RTDB)
  final doMin = TextEditingController();
  final phMin = TextEditingController();
  final phMax = TextEditingController();
  final nh3Max = TextEditingController();

  // prefs (per-user Firestore)
  bool prefNotify = true;
  bool prefMetric = true;
  bool prefCompact = false;

  bool savingThresholds = false;
  bool savingPrefs = false;

  @override
  void initState() {
    super.initState();
    _loadThresholds();
    _loadPrefs();
  }

  @override
  void dispose() {
    doMin.dispose();
    phMin.dispose();
    phMax.dispose();
    nh3Max.dispose();
    super.dispose();
  }

  // --- Load global thresholds from RTDB
  Future<void> _loadThresholds() async {
    try {
      final snap = await _db.ref(kThresholdsPath).get();
      final m = (snap.value is Map) ? Map<String, dynamic>.from(snap.value as Map) : <String, dynamic>{};
      doMin.text = _asText(m['doMin'] ?? 4.0);
      phMin.text = _asText(m['phMin'] ?? 7.8);
      phMax.text = _asText(m['phMax'] ?? 8.6);
      nh3Max.text = _asText(m['nh3Max'] ?? 0.05);
      setState(() {});
    } catch (e) {
      _snack('Failed to load thresholds: $e');
    }
  }

  // --- Save thresholds to RTDB
  Future<void> _saveThresholds() async {
    setState(() => savingThresholds = true);
    try {
      final ref = _db.ref(kThresholdsPath);
      await ref.set({
        'doMin': _toDouble(doMin.text, 4.0),
        'phMin': _toDouble(phMin.text, 7.8),
        'phMax': _toDouble(phMax.text, 8.6),
        'nh3Max': _toDouble(nh3Max.text, 0.05),
        'updatedAt': DateTime.now().toIso8601String(),
      });
      _snack('Thresholds saved');
    } catch (e) {
      _snack('Save failed: $e');
    } finally {
      if (mounted) setState(() => savingThresholds = false);
    }
  }

  // --- Load per-user prefs from Firestore
  Future<void> _loadPrefs() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      final doc = await _fs.collection('users').doc(uid).collection('prefs').doc('app').get();
      final d = doc.data();
      if (d != null) {
        prefNotify = (d['notifications'] as bool?) ?? true;
        prefMetric = (d['metric'] as bool?) ?? true;
        prefCompact = (d['compact'] as bool?) ?? false;
        setState(() {});
      }
    } catch (e) {
      _snack('Failed to load preferences: $e');
    }
  }

  // --- Save per-user prefs to Firestore
  Future<void> _savePrefs() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    setState(() => savingPrefs = true);
    try {
      await _fs.collection('users').doc(uid).collection('prefs').doc('app').set({
        'notifications': prefNotify,
        'metric': prefMetric,
        'compact': prefCompact,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      _snack('Preferences saved');
    } catch (e) {
      _snack('Failed to save preferences: $e');
    } finally {
      if (mounted) setState(() => savingPrefs = false);
    }
  }

  // --- Edit display name
  Future<void> _editNameDialog() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final controller = TextEditingController(text: user.displayName ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit display name'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Full name'),
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => Navigator.pop(ctx, true),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final name = controller.text.trim();
      await user.updateDisplayName(name);
      await _fs.collection('users').doc(user.uid).set({'displayName': name}, SetOptions(merge: true));
      setState(() {});
      _snack('Name updated');
    } catch (e) {
      _snack('Failed to update name: $e');
    }
  }

  // --- Password reset
  Future<void> _sendResetEmail() async {
    final user = _auth.currentUser;
    if (user?.email == null) {
      _snack('No email on account.');
      return;
    }
    try {
      await _auth.sendPasswordResetEmail(email: user!.email!);
      _snack('Password reset email sent to ${user.email}');
    } catch (e) {
      _snack('Failed to send reset email: $e');
    }
  }

  // --- Sign out
  Future<void> _signOut() async {
    await _auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/auth', (route) => false);
  }

  // --- Delete account
  Future<void> _deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete account?'),
        content: const Text(
          'This will permanently delete your account and profile data. This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Delete')),
        ],
      ),
    );
    if (sure != true) return;

    try {
      await _fs.collection('users').doc(user.uid).delete();
      await user.delete(); // may require recent login; handle error
      _snack('Account deleted');
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil('/auth', (_) => false);
    } catch (e) {
      _snack('Delete failed: $e\n(You may need to re-login before deleting.)');
    }
  }

  // --- helpers
  String _asText(dynamic v) => (v is num) ? v.toString() : (v?.toString() ?? '');
  double _toDouble(String s, double fallback) => double.tryParse(s.trim()) ?? fallback;
  void _snack(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xFF3E0108),
      ),
      drawer: AppDrawer(),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF3E0108), Color(0xFF730217)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              // ACCOUNT
              _GlassCard(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionTitle(context, Icons.person, 'Account'),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: cs.primary.withOpacity(.12),
                            child: Text(
                              (user?.displayName?.isNotEmpty ?? false)
                                  ? user!.displayName!.substring(0, 1).toUpperCase()
                                  : (user?.email?.substring(0, 1).toUpperCase() ?? '?'),
                              style: TextStyle(
                                color: cs.primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 20,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                              stream: (user != null)
                                  ? _fs.collection('users').doc(user.uid).snapshots()
                                  : const Stream.empty(),
                              builder: (context, snap) {
                                final d = snap.data?.data();
                                final name = d?['displayName'] ?? user?.displayName ?? '—';
                                final email = user?.email ?? '—';
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(name.toString(),
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 2),
                                    Text(email, style: const TextStyle(color: Colors.black54)),
                                  ],
                                );
                              },
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit name',
                            onPressed: _editNameDialog,
                            icon: const Icon(Icons.edit),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: _sendResetEmail,
                            icon: const Icon(Icons.lock_reset),
                            label: const Text('Reset password'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: _signOut,
                            icon: const Icon(Icons.logout),
                            label: const Text('Sign out'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // PREFERENCES
              _GlassCard(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionTitle(context, Icons.tune, 'Preferences'),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        title: const Text('Enable notifications'),
                        value: prefNotify,
                        onChanged: (v) => setState(() => prefNotify = v),
                      ),
                      SwitchListTile(
                        title: const Text('Metric units'),
                        subtitle: const Text('Temperature in °C, distance in meters'),
                        value: prefMetric,
                        onChanged: (v) => setState(() => prefMetric = v),
                      ),
                      SwitchListTile(
                        title: const Text('Compact cards'),
                        value: prefCompact,
                        onChanged: (v) => setState(() => prefCompact = v),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          onPressed: savingPrefs ? null : _savePrefs,
                          icon: savingPrefs
                              ? const SizedBox(width: 16, height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.save),
                          label: const Text('Save'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // THRESHOLDS (GLOBAL)
              _GlassCard(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionTitle(context, Icons.warning_amber, 'Alert thresholds (global)'),
                      const SizedBox(height: 8),
                      _row2(
                        _numField(controller: doMin, label: 'DO min (mg/L)'),
                        _numField(controller: nh3Max, label: 'NH₃ max (ppm)'),
                      ),
                      const SizedBox(height: 8),
                      _row2(
                        _numField(controller: phMin, label: 'pH min'),
                        _numField(controller: phMax, label: 'pH max'),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          onPressed: savingThresholds ? null : _saveThresholds,
                          icon: savingThresholds
                              ? const SizedBox(width: 16, height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.save),
                          label: const Text('Save'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // DANGER ZONE
              _GlassCard(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionTitle(context, Icons.delete_forever, 'Danger zone'),
                      const SizedBox(height: 8),
                      Text(
                        'Deleting your account will remove your profile and sign you out immediately. '
                            'This cannot be undone.',
                        style: const TextStyle(color: Colors.black54),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: Colors.red),
                          onPressed: _deleteAccount,
                          icon: const Icon(Icons.delete),
                          label: const Text('Delete account'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  // --- UI helpers
  Widget _sectionTitle(BuildContext context, IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _row2(Widget a, Widget b) {
    return Row(
      children: [
        Expanded(child: a),
        const SizedBox(width: 12),
        Expanded(child: b),
      ],
    );
  }

  Widget _numField({required TextEditingController controller, required String label}) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label),
    );
  }
}

/// Reusable glass card (same style used elsewhere)
class _GlassCard extends StatelessWidget {
  final Widget child;
  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.92),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withOpacity(.70)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(.18),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}
