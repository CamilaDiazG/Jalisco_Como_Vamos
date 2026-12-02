import 'dart:io';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth/auth_gate.dart';
import 'data/https_only.dart';
import 'data/secure_session_storage.dart';
import 'ui/tema.dart';

Future<void> main() async {
  HttpOverrides.global = HttpsOnlyOverrides();
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://lyzmbhfozrtfqcvmgsln.supabase.co',
    publishableKey: 'sb_publishable_ZzijvTalC_flFivZ6s2dXg_tz5e7c3Y',
    authOptions: FlutterAuthClientOptions(
      localStorage: SecureSessionStorage(persistSessionKey: 'sb-lyzmbhfozrtfqcvmgsln-auth-token'),
      // La app solo inicia sesión con contraseña. Si se leyeran sesiones de los
      // enlaces que abren la app (p. ej. jcvstripe://), un enlace malicioso
      // podría reemplazar la sesión por la de otra cuenta.
      detectSessionInUri: false,
    ),
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Jalisco Cómo Vamos',
      theme: temaJcv(),
      home: const AuthGate(),
    );
  }
}
