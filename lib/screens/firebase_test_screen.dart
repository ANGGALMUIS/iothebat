import 'package:flutter/material.dart';
import '../services/firebase_test_service.dart';

class FirebaseTestScreen extends StatefulWidget {
  const FirebaseTestScreen({super.key});

  @override
  State<FirebaseTestScreen> createState() =>
      _FirebaseTestScreenState();
}

class _FirebaseTestScreenState
    extends State<FirebaseTestScreen> {
  final service = FirebaseTestService();

  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  String result = 'Belum ada pengujian';
  bool loading = false;

  
  Future<void> test(Future<void> Function() action) async {
    setState(() {
      loading = true;
      result = 'Sedang memproses...';
    });

    try {
      await action().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw Exception(
            'Request timeout! Firebase tidak memberikan respons dalam 15 detik.',
          );
        },
      );
    } catch (e) {
      setState(() {
        result = 'PENGUJIAN GAGAL:\n$e';
      });

      debugPrint('FIREBASE TEST ERROR: $e');
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }


  Future<void> login() async {
    await test(() async {
      final credential = await service.login(
        email: emailController.text.trim(),
        password: passwordController.text,
      );

      setState(() {
        result =
            'LOGIN BERHASIL!\nUID: ${credential.user?.uid}';
      });
    });
  }

  Future<void> writeData() async {
    await test(() async {
      await service.writeTestData();
      setState(() {
        result = 'DATA BERHASIL DIKIRIM KE FIREBASE!';
      });
    });
  }

  Future<void> readData() async {
    await test(() async {
      final snapshot = await service.readTestData();

      setState(() {
        result = snapshot.exists
            ? 'DATA DITEMUKAN:\n${snapshot.value}'
            : 'DATA BELUM DITEMUKAN';
      });
    });
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Firebase Connection Test'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: ListView(
          children: [
            TextField(
              controller: emailController,
              decoration: const InputDecoration(
                labelText: 'Email Firebase',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Password Firebase',
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: loading ? null : login,
              child: const Text('1. Login Firebase'),
            ),
            ElevatedButton(
              onPressed: loading ? null : writeData,
              child: const Text('2. Kirim Data'),
            ),
            ElevatedButton(
              onPressed: loading ? null : readData,
              child: const Text('3. Baca Data'),
            ),
            const SizedBox(height: 24),
            const Text(
              'HASIL PENGUJIAN',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            SelectableText(result),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
