import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _emailFocus = FocusNode();
  final _passFocus = FocusNode();

  bool _busy = false;
  bool _showPass = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _emailFocus.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final ok = _formKey.currentState?.validate() ?? false;
    if (!ok) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _email.text.trim(),
        password: _pass.text,
      );
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/auth');
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? 'Login failed.');
    } catch (_) {
      setState(() => _error = 'Something went wrong. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty || !RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid email to reset password.')),
      );
      _emailFocus.requestFocus();
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Password reset sent to $email')),
      );
    } on FirebaseAuthException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Could not send reset email')),
      );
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

    // Typography clamp: slightly smaller on smaller screens
    final fontSizeFactor = isTiny ? 0.85 : (isNarrow ? 0.9 : (isPhone ? 0.95 : 1.0));

    // Card width
    final cardWidth = isPhone
        ? (width - (isTiny ? 16 : 24))
        : (isTablet ? 520.0 : 560.0);

    // Logo size
    final logoSize = isTiny ? 96.0 : (isNarrow ? 120.0 : (isPhone ? 148.0 : 180.0));

    // Vertical spacing + paddings scale down on tiny screens
    final v8 = isTiny ? 6.0 : 8.0;
    final v10 = isTiny ? 8.0 : 10.0;
    final v12 = isTiny ? 8.0 : 12.0;
    final v16 = isTiny ? 10.0 : 16.0;
    final v20 = isTiny ? 12.0 : 20.0;
    final v24 = isTiny ? 14.0 : 24.0;

    final fieldPadding = EdgeInsets.symmetric(
      horizontal: isTiny ? 10 : 12,
      vertical: isTiny ? 10 : 12,
    );

    final cs = Theme.of(context).colorScheme;
    final baseTheme = Theme.of(context);

    // Subtree theme with smaller text + denser fields for small widths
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

    // Also clamp textScaleFactor so large system text doesn’t wreck the layout
    final clampedMedia = mq.copyWith(
      textScaler: TextScaler.linear(
        // Multiply system scale by our factor but cap the result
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
                colors: [Color(0xFF3E0108), Color(0xFF730217)],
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
                      surfaceTintColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(20, v24, 20, v20),
                        child: Form(
                          key: _formKey,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Brand header / logo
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
                              SizedBox(height: v16),

                              if (_error != null)
                                Container(
                                  width: double.infinity,
                                  margin: EdgeInsets.only(bottom: v8),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: cs.error.withOpacity(.08),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: cs.error.withOpacity(.4)),
                                  ),
                                  child: Text(
                                    _error!,
                                    style: TextStyle(color: cs.error),
                                  ),
                                ),

                              // Email
                              TextFormField(
                                controller: _email,
                                focusNode: _emailFocus,
                                keyboardType: TextInputType.emailAddress,
                                autofillHints: const [AutofillHints.username, AutofillHints.email],
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: 'Email',
                                  prefixIcon: Icon(Icons.email, color: Colors.grey.shade700),
                                ),
                                validator: (v) {
                                  final value = v?.trim() ?? '';
                                  if (value.isEmpty) return 'Email is required';
                                  if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(value)) {
                                    return 'Enter a valid email';
                                  }
                                  return null;
                                },
                                onFieldSubmitted: (_) => _passFocus.requestFocus(),
                              ),
                              SizedBox(height: v12),

                              // Password
                              TextFormField(
                                controller: _pass,
                                focusNode: _passFocus,
                                obscureText: !_showPass,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                onFieldSubmitted: (_) => _login(),
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  prefixIcon: Icon(Icons.lock, color: Colors.grey.shade700),
                                  suffixIcon: IconButton(
                                    tooltip: _showPass ? 'Hide password' : 'Show password',
                                    onPressed: () => setState(() => _showPass = !_showPass),
                                    icon: Icon(_showPass ? Icons.visibility : Icons.visibility_off),
                                  ),
                                ),
                                validator: (v) {
                                  if ((v ?? '').isEmpty) return 'Password is required';
                                  if ((v ?? '').length < 6) return 'Min 6 characters';
                                  return null;
                                },
                              ),
                              SizedBox(height: v8),

                              // Forgot password
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _busy ? null : _forgotPassword,
                                  child: const Text('Forgot password?'),
                                ),
                              ),
                              SizedBox(height: v10),

                              // Sign in button
                              SizedBox(
                                width: double.infinity,
                                height: isTiny ? 42 : 48,
                                child: FilledButton(
                                  onPressed: _busy ? null : _login,
                                  child: _busy
                                      ? const SizedBox(
                                    width: 20, height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                      : const Text('Sign in'),
                                ),
                              ),
                              SizedBox(height: v12),

                              // Create account
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 4,
                                children: [
                                  const Text("New here?"),
                                  TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () => Navigator.pushNamed(context, '/register'),
                                    child: const Text('Create an account'),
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
