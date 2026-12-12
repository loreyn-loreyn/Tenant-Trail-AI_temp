import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config/app_config.dart';
import 'data/mock/mock_auth_repository.dart';
import 'data/mock/mock_invite_repository.dart';
import 'data/mock/mock_issue_repository.dart';
import 'data/mock/mock_profile_repository.dart';
import 'data/mock/mock_store.dart';
import 'data/mock/mock_unit_repository.dart';
import 'data/supabase/supabase_client.dart';
import 'models/enums.dart';
import 'models/user_profile.dart';
import 'repositories/auth_repository.dart';
import 'repositories/invite_repository.dart';
import 'repositories/issue_repository.dart';
import 'repositories/profile_repository.dart';
import 'repositories/unit_repository.dart';

import 'data/mock/mock_issue_detail_repository.dart';
import 'repositories/issue_detail_repository.dart';

final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);

final mockStoreProvider = Provider<MockStore>((ref) {
  final store = MockStore.seeded();
  ref.onDispose(store.dispose);
  return store;
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  final repo = config.isCloud
      ? createSupabaseAuthRepository(config)
      : MockAuthRepository(ref.watch(mockStoreProvider));
  ref.onDispose(repo.dispose);
  return repo;
});

final unitRepositoryProvider = Provider<UnitRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.isCloud) {
    return createSupabaseUnitRepository(config);
  }
  return MockUnitRepository(ref.watch(mockStoreProvider));
});

final inviteRepositoryProvider = Provider<InviteRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.isCloud) {
    return createSupabaseInviteRepository(config);
  }
  return MockInviteRepository(ref.watch(mockStoreProvider));
});

final issueRepositoryProvider = Provider<IssueRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.isCloud) {
    return createSupabaseIssueRepository(config);
  }
  return MockIssueRepository(ref.watch(mockStoreProvider));
});

final issueDetailRepositoryProvider = Provider<IssueDetailRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.isCloud) {
    return createSupabaseIssueDetailRepository(
      config,
      ref.watch(issueRepositoryProvider),
    );
  }
  return MockIssueDetailRepository(ref.watch(mockStoreProvider));
});

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.isCloud) {
    return createSupabaseProfileRepository(config);
  }
  return MockProfileRepository(ref.watch(mockStoreProvider));
});

final authStateProvider = StreamProvider<String?>((ref) async* {
  final authRepo = ref.watch(authRepositoryProvider);
  yield authRepo.currentUserId;
  yield* authRepo.authStateChanges();
});

final passwordRecoveryProvider = StreamProvider<bool>((ref) async* {
  final authRepo = ref.watch(authRepositoryProvider);
  yield authRepo.isPasswordRecoveryPending;
  yield* authRepo.passwordRecoveryChanges();
});

final currentUserProfileProvider = FutureProvider<UserProfile?>((ref) async {
  final authRepo = ref.watch(authRepositoryProvider);
  final userId =
      ref.watch(authStateProvider).asData?.value ?? authRepo.currentUserId;
  if (userId == null) return null;
  return authRepo.getCurrentProfile();
});

typedef MockLandlordUnitSummary = ({
  String propertyId,
  String propertyName,
  String unitId,
  String unitName,
});

List<MockLandlordUnitSummary> loadMockLandlordUnits(
  ProviderContainer container,
) {
  if (container.read(appConfigProvider).isCloud) return const [];
  final store = container.read(mockStoreProvider);
  return [
    for (final unit in store.currentLandlordUnits())
      (
        propertyId: unit.nickname ?? unit.address,
        propertyName: unit.nickname ?? unit.address,
        unitId: unit.id,
        unitName: unit.unitNumber,
      ),
  ];
}

void ensureMockRoleSession(ProviderContainer container, UserRole role) {
  if (container.read(appConfigProvider).isCloud) return;
  final store = container.read(mockStoreProvider);
  if (store.currentProfile?.role == role) return;
  for (final profile in store.profiles.values) {
    if (profile.role == role) {
      store.setCurrentUserId(profile.id);
      return;
    }
  }
}

enum AuthDestination {
  welcome,
  chooseRole,
  landlordHome,
  tenantHome,
  tenantJoinUnit,
}

Future<AuthDestination> resolveAuthDestination(AuthRepository authRepo) async {
  if (authRepo.currentUserId == null) {
    return AuthDestination.welcome;
  }
  final profile = await authRepo.getCurrentProfile();
  if (profile == null || profile.role == null) {
    return AuthDestination.chooseRole;
  }
  if (profile.role == UserRole.landlord) {
    return AuthDestination.landlordHome;
  }
  final hasUnit = await authRepo.hasActiveUnit();
  return hasUnit ? AuthDestination.tenantHome : AuthDestination.tenantJoinUnit;
}
