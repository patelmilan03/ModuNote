import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Firebase Authentication with Google Sign-In.
///
/// The app is auth-gated: the router redirects to the login screen until a user
/// is signed in. A Google account gives a STABLE uid that survives reinstalls —
/// so cloud sync + restore (see CloudSyncService) make data durable, unlike the
/// old silent-anonymous approach where every reinstall produced a new uid and
/// orphaned the previous data.
class FirebaseAuthService {
  static final FirebaseAuthService _instance = FirebaseAuthService._();
  FirebaseAuthService._();
  factory FirebaseAuthService() => _instance;

  final GoogleSignIn _googleSignIn = GoogleSignIn();

  /// SharedPreferences key holding the uid of the last signed-in user. Cleared
  /// only by an explicit [signOut]. If this is set but Firebase reports no
  /// user at startup, the native auth store lost the session (not the user).
  static const String _kLastUidKey = 'auth_last_signed_in_uid';

  /// Waits for Firebase Auth to restore the persisted session before the router
  /// makes its first redirect decision, and logs enough (tag `AuthDiag`) to tell
  /// "session lost by the SDK" apart from "user never signed in".
  ///
  /// Firebase documents that `currentUser` can be null until Auth has finished
  /// initialising, so the first auth-state event is the reliable source.
  /// Best-effort: never throws and never blocks longer than [timeout].
  Future<void> restoreSession(
      {Duration timeout = const Duration(seconds: 4)}) async {
    try {
      final auth = FirebaseAuth.instance;
      final syncUid = auth.currentUser?.uid;
      User? restored;
      var timedOut = false;
      try {
        restored = await auth.authStateChanges().first.timeout(timeout);
      } on TimeoutException {
        timedOut = true;
        restored = auth.currentUser;
      }
      final prefs = await SharedPreferences.getInstance();
      final lastUid = prefs.getString(_kLastUidKey);
      debugPrint('AuthDiag: sync currentUser=$syncUid, '
          'first event=${restored?.uid} (timedOut=$timedOut), '
          'lastSignedInUid=$lastUid');
      if (restored != null) {
        await prefs.setString(_kLastUidKey, restored.uid);
        // Surface token problems that would sign the user out later.
        unawaited(restored.getIdToken().then(
              (_) => debugPrint('AuthDiag: id token OK'),
              onError: (Object e) => debugPrint(
                  'AuthDiag: id token FAILED: '
                  '${e is FirebaseAuthException ? e.code : e}'),
            ));
      } else if (lastUid != null) {
        debugPrint('AuthDiag: SESSION LOST — a user ($lastUid) was signed in '
            'before but Firebase restored none');
      }
      // Track later changes so a silent sign-out leaves a trace.
      auth.authStateChanges().listen((user) async {
        debugPrint('AuthDiag: authStateChanges -> ${user?.uid}');
        if (user != null) {
          await prefs.setString(_kLastUidKey, user.uid);
        }
      });
    } catch (e) {
      debugPrint('AuthDiag: restoreSession error: $e');
    }
  }

  /// Emits on every sign-in / sign-out — used by the router's refreshListenable.
  Stream<User?> get authStateChanges => FirebaseAuth.instance.authStateChanges();

  User? get currentUser => FirebaseAuth.instance.currentUser;
  String? get currentUid => FirebaseAuth.instance.currentUser?.uid;
  bool get isSignedIn => currentUser != null;

  /// Interactive Google sign-in. Returns the signed-in [User], or null if the
  /// user cancelled. Throws [FirebaseAuthException] / [Exception] on real
  /// failures so the caller can surface a message.
  Future<User?> signInWithGoogle() async {
    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null; // user cancelled the picker
    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    final result = await FirebaseAuth.instance.signInWithCredential(credential);
    return result.user;
  }

  /// Escape hatch: signs in anonymously so the user can reach their LOCAL notes
  /// even if Google isn't configured yet / sign-in fails. No cloud restore runs
  /// for an anonymous session (its uid isn't stable across reinstalls). Returns
  /// the uid, or null on failure. Idempotent.
  Future<String?> signInAnonymously() async {
    final auth = FirebaseAuth.instance;
    if (auth.currentUser != null) return auth.currentUser!.uid;
    final credential = await auth.signInAnonymously();
    return credential.user?.uid;
  }

  /// Signs out of both Google and Firebase.
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (e) {
      debugPrint('FirebaseAuthService: google signOut failed: $e');
    }
    await FirebaseAuth.instance.signOut();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kLastUidKey);
    } catch (_) {}
  }
}
