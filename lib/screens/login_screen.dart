import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../theme.dart';
import '../widgets/common.dart';
import 'demo_ml_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  Future<void> _login() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Email dan password wajib diisi.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      setState(() {
        _error = switch (e.code) {
          'invalid-email' => 'Format email tidak valid.',
          'user-not-found' => 'Akun tidak ditemukan.',
          'wrong-password' || 'invalid-credential' =>
            'Email atau password salah.',
          'network-request-failed' =>
            'Periksa koneksi internet kamu.',
          _ => e.message ?? 'Login gagal.',
        };
      });
    } catch (e) {
      setState(() => _error = 'Terjadi kesalahan: $e');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Image.asset(
                  'assets/icon-dripometer.png',
                  width: 64,
                  height: 64,
                ),
                const SizedBox(height: 16),
                Text(
                  'DripOMeter',
                  textAlign: TextAlign.center,
                  style: ts(28, FontWeight.w800, C.ink),
                ),
                const SizedBox(height: 6),
                Text(
                  'Sistem Monitoring Infus',
                  textAlign: TextAlign.center,
                  style: ts(14, FontWeight.w500, C.muted),
                ),
                const SizedBox(height: 40),
                Text('Masuk', style: ts(22, FontWeight.w700)),
                const SizedBox(height: 6),
                Text(
                  'Masuk untuk memantau kondisi infus.',
                  style: ts(13, FontWeight.w500, C.muted),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  onSubmitted: (_) => _loading ? null : _login(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    _error!,
                    style: ts(12.5, FontWeight.w600, C.alarmText),
                  ),
                ],
                const SizedBox(height: 24),
                PillButton(
                  _loading ? 'Memproses...' : 'Masuk',
                  onTap: _login,
                  color: C.blue,
                ),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (kDebugMode) ...[
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const DemoMlScreen(),
                      ),
                    ),
                    child: Text(
                      'Uji model ETA tanpa akun',
                      style: ts(12.5, FontWeight.w600, C.muted),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
