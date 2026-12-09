import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'services/auth/firebase_auth_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase init — best-effort. Sign-in is now interactive (Google) and gated
  // by the router's login screen, so we no longer sign in silently here. If
  // init fails the app still boots; the login screen surfaces sign-in errors.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('main: Firebase init failed. $e');
  }

  // Let Firebase Auth restore the persisted session before the router decides
  // between login and home (native only; the web demo is never gated).
  if (!kIsWeb && Firebase.apps.isNotEmpty) {
    await FirebaseAuthService().restoreSession();
  }

  runApp(
    const ProviderScope(
      child: ModuNoteApp(),
    ),
  );
}
