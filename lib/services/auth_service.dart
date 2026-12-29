import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Authenticated user summary exposed to UI and state.
@immutable
class AuthUser {
  const AuthUser({
    required this.uid,
    required this.email,
    this.displayName,
    this.photoUrl,
  });

  final String uid;
  final String email;
  final String? displayName;
  final String? photoUrl;

  factory AuthUser.fromFirebaseUser(User user) {
    return AuthUser(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName,
      photoUrl: user.photoURL,
    );
  }
}

/// User-facing authentication error.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Abstraction over authentication so UI and state remain testable.
abstract interface class AuthService {
  AuthUser? get currentUser;
  Stream<AuthUser?> get authStateChanges;
  Future<AuthUser?> signInWithGoogle();
  Future<void> signOut();
}

/// Google Sign-In + Firebase Authentication implementation.
class FirebaseGoogleAuthService implements AuthService {
  FirebaseGoogleAuthService({
    FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
    this.serverClientId,
  })  : _explicitAuth = firebaseAuth,
        _explicitGoogleSignIn = googleSignIn;

  final FirebaseAuth? _explicitAuth;
  final GoogleSignIn? _explicitGoogleSignIn;
  final String? serverClientId;

  static bool _googleInitialized = false;
  static Future<void>? _googleInitFuture;

  bool get _hasFirebase => _explicitAuth != null || Firebase.apps.isNotEmpty;

  FirebaseAuth get _auth => _explicitAuth ?? FirebaseAuth.instance;
  GoogleSignIn get _googleSignIn =>
      _explicitGoogleSignIn ?? GoogleSignIn.instance;

  @override
  AuthUser? get currentUser {
    if (!_hasFirebase) return null;
    final user = _auth.currentUser;
    return user == null ? null : AuthUser.fromFirebaseUser(user);
  }

  @override
  Stream<AuthUser?> get authStateChanges {
    if (!_hasFirebase) return const Stream<AuthUser?>.empty();
    return _auth.authStateChanges().map(
          (user) => user == null ? null : AuthUser.fromFirebaseUser(user),
        );
  }

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    _googleInitFuture ??= _googleSignIn
        .initialize(serverClientId: serverClientId)
        .then((_) => _googleInitialized = true);
    try {
      await _googleInitFuture;
    } catch (_) {
      _googleInitFuture = null;
      rethrow;
    }
  }

  @override
  Future<AuthUser?> signInWithGoogle() async {
    if (!_hasFirebase) {
      throw const AuthFailure(
        'Firebase is not initialized yet. Check your Firebase configuration.',
      );
    }

    if (kIsWeb) {
      return _signInWithWebPopup();
    }

    final supportedNative = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    if (!supportedNative) {
      throw const AuthFailure(
        'Google Sign-In is only supported on Android, iOS, macOS, and Web.',
      );
    }

    try {
      await _ensureGoogleInitialized();
      final account = await _googleSignIn.authenticate();

      final idToken = account.authentication.idToken;
      String? accessToken;
      try {
        final authz = await account.authorizationClient.authorizationForScopes(
          const ['email', 'profile'],
        );
        accessToken = authz?.accessToken;
      } catch (_) {
        // An ID token alone is sufficient for Firebase GoogleAuthProvider.
      }

      if (idToken == null && accessToken == null) {
        throw const AuthFailure(
          'Google Sign-In did not return an ID token. Make sure SHA-1 and a Web OAuth client exist in Firebase and google-services.json is updated.',
        );
      }

      final credential = GoogleAuthProvider.credential(
        idToken: idToken,
        accessToken: accessToken,
      );
      final result = await _auth.signInWithCredential(credential);
      final user = result.user;
      return user == null ? null : AuthUser.fromFirebaseUser(user);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      if (e.code == GoogleSignInExceptionCode.clientConfigurationError) {
        throw const AuthFailure(
          'Google Sign-In is not configured for this app yet. Add your SHA-1 fingerprint, enable Google Sign-In in Firebase Console, and update google-services.json.',
        );
      }
      throw AuthFailure(
        e.description?.trim().isNotEmpty == true
            ? e.description!.trim()
            : 'Google Sign-In failed (${e.code.name}).',
      );
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e));
    }
  }

  Future<AuthUser?> _signInWithWebPopup() async {
    try {
      final provider = GoogleAuthProvider()
        ..addScope('email')
        ..addScope('profile');
      final result = await _auth.signInWithPopup(provider);
      final user = result.user;
      return user == null ? null : AuthUser.fromFirebaseUser(user);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'cancelled-popup-request') {
        return null;
      }
      throw AuthFailure(_mapFirebaseAuthError(e));
    }
  }

  @override
  Future<void> signOut() async {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      try {
        await _ensureGoogleInitialized();
        await _googleSignIn.signOut();
      } catch (_) {
        // Proceed with Firebase sign-out even if Google Sign-In state was already cleared.
      }
    }
    if (_hasFirebase) {
      await _auth.signOut();
    }
  }

  static String _mapFirebaseAuthError(FirebaseAuthException e) {
    return switch (e.code) {
      'account-exists-with-different-credential' =>
        'An account already exists with a different sign-in method.',
      'network-request-failed' =>
        'Network error. Check your internet connection and try again.',
      'user-disabled' => 'This account has been disabled.',
      'operation-not-allowed' =>
        'Google Sign-In is not enabled in Firebase Authentication.',
      _ => e.message?.trim().isNotEmpty == true
          ? e.message!.trim()
          : 'Authentication failed (${e.code}).',
    };
  }
}

/// Fallback no-op auth service when Firebase has not been initialized (e.g. widget tests).
class NoopAuthService implements AuthService {
  @override
  AuthUser? get currentUser => null;

  @override
  Stream<AuthUser?> get authStateChanges => const Stream<AuthUser?>.empty();

  @override
  Future<AuthUser?> signInWithGoogle() async {
    throw const AuthFailure('Authentication is unavailable in offline test mode.');
  }

  @override
  Future<void> signOut() async {}
}
