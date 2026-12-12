import 'dart:async';
import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/backend_exception.dart';
import '../../models/enums.dart';
import '../../models/user_profile.dart';
import '../../repositories/auth_repository.dart';

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(
    this._client, {
    this.googleWebClientId = '',
    this.googleIosClientId = '',
  }) {
    _authSubscription = _client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.passwordRecovery) {
        _setPasswordRecoveryPending(true);
      } else if (data.event == AuthChangeEvent.signedOut ||
          data.event == AuthChangeEvent.userUpdated) {
        _setPasswordRecoveryPending(false);
      }
    });
  }

  final SupabaseClient _client;
  final String googleWebClientId;
  final String googleIosClientId;
  Future<void>? _googleInitFuture;
  StreamSubscription<AuthState>? _authSubscription;
  final StreamController<bool> _recoveryController =
      StreamController<bool>.broadcast();
  bool _isPasswordRecoveryPending = false;

  void _setPasswordRecoveryPending(bool pending) {
    if (_isPasswordRecoveryPending == pending) return;
    _isPasswordRecoveryPending = pending;
    if (!_recoveryController.isClosed) {
      _recoveryController.add(pending);
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _recoveryController.close();
  }

  @override
  String? get currentUserId => _client.auth.currentUser?.id;

  @override
  Stream<String?> authStateChanges() {
    return _client.auth.onAuthStateChange.map(
      (event) => event.session?.user.id,
    );
  }

  @override
  bool get isPasswordRecoveryPending => _isPasswordRecoveryPending;

  @override
  Stream<bool> passwordRecoveryChanges() => _recoveryController.stream;

  @override
  void clearPasswordRecovery() {
    _setPasswordRecoveryPending(false);
  }

  @override
  Future<UserProfile> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final trimmedName = fullName.trim();

    try {
      final response = await _client.auth.signUp(
        email: normalizedEmail,
        password: password,
        data: {'full_name': trimmedName},
      );
      final user = response.user;
      if (user == null) {
        throw const BackendException(
          'Could not create account. Please try again.',
        );
      }

      if (response.session == null) {
        throw const BackendException(
          'Account created! Please check your email to confirm your account before logging in.',
          code: 'EMAIL_CONFIRMATION_REQUIRED',
        );
      }

      final profile = await _waitForProfile(
        userId: user.id,
        fallbackEmail: normalizedEmail,
        fallbackFullName: trimmedName,
      );
      return profile;
    } catch (error) {
      _rethrowFriendlyError(error);
    }
  }

  @override
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final response = await _client.auth.signInWithPassword(
        email: normalizedEmail,
        password: password,
      );
      final user = response.user;
      if (user == null) {
        throw const BackendException('Invalid email or password.');
      }

      final profile = await getCurrentProfile();
      if (profile != null) return profile;

      return UserProfile(
        id: user.id,
        fullName: (user.userMetadata?['full_name'] as String?) ?? '',
        email: user.email ?? normalizedEmail,
      );
    } catch (error) {
      _rethrowFriendlyError(error);
    }
  }

  @override
  Future<UserProfile> signInWithGoogle() async {
    if (googleWebClientId.isEmpty) {
      throw const BackendException(
        'Google Sign-In is not configured. Add GOOGLE_WEB_CLIENT_ID to env.json.',
        code: 'GOOGLE_SIGN_IN_NOT_CONFIGURED',
      );
    }

    try {
      await (_googleInitFuture ??= GoogleSignIn.instance.initialize(
        clientId: googleIosClientId.isEmpty ? null : googleIosClientId,
        serverClientId: googleWebClientId,
      ));

      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        throw const BackendException(
          'Google Sign-In is not supported on this platform.',
        );
      }

      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const BackendException('No ID token received from Google.');
      }

      final response = await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
      );
      final user = response.user;
      if (user == null) {
        throw const BackendException(
          'Could not sign in with Google. Please try again.',
        );
      }

      return await _waitForProfile(
        userId: user.id,
        fallbackEmail: user.email ?? account.email,
        fallbackFullName:
            (user.userMetadata?['full_name'] as String?) ??
            account.displayName ??
            '',
      );
    } catch (error) {
      _rethrowFriendlyError(error);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      _setPasswordRecoveryPending(false);
      await _client.auth.signOut();
      if (_googleInitFuture != null) {
        try {
          await GoogleSignIn.instance.signOut();
        } catch (_) {}
      }
    } catch (error) {
      _rethrowFriendlyError(error);
    }
  }

  @override
  Future<void> resetPassword(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(
        email.trim().toLowerCase(),
        redirectTo: AuthRepository.passwordResetRedirectUrl,
      );
    } catch (error) {
      _rethrowFriendlyError(error);
    }
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    if (newPassword.length < 6) {
      throw const BackendException(
        'Password must be at least 6 characters long.',
      );
    }

    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
      _setPasswordRecoveryPending(false);
    } catch (error) {
      _rethrowFriendlyError(error);
    }
  }

  @override
  Future<UserProfile?> getCurrentProfile() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return null;

    try {
      final row = await _client
          .from('profiles')
          .select('id, role, full_name, email, avatar_url')
          .eq('id', userId)
          .maybeSingle();
      if (row == null) return null;
      return UserProfile.fromJson(row);
    } catch (error) {
      _rethrowFriendlyError(error);
    }
  }

  @override
  Future<UserProfile> setRole(UserRole role) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const BackendException(
        'You must be signed in to choose a role.',
        code: 'UNAUTHENTICATED',
      );
    }

    try {
      final row = await _client
          .from('profiles')
          .update({'role': role.dbValue})
          .eq('id', userId)
          .select('id, role, full_name, email, avatar_url')
          .single();
      return UserProfile.fromJson(row);
    } catch (error) {
      _rethrowFriendlyError(error);
    }
  }

  @override
  Future<bool> hasActiveUnit() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return false;

    try {
      final row = await _client
          .from('unit_members')
          .select('unit_id')
          .eq('tenant_id', userId)
          .eq('status', 'active')
          .limit(1)
          .maybeSingle();
      return row != null;
    } catch (error) {
      _rethrowFriendlyError(error);
    }
  }

  Future<UserProfile> _waitForProfile({
    required String userId,
    required String fallbackEmail,
    required String fallbackFullName,
  }) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      final profile = await getCurrentProfile();
      if (profile != null) {
        if (profile.fullName.isEmpty && fallbackFullName.isNotEmpty) {
          final updated = await _client
              .from('profiles')
              .update({'full_name': fallbackFullName})
              .eq('id', userId)
              .select('id, role, full_name, email, avatar_url')
              .single();
          return UserProfile.fromJson(updated);
        }
        return profile;
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }

    return UserProfile(
      id: userId,
      fullName: fallbackFullName,
      email: fallbackEmail,
    );
  }

  Never _rethrowFriendlyError(Object error) {
    if (error is BackendException) {
      throw error;
    }
    if (error is GoogleSignInException) {
      final description = (error.description ?? '').trim();
      final lowerDesc = description.toLowerCase();
      final isConfigOrAuthError =
          lowerDesc.contains('developer') ||
          lowerDesc.contains('config') ||
          lowerDesc.contains('reauth') ||
          lowerDesc.contains('token') ||
          lowerDesc.contains('sha') ||
          lowerDesc.contains('client') ||
          lowerDesc.contains('16:') ||
          lowerDesc.contains('10:');

      if (error.code == GoogleSignInExceptionCode.canceled &&
          !isConfigOrAuthError) {
        throw const BackendException(
          'Google sign-in was cancelled.',
          code: 'GOOGLE_SIGN_IN_CANCELLED',
        );
      }
      if (_isNetworkErrorMessage(description)) {
        throw const BackendException(
          'No internet connection. Please check your network and try again.',
          code: 'NETWORK_ERROR',
        );
      }
      throw BackendException(
        description.isNotEmpty
            ? 'Google sign-in error: $description'
            : 'Google sign-in failed (${error.code.name}). Check Google Cloud SHA-1 and Supabase Google provider settings.',
      );
    }
    if (error is SocketException ||
        error is HandshakeException ||
        error is TimeoutException) {
      throw const BackendException(
        'No internet connection. Please check your network and try again.',
        code: 'NETWORK_ERROR',
      );
    }
    if (error is AuthException) {
      if (_isNetworkErrorMessage(error.message)) {
        throw const BackendException(
          'No internet connection. Please check your network and try again.',
          code: 'NETWORK_ERROR',
        );
      }
      throw BackendException(_friendlyAuthError(error.message));
    }
    if (error is PostgrestException) {
      if (_isNetworkErrorMessage(error.message)) {
        throw const BackendException(
          'No internet connection. Please check your network and try again.',
          code: 'NETWORK_ERROR',
        );
      }
      throw BackendException(_friendlyPostgrestError(error.message));
    }
    if (_isNetworkErrorMessage(error.toString())) {
      throw const BackendException(
        'No internet connection. Please check your network and try again.',
        code: 'NETWORK_ERROR',
      );
    }
    throw BackendException(error.toString());
  }

  bool _isNetworkErrorMessage(String raw) {
    final lower = raw.toLowerCase();
    return lower.contains('socketexception') ||
        lower.contains('failed host lookup') ||
        lower.contains('clientexception') ||
        lower.contains('network is unreachable') ||
        lower.contains('connection refused') ||
        lower.contains('connection reset') ||
        lower.contains('connection closed') ||
        lower.contains('handshakeexception') ||
        lower.contains('timed out');
  }

  String _friendlyAuthError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Invalid email or password.';
    }
    if (lower.contains('user already registered') ||
        lower.contains('already been registered')) {
      return 'An account with this email already exists. Try logging in instead.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Please confirm your email address before logging in.';
    }
    if (lower.contains('password should be at least')) {
      return 'Password must be at least 6 characters long.';
    }
    if (lower.contains('different from the old password') ||
        lower.contains('same password')) {
      return 'New password must be different from your current password.';
    }
    if (lower.contains('rate limit') || lower.contains('too many requests')) {
      return 'Too many requests. Please wait a minute and try again.';
    }
    if (lower.contains('nonce')) {
      return 'Google Sign-In nonce check failed. Enable "Skip nonce checks" under Supabase Authentication -> Providers -> Google.';
    }
    if (lower.contains('audience')) {
      return 'Google Client ID mismatch. Verify GOOGLE_WEB_CLIENT_ID matches the Web Client ID in Supabase Google provider.';
    }
    return raw;
  }

  String _friendlyPostgrestError(String raw) {
    if (raw.contains('ROLE_LOCKED')) {
      return 'Your role has already been set and cannot be changed.';
    }
    return raw;
  }
}
