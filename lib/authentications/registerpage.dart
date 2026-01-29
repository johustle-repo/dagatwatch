// lib/registerpage.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();

  final _nameF = FocusNode();
  final _emailF = FocusNode();
  final _passF = FocusNode();
  final _confirmF = FocusNode();

  bool _busy = false;
  bool _showPass = false;
  bool _showConfirm = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    _confirm.dispose();
    _nameF.dispose();
    _emailF.dispose();
    _passF.dispose();
    _confirmF.dispose();
    super.dispose();
  }

  // === VALIDATORS ===
  String? _nameValidator(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return 'Full name is required';
    if (s.length < 2) return 'Enter your full name';
    return null;
  }

  String? _emailValidator(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return 'Email is required';
    final ok = RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(s);
    if (!ok) return 'Enter a valid email';
    return null;
  }

  String? _passValidator(String? v) {
    final s = (v ?? '');
    if (s.isEmpty) return 'Password is required';
    if (s.length < 6) return 'Min 6 characters';
    return null;
  }

  String? _confirmValidator(String? v) {
    final s = (v ?? '');
    if (s.isEmpty) return 'Please confirm your password';
    if (s != _pass.text) return 'Passwords do not match';
    return null;
  }

  // === REGISTER & SAVE TO FIRESTORE ===
  Future<void> _register() async {
    final ok = _formKey.currentState?.validate() ?? false;
    if (!ok) return;

    setState(() { _busy = true; _error = null; });

    try {
      final displayName = _name.text.trim();
      final email = _email.text.trim().toLowerCase();

      // 1) Create user in Firebase Auth
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: _pass.text,
      );
      final user = cred.user!;
      await user.updateDisplayName(displayName);
      await user.sendEmailVerification();

      // 2) Prepare profile payload
      final profile = <String, dynamic>{
        'uid'          : user.uid,
        'displayName'  : displayName,
        'email'        : email,
        'emailVerified': user.emailVerified,
        'photoURL'     : user.photoURL,
        'role'         : 'reporter', // default role
        'status'       : 'active',
        'createdAt'    : FieldValue.serverTimestamp(),
        'updatedAt'    : FieldValue.serverTimestamp(),
        'lastLoginAt'  : FieldValue.serverTimestamp(),
        'phone'        : null,
        'barangay'     : null,
      };

      // 3) Save to Firestore (merge-safe)
      final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
      await ref.set(profile, SetOptions(merge: true));

      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/verify');
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? 'Registration failed.');
    } catch (_) {
      setState(() => _error = 'Something went wrong. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;
    final width = size.width;

    // Breakpoints
    final isTiny = width < 340;
    final isNarrow = width < 380;
    final isPhone = width < 600;
    final isTablet = width >= 600 && width < 1024;

    // Typography clamp (smaller on small screens)
    final fontSizeFactor = isTiny ? 0.85 : (isNarrow ? 0.9 : (isPhone ? 0.95 : 1.0));

    // Card width
    final cardWidth = isPhone
        ? (width - (isTiny ? 16 : 24))
        : (isTablet ? 520.0 : 560.0);

    // Logo size
    final logoSize = isTiny ? 96.0 : (isNarrow ? 120.0 : (isPhone ? 148.0 : 180.0));

    // Spacing & paddings
    final v6  = isTiny ? 4.0 : 6.0;
    final v8  = isTiny ? 6.0 : 8.0;
    final v10 = isTiny ? 8.0 : 10.0;
    final v12 = isTiny ? 8.0 : 12.0;
    final v16 = isTiny ? 10.0 : 16.0;
    final v18 = isTiny ? 12.0 : 18.0;
    final v24 = isTiny ? 14.0 : 24.0;

    final fieldPadding = EdgeInsets.symmetric(
      horizontal: isTiny ? 10 : 12,
      vertical: isTiny ? 10 : 12,
    );

    final baseTheme = Theme.of(context);
    final cs = baseTheme.colorScheme;

    // Local theme: smaller text + denser fields
    final localTheme = baseTheme.copyWith(
      textTheme: baseTheme.textTheme.apply(fontSizeFactor: fontSizeFactor),
      inputDecorationTheme: baseTheme.inputDecorationTheme.copyWith(
        isDense: true,
        contentPadding: fieldPadding,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );

    // Clamp overall text scale to avoid overflow with large system settings
    final clampedMedia = mq.copyWith(
      textScaler: TextScaler.linear(
        (mq.textScaler.textScaleFactor * fontSizeFactor).clamp(0.85, 1.05),
      ),
    );

    return MediaQuery(
      data: clampedMedia,
      child: Theme(
        data: localTheme,
        child: Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF3E0108), Color(0xFF730217)], // brand burgundy gradient
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isTiny ? 8 : 16,
                    vertical: v24,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints.tightFor(width: cardWidth),
                    child: Card(
                      elevation: 8,
                      color: Colors.white,
                      surfaceTintColor: Colors.white, // M3 tint off
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(20, v24, 20, v18),
                        child: Form(
                          key: _formKey,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // --- Brand header / logo ---
                              Container(
                                height: logoSize + 20,
                                width: logoSize + 20,
                                padding: EdgeInsets.all(isTiny ? 8 : 12),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  color: Colors.white,
                                ),
                                child: Image.asset(
                                  'images/logo2.png',
                                  width: logoSize,
                                  height: logoSize,
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.high,
                                ),
                              ),
                              SizedBox(height: v12),

                              Text(
                                'Create your DagetWatch account',
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              SizedBox(height: v12),

                              if (_error != null)
                                Container(
                                  width: double.infinity,
                                  margin: EdgeInsets.only(bottom: v8),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: cs.error.withOpacity(.08),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: cs.error.withOpacity(.40)),
                                  ),
                                  child: Text(_error!, style: TextStyle(color: cs.error)),
                                ),

                              // Full name
                              TextFormField(
                                controller: _name,
                                focusNode: _nameF,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.name],
                                decoration: InputDecoration(
                                  labelText: 'Full name',
                                  prefixIcon: Icon(Icons.person, color: Colors.grey.shade700),
                                ),
                                validator: _nameValidator,
                                onFieldSubmitted: (_) => _emailF.requestFocus(),
                              ),
                              SizedBox(height: v12),

                              // Email
                              TextFormField(
                                controller: _email,
                                focusNode: _emailF,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.username, AutofillHints.email],
                                decoration: InputDecoration(
                                  labelText: 'Email',
                                  prefixIcon: Icon(Icons.email, color: Colors.grey.shade700),
                                ),
                                validator: _emailValidator,
                                onFieldSubmitted: (_) => _passF.requestFocus(),
                              ),
                              SizedBox(height: v12),

                              // Password
                              TextFormField(
                                controller: _pass,
                                focusNode: _passF,
                                obscureText: !_showPass,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.newPassword],
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  prefixIcon: Icon(Icons.lock, color: Colors.grey.shade700),
                                  suffixIcon: IconButton(
                                    onPressed: () => setState(() => _showPass = !_showPass),
                                    icon: Icon(_showPass ? Icons.visibility_off : Icons.visibility),
                                    tooltip: _showPass ? 'Hide password' : 'Show password',
                                  ),
                                ),
                                validator: _passValidator,
                                onFieldSubmitted: (_) => _confirmF.requestFocus(),
                              ),
                              SizedBox(height: v12),

                              // Confirm password
                              TextFormField(
                                controller: _confirm,
                                focusNode: _confirmF,
                                obscureText: !_showConfirm,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _register(),
                                autofillHints: const [AutofillHints.newPassword],
                                decoration: InputDecoration(
                                  labelText: 'Confirm password',
                                  prefixIcon: Icon(Icons.lock_outline, color: Colors.grey.shade700),
                                  suffixIcon: IconButton(
                                    onPressed: () => setState(() => _showConfirm = !_showConfirm),
                                    icon: Icon(_showConfirm ? Icons.visibility_off : Icons.visibility),
                                    tooltip: _showConfirm ? 'Hide password' : 'Show password',
                                  ),
                                ),
                                validator: _confirmValidator,
                              ),
                              SizedBox(height: v18),

                              // Register button
                              SizedBox(
                                width: double.infinity,
                                height: isTiny ? 42 : 48,
                                child: FilledButton(
                                  onPressed: _busy ? null : _register,
                                  child: _busy
                                      ? const SizedBox(
                                    width: 20, height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                      : const Text('Register'),
                                ),
                              ),
                              SizedBox(height: v10),

                              // Back to login
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 4,
                                children: [
                                  const Text('Already have an account?'),
                                  TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () => Navigator.pushNamed(context, '/login'),
                                    child: const Text('Sign in'),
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
          ),
        ),
      ),
    );
  }
}
