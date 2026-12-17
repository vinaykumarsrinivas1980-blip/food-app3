import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/user_profile.dart';
import '../utils/app_logger.dart';

/// Platform-agnostic authenticated session summary (Firebase or opt-in local QA demo).
class AuthSession {
  const AuthSession({
    required this.uid,
    required this.email,
    this.displayName = '',
    this.isLocalDemo = false,
  });

  final String uid;
  final String email;
  final String displayName;
  final bool isLocalDemo;
}

class AuthService {
  AuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _authOverride = auth,
      _firestoreOverride = firestore;

  final FirebaseAuth? _authOverride;
  final FirebaseFirestore? _firestoreOverride;

  static const bool enableLocalAuthDemo = bool.fromEnvironment(
    'ENABLE_LOCAL_AUTH_DEMO',
    defaultValue: false,
  );
  static bool _firebaseInitialized = false;
  static bool _localDemoEnabledForTesting = false;
  static AuthSession? _localSession;
  static final Map<String, UserProfile> _localProfiles = {};
  static final Map<String, StreamController<UserProfile?>>
  _localProfileStreams = {};
  static final StreamController<AuthSession?> _localAuthController =
      StreamController<AuthSession?>.broadcast();

  static bool get isLocalDemoActive =>
      _localDemoEnabledForTesting || enableLocalAuthDemo;

  static void setLocalDemoEnabledForTesting(bool enabled) {
    _localDemoEnabledForTesting = enabled;
    if (!enabled) {
      resetLocalDemoState();
    }
  }

  static void resetLocalDemoState() {
    _localSession = null;
    _localProfiles.clear();
    for (final controller in _localProfileStreams.values) {
      if (!controller.isClosed) {
        controller.add(null);
      }
    }
    if (!_localAuthController.isClosed) {
      _localAuthController.add(null);
    }
  }

  static void markFirebaseInitialized(bool initialized) {
    _firebaseInitialized = initialized;
  }

  static bool get isFirebaseAvailable =>
      _firebaseInitialized && Firebase.apps.isNotEmpty;

  static User? get currentUserOrNull {
    if (!isFirebaseAvailable) {
      return null;
    }
    return FirebaseAuth.instance.currentUser;
  }

  static AuthSession? get currentSessionOrNull {
    final firebaseUser = currentUserOrNull;
    if (firebaseUser != null) {
      return AuthSession(
        uid: firebaseUser.uid,
        email: firebaseUser.email ?? '',
        displayName: firebaseUser.displayName ?? '',
      );
    }
    if (isLocalDemoActive) {
      return _localSession;
    }
    return null;
  }

  bool get _useLocalDemo =>
      _authOverride == null && !isFirebaseAvailable && isLocalDemoActive;

  FirebaseAuth get _auth {
    final override = _authOverride;
    if (override != null) {
      return override;
    }
    if (!isFirebaseAvailable) {
      throw StateError(
        'Firebase authentication is not configured in this environment. '
        'Use Explore as Guest or pass FIREBASE_* --dart-define values.',
      );
    }
    return FirebaseAuth.instance;
  }

  FirebaseFirestore get _firestore {
    final override = _firestoreOverride;
    if (override != null) {
      return override;
    }
    if (!isFirebaseAvailable) {
      throw StateError(
        'Firebase Firestore is not configured in this environment.',
      );
    }
    return FirebaseFirestore.instance;
  }

  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      _firestore.collection('users');

  Stream<User?> authStateChanges() {
    if (_authOverride == null && !isFirebaseAvailable) {
      return Stream<User?>.value(null);
    }
    return _auth.authStateChanges();
  }

  Stream<AuthSession?> authSessionChanges() async* {
    if (_useLocalDemo) {
      yield _localSession;
      yield* _localAuthController.stream;
      return;
    }
    if (_authOverride == null && !isFirebaseAvailable) {
      yield null;
      return;
    }
    await for (final user in _auth.authStateChanges()) {
      yield user == null
          ? null
          : AuthSession(
              uid: user.uid,
              email: user.email ?? '',
              displayName: user.displayName ?? '',
            );
    }
  }

  static void _emitLocalProfile(String uid, UserProfile? profile) {
    final controller = _localProfileStreams[uid];
    if (controller != null && !controller.isClosed) {
      controller.add(profile);
    }
  }

  Stream<UserProfile?> watchUserProfile(String uid) async* {
    if (_useLocalDemo) {
      yield _localProfiles[uid];
      final controller = _localProfileStreams.putIfAbsent(
        uid,
        () => StreamController<UserProfile?>.broadcast(),
      );
      yield* controller.stream;
      return;
    }
    yield* _usersCollection.doc(uid).snapshots().map((snapshot) {
      if (!snapshot.exists) {
        return null;
      }

      return UserProfile.fromDocument(snapshot);
    });
  }

  Future<UserProfile?> getUserProfile(String uid) async {
    if (_useLocalDemo) {
      return _localProfiles[uid];
    }
    final snapshot = await _usersCollection.doc(uid).get();
    if (!snapshot.exists) {
      return null;
    }

    return UserProfile.fromDocument(snapshot);
  }

