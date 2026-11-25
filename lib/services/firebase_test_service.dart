import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../config/app_config.dart';

class FirebaseTestService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  late final FirebaseDatabase _database =
      FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL: AppConfig.firebaseDatabaseUrl,
  );

  // 1. Login Firebase
  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    return await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  // 2. Mengirim data pengujian
  Future<void> writeTestData() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Silakan login terlebih dahulu');
    }

    final ref = _database.ref('infusion/test_connection');

    await ref.set({
      'device': 'dripometer_test',
      'weight_g': 650.25,
      'timestamp': ServerValue.timestamp,
      'status': 'connected',
    });
  }

  // 3. Membaca data pengujian
  Future<DataSnapshot> readTestData() async {
    final ref = _database.ref('infusion/test_connection');

    return await ref.get();
  }

  // 4. Logout
  Future<void> logout() async {
    await _auth.signOut();
  }
}
