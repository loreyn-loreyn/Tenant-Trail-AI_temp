import '../models/enums.dart';
import '../models/user_profile.dart';

abstract class AuthRepository {
  static const String passwordResetRedirectUrl = 'tenanttrail://reset-password';

  String? get currentUserId;

  Stream<String?> authStateChanges();

  bool get isPasswordRecoveryPending;

  Stream<bool> passwordRecoveryChanges();

  Future<UserProfile> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
  });

  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  });

  Future<UserProfile> signInWithGoogle();

  Future<void> signOut();

  Future<void> resetPassword(String email);

  Future<void> updatePassword(String newPassword);

  void clearPasswordRecovery();

  Future<UserProfile?> getCurrentProfile();

  Future<UserProfile> setRole(UserRole role);

  Future<bool> hasActiveUnit();

  void dispose() {}
}
