import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:hive/hive.dart';

// --- FIREBASE AUTH PROVIDERS ---

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

final authStateChangesProvider = StreamProvider<User?>((ref) {
  return ref.watch(firebaseAuthProvider).authStateChanges();
});

final currentUserProvider = Provider<User?>((ref) {
  return ref.watch(authStateChangesProvider).value;
});

// --- LINKED TV AUTH PROVIDER ---
// Dành riêng cho TV: Lưu UID được truyền từ điện thoại thông qua mã ghép nối
final linkedUidProvider = StateNotifierProvider<LinkedUidNotifier, String?>((ref) {
  return LinkedUidNotifier();
});

class LinkedUidNotifier extends StateNotifier<String?> {
  final Box _box = Hive.box('auth'); // Lưu tạm vào auth box

  LinkedUidNotifier() : super(null) {
    _loadLinkedUid();
  }

  void _loadLinkedUid() {
    state = _box.get('linked_uid');
  }

  Future<void> setLinkedUid(String uid) async {
    state = uid;
    await _box.put('linked_uid', uid);
  }

  Future<void> clearLinkedUid() async {
    state = null;
    await _box.delete('linked_uid');
  }
}

// --- EFFECTIVE UID PROVIDER ---
// Cung cấp UID thực tế đang dùng:
// 1. Nếu login trực tiếp (Điện thoại) -> Trả về Firebase UID
// 2. Nếu ghép nối qua mã (TV) -> Trả về Linked UID
final effectiveUidProvider = Provider<String?>((ref) {
  final firebaseUser = ref.watch(currentUserProvider);
  if (firebaseUser != null) {
    return firebaseUser.uid;
  }
  return ref.watch(linkedUidProvider);
});


// --- AUTH SERVICE ---

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(ref.watch(firebaseAuthProvider), GoogleSignIn());
});

class AuthService {
  final FirebaseAuth _firebaseAuth;
  final GoogleSignIn _googleSignIn;
  final Box _box = Hive.box('auth');

  AuthService(this._firebaseAuth, this._googleSignIn);

  Future<UserCredential?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null; // Người dùng hủy đăng nhập

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      return await _firebaseAuth.signInWithCredential(credential);
    } catch (e) {
      print('Google sign in error: $e');
      rethrow;
    }
  }

  Future<UserCredential?> signInWithEmail(String email, String password) async {
    try {
      return await _firebaseAuth.signInWithEmailAndPassword(email: email, password: password);
    } catch (e) {
      print('Email sign in error: $e');
      return null;
    }
  }

  Future<UserCredential?> signUpWithEmail(String email, String password) async {
    try {
      return await _firebaseAuth.createUserWithEmailAndPassword(email: email, password: password);
    } catch (e) {
      print("Lỗi đăng ký Email: $e");
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _firebaseAuth.signOut();
  }
}