  Future<UserProfile> ensureUserProfile({
    required String uid,
    required String email,
  }) async {
    if (_useLocalDemo) {
      final existing = _localProfiles[uid];
      if (existing != null) {
        if (email.isEmpty || existing.email == email) {
          return existing;
        }
        final updated = existing.copyWith(email: email);
        _localProfiles[uid] = updated;
        _emitLocalProfile(uid, updated);
        return updated;
      }
      final created = UserProfile.initial(uid: uid, email: email);
      _localProfiles[uid] = created;
      _emitLocalProfile(uid, created);
      return created;
    }
    final snapshot = await _usersCollection.doc(uid).get();
    if (!snapshot.exists) {
      final profile = UserProfile.initial(uid: uid, email: email);
      await _usersCollection.doc(uid).set({
        ...profile.toFirestore(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return profile;
    }

    final profile = UserProfile.fromDocument(snapshot);
    if (email.isEmpty || profile.email == email) {
      return profile;
    }

    await _usersCollection.doc(uid).set({
      'email': email,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    return profile.copyWith(email: email);
  }

  Future<void> updateUserProfile({
    required String uid,
    required String name,
    required int age,
    required double weight,
    required double height,
    required String goal,
  }) async {
    if (_useLocalDemo) {
      final base = await ensureUserProfile(
        uid: uid,
        email: _localSession?.email ?? '',
      );
      final updated = base.copyWith(
        name: name,
        age: age,
        weight: weight,
        height: height,
        goal: goal,
        profileCompleted: true,
      );
      _localProfiles[uid] = updated;
      _emitLocalProfile(uid, updated);
      return;
    }
    try {
      final email = _auth.currentUser?.email ?? '';

      await ensureUserProfile(uid: uid, email: email);
      await _usersCollection.doc(uid).set({
        'uid': uid,
        if (email.isNotEmpty) 'email': email,
        'name': name,
        'age': age,
        'weight': weight,
        'height': height,
        'goal': goal,
        'profileCompleted': true,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Failed to update profile: $e');
    }
  }

  Future<void> updateProfilePhoto({
    required String uid,
    required String photoUrl,
  }) async {
    if (_useLocalDemo) {
      final base = await ensureUserProfile(
        uid: uid,
        email: _localSession?.email ?? '',
      );
      final trimmed = photoUrl.trim();
      final updated = base.copyWith(
        photoUrl: trimmed.isEmpty ? null : trimmed,
        clearPhotoUrl: trimmed.isEmpty,
      );
      _localProfiles[uid] = updated;
      _emitLocalProfile(uid, updated);
      return;
    }
    try {
      final trimmed = photoUrl.trim();
      final data = <String, dynamic>{'updatedAt': FieldValue.serverTimestamp()};
      if (trimmed.isEmpty) {
        data['photoUrl'] = FieldValue.delete();
      } else {
        data['photoUrl'] = trimmed;
      }

      await _usersCollection.doc(uid).set(data, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Failed to update profile photo: $e');
    }
  }

  Future<void> updateStepsGoal({
    required String uid,
    required int stepsGoal,
  }) async {
    if (_useLocalDemo) {
      final base = await ensureUserProfile(
        uid: uid,
        email: _localSession?.email ?? '',
      );
      final updated = base.copyWith(stepsGoal: stepsGoal);
      _localProfiles[uid] = updated;
      _emitLocalProfile(uid, updated);
      return;
    }
    try {
      await _usersCollection.doc(uid).set({
        'stepsGoal': stepsGoal,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Failed to update step goal: $e');
    }
  }

  Future<void> updateBio({required String uid, required String bio}) async {
    if (_useLocalDemo) {
      final base = await ensureUserProfile(
        uid: uid,
        email: _localSession?.email ?? '',
      );
      final trimmed = bio.trim();
      final updated = base.copyWith(
        bio: trimmed.isEmpty ? null : trimmed,
        clearBio: trimmed.isEmpty,
      );
      _localProfiles[uid] = updated;
      _emitLocalProfile(uid, updated);
      return;
    }
    try {
      final trimmed = bio.trim();
      final data = <String, dynamic>{'updatedAt': FieldValue.serverTimestamp()};
      if (trimmed.isEmpty) {
        data['bio'] = FieldValue.delete();
      } else {
        data['bio'] = trimmed;
      }

      await _usersCollection.doc(uid).set(data, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Failed to update bio: $e');
    }
  }

  Future<void> updateProfileDetails({
    required String uid,
    String? profession,
    String? goal,
    int? age,
    double? height,
    double? weight,
    bool clearProfession = false,
    bool clearGoal = false,
    bool clearAge = false,
    bool clearHeight = false,
    bool clearWeight = false,
  }) async {
    if (_useLocalDemo) {
      final base = await ensureUserProfile(
        uid: uid,
        email: _localSession?.email ?? '',
      );
      final updated = base.copyWith(
        profession: profession?.trim().isEmpty == true
            ? null
            : profession?.trim(),
        clearProfession: clearProfession || profession?.trim().isEmpty == true,
        goal: goal?.trim().isEmpty == true ? null : goal?.trim(),
        clearGoal: clearGoal || goal?.trim().isEmpty == true,
        age: age,
        clearAge: clearAge,
        height: height,
        clearHeight: clearHeight,
        weight: weight,
        clearWeight: clearWeight,
      );
      _localProfiles[uid] = updated;
      _emitLocalProfile(uid, updated);
      return;
    }
    try {
      final data = <String, dynamic>{'updatedAt': FieldValue.serverTimestamp()};

      if (profession != null) {
        final trimmed = profession.trim();
        data['profession'] = trimmed.isEmpty ? FieldValue.delete() : trimmed;
      } else if (clearProfession) {
        data['profession'] = FieldValue.delete();
      }

      if (goal != null) {
        final trimmed = goal.trim();
        data['goal'] = trimmed.isEmpty ? FieldValue.delete() : trimmed;
      } else if (clearGoal) {
        data['goal'] = FieldValue.delete();
      }

      if (age != null) {
        data['age'] = age;
      } else if (clearAge) {
        data['age'] = FieldValue.delete();
      }

      if (height != null) {
        data['height'] = height;
      } else if (clearHeight) {
        data['height'] = FieldValue.delete();
      }

      if (weight != null) {
        data['weight'] = weight;
      } else if (clearWeight) {
        data['weight'] = FieldValue.delete();
      }

      await _usersCollection.doc(uid).set(data, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Failed to update profile: $e');
    }
  }

  Future<AuthSession?> signUpSession(
    String email,
    String password, {
    String displayName = '',
  }) async {
    if (_useLocalDemo) {
      final normalizedEmail = email.trim();
      final uid = 'local_${normalizedEmail.hashCode.abs()}';
      final session = AuthSession(
        uid: uid,
        email: normalizedEmail,
        displayName: displayName.trim(),
        isLocalDemo: true,
      );
      _localSession = session;
      await ensureUserProfile(uid: uid, email: normalizedEmail);
      if (displayName.trim().isNotEmpty) {
        final profile = _localProfiles[uid];
        if (profile != null) {
          _localProfiles[uid] = profile.copyWith(name: displayName.trim());
          _emitLocalProfile(uid, _localProfiles[uid]);
        }
      }
      _localAuthController.add(session);
      return session;
    }
    final user = await signUp(email, password);
    if (user == null) {
      return null;
    }
    return AuthSession(
      uid: user.uid,
      email: user.email ?? email,
      displayName: user.displayName ?? displayName,
    );
  }

  Future<AuthSession?> signInSession(String email, String password) async {
    if (_useLocalDemo) {
      final normalizedEmail = email.trim();
      final uid = 'local_${normalizedEmail.hashCode.abs()}';
      final session = AuthSession(
        uid: uid,
        email: normalizedEmail,
        displayName: normalizedEmail.split('@').first,
        isLocalDemo: true,
      );
      _localSession = session;
      await ensureUserProfile(uid: uid, email: normalizedEmail);
      _localAuthController.add(session);
      return session;
    }
    final user = await signIn(email, password);
    if (user == null) {
      return null;
    }
    return AuthSession(
      uid: user.uid,
      email: user.email ?? email,
      displayName: user.displayName ?? '',
    );
  }

  Future<AuthSession?> signInWithGoogleSession() async {
    if (_useLocalDemo) {
      return signInSession('google-demo@local.test', 'local-demo');
    }
    final user = await signInWithGoogle();
    if (user == null) {
      return null;
    }
    return AuthSession(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName ?? '',
    );
  }

  Future<User?> signUp(String email, String password) async {
    try {
      final result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = result.user;
      if (user != null) {
        await ensureUserProfile(uid: user.uid, email: user.email ?? email);
      }
      return user;
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message ?? e.code);
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  Future<User?> signIn(String email, String password) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return result.user;
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message ?? e.code);
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message ?? e.code);
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  Future<User?> signInWithGoogle() async {
    try {
      UserCredential result;
      if (kIsWeb) {
        result = await _auth.signInWithPopup(GoogleAuthProvider());
      } else {
        final googleUser = await GoogleSignIn().signIn();
        if (googleUser == null) {
          throw Exception('Google sign-in was cancelled.');
        }
        final googleAuth = await googleUser.authentication;
        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );
        result = await _auth.signInWithCredential(credential);
      }
      final user = result.user;
      if (user != null) {
        await ensureUserProfile(uid: user.uid, email: user.email ?? '');
      }
      return user;
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message ?? e.code);
    } catch (e) {
      throw Exception(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> signOut() async {
    if (_useLocalDemo) {
      _localSession = null;
      _localAuthController.add(null);
      return;
    }
    if (_authOverride == null && !isFirebaseAvailable) {
      AppLogger.info(
        'AuthService',
        'Skipping signOut because Firebase is not initialized',
      );
      return;
    }
    await _auth.signOut();
  }
}
