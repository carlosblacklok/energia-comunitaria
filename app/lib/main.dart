import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'dashboard_page.dart';
import 'firebase_options.dart'; // gerado por: flutterfire configure
import 'login_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const EnergiaApp());
}

class EnergiaApp extends StatelessWidget {
  const EnergiaApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Energia Comunitária',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: const Color(0xFF1E88E5),
          useMaterial3: true,
        ),
        home: StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            return snap.hasData ? DashboardPage(user: snap.data!) : const LoginPage();
          },
        ),
      );
}

/// Cria o perfil do usuário no Firestore (vínculo usuário -> dispositivo).
Future<void> garantirPerfil(User u, String deviceId) =>
    FirebaseFirestore.instance.collection('usuarios').doc(u.uid).set(
      {'email': u.email, 'deviceId': deviceId},
      SetOptions(merge: true),
    );
