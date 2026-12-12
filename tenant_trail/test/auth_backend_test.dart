import 'package:flutter_test/flutter_test.dart';
import 'package:tenant_trail/backend/data/mock/mock_auth_repository.dart';
import 'package:tenant_trail/backend/data/mock/mock_invite_repository.dart';
import 'package:tenant_trail/backend/data/mock/mock_store.dart';
import 'package:tenant_trail/backend/data/mock/mock_unit_repository.dart';
import 'package:tenant_trail/backend/models/backend_exception.dart';
import 'package:tenant_trail/backend/models/enums.dart';
import 'package:tenant_trail/backend/providers.dart';

void main() {
  group('MockAuthRepository, MockUnitRepository, and MockInviteRepository', () {
    late MockStore store;
    late MockAuthRepository authRepo;
    late MockUnitRepository unitRepo;
    late MockInviteRepository inviteRepo;

    setUp(() {
      store = MockStore.seeded();
      authRepo = MockAuthRepository(store);
      unitRepo = MockUnitRepository(store);
      inviteRepo = MockInviteRepository(store);
    });

    tearDown(() {
      store.dispose();
    });

    test('starts signed out and routes to welcome', () async {
      expect(authRepo.currentUserId, isNull);
      expect(await resolveAuthDestination(authRepo), AuthDestination.welcome);
    });

    test(
      'sign up saves full name, starts with null role, and locks role once set',
      () async {
        final profile = await authRepo.signUpWithEmail(
          email: 'new.landlord@example.com',
          password: 'password123',
          fullName: 'Jordan Lee',
        );

        expect(profile.fullName, 'Jordan Lee');
        expect(profile.email, 'new.landlord@example.com');
        expect(profile.role, isNull);
        expect(
          await resolveAuthDestination(authRepo),
          AuthDestination.chooseRole,
        );

        final updated = await authRepo.setRole(UserRole.landlord);
        expect(updated.role, UserRole.landlord);
        expect(
          await resolveAuthDestination(authRepo),
          AuthDestination.landlordHome,
        );

        await expectLater(
          () => authRepo.setRole(UserRole.tenant),
          throwsA(
            isA<BackendException>().having(
              (e) => e.code,
              'code',
              'ROLE_LOCKED',
            ),
          ),
        );
      },
    );

    test('duplicate email sign up is rejected', () async {
      await expectLater(
        () => authRepo.signUpWithEmail(
          email: MockStore.demoLandlordEmail,
          password: 'password123',
          fullName: 'Duplicate User',
        ),
        throwsA(
          isA<BackendException>().having((e) => e.code, 'code', 'EMAIL_EXISTS'),
        ),
      );
    });

    test('sign in validates credentials and routes demo landlord & tenant correctly', () async {
      await expectLater(
        () => authRepo.signInWithEmail(
          email: MockStore.demoLandlordEmail,
          password: 'wrong-password',
        ),
        throwsA(
          isA<BackendException>().having(
            (e) => e.code,
            'code',
            'INVALID_CREDENTIALS',
          ),
        ),
      );

      await authRepo.signInWithEmail(
        email: MockStore.demoLandlordEmail,
        password: MockStore.demoPassword,
      );
      expect(
        await resolveAuthDestination(authRepo),
        AuthDestination.landlordHome,
      );

      await authRepo.signOut();
      expect(await resolveAuthDestination(authRepo), AuthDestination.welcome);

      await authRepo.signInWithEmail(
        email: MockStore.demoTenantEmail,
        password: MockStore.demoPassword,
      );
      expect(
        await resolveAuthDestination(authRepo),
        AuthDestination.tenantHome,
      );
    });

    test('full landlord create unit + invite -> tenant redeem flow', () async {
      await authRepo.signInWithEmail(
        email: MockStore.demoLandlordEmail,
        password: MockStore.demoPassword,
      );
      final unit = await unitRepo.createUnit(
        address: '456 Oak Street',
        unitNumber: 'Apt 9A',
        nickname: 'Garden Suite',
      );
      final invite = await inviteRepo.createInvite(
        unitId: unit.id,
        tenantEmail: 'invited.tenant@example.com',
      );

      expect(invite.code.length, 6);
      expect(int.tryParse(invite.code), isNotNull);
      expect(invite.tenantEmail, 'invited.tenant@example.com');

      final resent = await inviteRepo.resendInvite(invite.id);
      expect(resent.id, invite.id);
      expect(resent.code.length, 6);

      await authRepo.signOut();
      await authRepo.signUpWithEmail(
        email: 'invited.tenant@example.com',
        password: 'password123',
        fullName: 'Casey Morgan',
      );
      await authRepo.setRole(UserRole.tenant);
      expect(
        await resolveAuthDestination(authRepo),
        AuthDestination.tenantJoinUnit,
      );

      final joinedUnitId = await inviteRepo.redeemCode(resent.code);
      expect(joinedUnitId, unit.id);
      expect(
        await resolveAuthDestination(authRepo),
        AuthDestination.tenantHome,
      );
      final activeUnit = await unitRepo.getTenantActiveUnit();
      expect(activeUnit?.id, unit.id);

      await expectLater(
        () => inviteRepo.redeemCode(resent.code),
        throwsA(
          isA<BackendException>().having(
            (e) => e.code,
            'code',
            'CODE_ALREADY_USED',
          ),
        ),
      );
    });

    test('invite redemption enforces invalid, expired, email mismatch, and occupied unit errors', () async {
      await authRepo.signUpWithEmail(
        email: 'fresh.tenant@example.com',
        password: 'password123',
        fullName: 'Fresh Tenant',
      );
      await authRepo.setRole(UserRole.tenant);

      await expectLater(
        () => inviteRepo.redeemCode('111111'),
        throwsA(
          isA<BackendException>().having((e) => e.code, 'code', 'INVALID_CODE'),
        ),
      );

      await expectLater(
        () => inviteRepo.redeemCode(MockStore.demoExpiredCode),
        throwsA(
          isA<BackendException>().having((e) => e.code, 'code', 'CODE_EXPIRED'),
        ),
      );

      await expectLater(
        () => inviteRepo.redeemCode(MockStore.demoWrongEmailCode),
        throwsA(
          isA<BackendException>().having(
            (e) => e.code,
            'code',
            'EMAIL_MISMATCH',
          ),
        ),
      );

      await expectLater(
        () => inviteRepo.redeemCode(MockStore.demoOccupiedUnitCode),
        throwsA(
          isA<BackendException>().having(
            (e) => e.code,
            'code',
            'UNIT_OCCUPIED',
          ),
        ),
      );

      final joinedUnitId = await inviteRepo.redeemCode(
        MockStore.demoInviteCode,
      );
      expect(joinedUnitId, 'unit-1c');
    });

    test(
      'password recovery updates password and clears pending flag',
      () async {
        await authRepo.resetPassword(MockStore.demoLandlordEmail);
        authRepo.triggerPasswordRecovery(MockStore.demoLandlordEmail);
        expect(authRepo.isPasswordRecoveryPending, isTrue);

        await authRepo.updatePassword('brandnewpass');
        expect(authRepo.isPasswordRecoveryPending, isFalse);

        await authRepo.signOut();
        final profile = await authRepo.signInWithEmail(
          email: MockStore.demoLandlordEmail,
          password: 'brandnewpass',
        );
        expect(profile.email, MockStore.demoLandlordEmail);
      },
    );
  });
}
