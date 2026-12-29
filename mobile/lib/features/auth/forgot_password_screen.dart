import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../home/home_style.dart';
import 'auth_service.dart';

/// Emails a reset code, then uses it to set a new password.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.email = '', this.client});

  /// Prefills the email typed on the login screen.
  final String email;

  /// HTTP client for tests; null uses a new client per request.
  final http.Client? client;

  static Future<void> open(BuildContext context, String email) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ForgotPasswordScreen(email: email.trim()),
        ),
      );

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _codeSent = false;
  bool _hidden = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_codeSent) {
        await AuthService.resetPassword(
          _email.text,
          _code.text,
          _password.text,
          client: widget.client,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password changed. You can sign in now.'),
          ),
        );
        Navigator.pop(context);
      } else {
        await AuthService.requestPasswordReset(
          _email.text,
          client: widget.client,
        );
        if (mounted) setState(() => _codeSent = true);
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startAgain() => setState(() {
    _codeSent = false;
    _error = null;
    _code.clear();
    _password.clear();
  });

  @override
  Widget build(BuildContext context) => Theme(
    data: HomeStyle.theme,
    child: Scaffold(
      appBar: AppBar(title: const Text('Reset password')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              _codeSent
                  ? 'If ${_email.text.trim()} is registered, we have emailed it a code. Enter it below with your new password. Check your spam folder too.'
                  : 'Enter your account email and we will send you a code to set a new password.',
              style: const TextStyle(color: HomeStyle.muted, height: 1.5),
            ),
            const SizedBox(height: 24),
            if (!_codeSent)
              TextFormField(
                key: const ValueKey('email'),
                controller: _email,
                enabled: !_busy,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'Email'),
                onFieldSubmitted: (_) => _submit(),
                validator: (v) =>
                    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                        .hasMatch((v ?? '').trim())
                    ? null
                    : 'Enter a valid email address.',
              )
            else ...[
              TextFormField(
                key: const ValueKey('code'),
                controller: _code,
                enabled: !_busy,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                decoration: const InputDecoration(labelText: '8-digit code'),
                validator: (v) => RegExp(r'^\d{8}$').hasMatch((v ?? '').trim())
                    ? null
                    : 'Enter the 8-digit code from the email.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('password'),
                controller: _password,
                enabled: !_busy,
                obscureText: _hidden,
                autofillHints: const [AutofillHints.newPassword],
                decoration: InputDecoration(
                  labelText: 'New password',
                  suffixIcon: IconButton(
                    tooltip: _hidden ? 'Show password' : 'Hide password',
                    onPressed: () => setState(() => _hidden = !_hidden),
                    icon: Icon(
                      _hidden
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                    ),
                  ),
                ),
                onFieldSubmitted: (_) => _submit(),
                validator: (v) =>
                    (v ?? '').length >= 6 ? null : 'Use at least 6 characters.',
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(_error!, style: const TextStyle(color: Colors.redAccent)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(
                _busy
                    ? 'Please wait...'
                    : _codeSent
                    ? 'Change password'
                    : 'Send code',
              ),
            ),
            if (_codeSent)
              TextButton(
                onPressed: _busy ? null : _startAgain,
                child: const Text('Send a new code or change the email'),
              ),
          ],
        ),
      ),
    ),
  );
}
