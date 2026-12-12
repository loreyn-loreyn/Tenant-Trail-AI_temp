import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tenant_trail/backend/data/mock/mock_store.dart';
import 'package:tenant_trail/backend/models/enums.dart';
import 'package:tenant_trail/backend/models/user_profile.dart';
import 'package:tenant_trail/backend/providers.dart';
import 'package:tenant_trail/features/auth/auth_screen.dart';
import 'package:tenant_trail/features/auth/choose_role_screen.dart';
import 'package:tenant_trail/features/auth/landlord_signup_screen.dart';
import 'package:tenant_trail/features/auth/tenant_signup_screen.dart';
import 'package:tenant_trail/features/shell/landlord_shell.dart';
import 'package:tenant_trail/features/shell/tenant_shell.dart';
import 'package:tenant_trail/main.dart';

void main() {
  group('Auth flow widget tests', () {
    testWidgets('Sign Up requires full name and proceeds to ChooseRoleScreen', (
      WidgetTester tester,
    ) async {
      final store = MockStore.seeded();
      addTearDown(store.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [mockStoreProvider.overrideWithValue(store)],
          child: const MaterialApp(home: AuthScreen()),
        ),
      );

      expect(find.text('Full Name'), findsOneWidget);

      await tester.ensureVisible(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pump();
      expect(find.text('Please enter your full name.'), findsOneWidget);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Jamie Cruz');
      await tester.enterText(fields.at(1), 'jamie@example.com');
      await tester.enterText(fields.at(2), 'secret123');
      await tester.ensureVisible(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.text('Review & Accept'), findsOneWidget);
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.tap(find.text('Accept & Continue'));
      await tester.pumpAndSettle();

      expect(find.byType(ChooseRoleScreen), findsOneWidget);
      expect(store.currentProfile?.fullName, 'Jamie Cruz');
    });

    testWidgets(
      'Log In tab hides Full Name and routes demo tenant to TenantShell',
      (WidgetTester tester) async {
        final store = MockStore.seeded();
        addTearDown(store.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [mockStoreProvider.overrideWithValue(store)],
            child: const MaterialApp(home: AuthScreen(initialIsSignUp: false)),
          ),
        );

        expect(find.text('Full Name'), findsNothing);
        expect(find.text('Use Demo Account'), findsNothing);

        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), MockStore.demoTenantEmail);
        await tester.enterText(fields.at(1), MockStore.demoPassword);
        await tester.ensureVisible(find.text('Continue'));
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        expect(find.byType(TenantShell), findsOneWidget);
        expect(store.currentProfile?.email, MockStore.demoTenantEmail);
      },
    );

    testWidgets('ChooseRoleScreen confirms permanent role before saving', (
      WidgetTester tester,
    ) async {
      final store = MockStore.seeded();
      addTearDown(store.dispose);
      store.profiles['user-new'] = const UserProfile(
        id: 'user-new',
        fullName: 'Sam Patel',
        email: 'sam@example.com',
      );
      store.setCurrentUserId('user-new');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [mockStoreProvider.overrideWithValue(store)],
          child: const MaterialApp(home: ChooseRoleScreen()),
        ),
      );

      await tester.tap(find.text('Landlord'));
      await tester.pumpAndSettle();
      expect(find.text('Continue as Landlord?'), findsOneWidget);

      await tester.tap(find.text('Confirm Landlord'));
      await tester.pumpAndSettle();

      expect(find.byType(LandlordSignupScreen), findsOneWidget);
      expect(store.currentProfile?.role, UserRole.landlord);
    });

    testWidgets(
      'LandlordSignupScreen creates unit, displays 6-digit code, and opens LandlordShell',
      (WidgetTester tester) async {
        final store = MockStore.seeded(initialUserId: 'user-landlord-1');
        addTearDown(store.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [mockStoreProvider.overrideWithValue(store)],
            child: const MaterialApp(home: LandlordSignupScreen()),
          ),
        );

        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), '789 Pine Street');
        await tester.enterText(fields.at(1), 'Unit 3C');
        await tester.enterText(fields.at(2), 'Sunny Corner');
        await tester.enterText(fields.at(3), 'new.tenant@example.com');

        await tester.ensureVisible(find.text('Send invite code'));
        await tester.tap(find.text('Send invite code'));
        await tester.pumpAndSettle();

        expect(find.text('Unit Created!'), findsOneWidget);
        expect(find.text('Copy Code'), findsOneWidget);

        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        expect(find.byType(LandlordShell), findsOneWidget);
      },
    );

    testWidgets(
      'TenantSignupScreen shows clear error on invalid code and joins on valid code',
      (WidgetTester tester) async {
        final store = MockStore.seeded();
        addTearDown(store.dispose);
        store.profiles['user-new-tenant'] = const UserProfile(
          id: 'user-new-tenant',
          fullName: 'Taylor Kim',
          email: 'taylor@example.com',
          role: UserRole.tenant,
        );
        store.setCurrentUserId('user-new-tenant');

        await tester.pumpWidget(
          ProviderScope(
            overrides: [mockStoreProvider.overrideWithValue(store)],
            child: const MaterialApp(home: TenantSignupScreen()),
          ),
        );

        await tester.enterText(
          find.byType(TextField),
          MockStore.demoExpiredCode,
        );
        await tester.tap(find.text('Join unit'));
        await tester.pumpAndSettle();
        expect(find.textContaining('expired'), findsOneWidget);

        await tester.enterText(
          find.byType(TextField),
          MockStore.demoInviteCode,
        );
        await tester.tap(find.text('Join unit'));
        await tester.pumpAndSettle();
        expect(find.byType(TenantShell), findsOneWidget);
      },
    );

    testWidgets(
      'AuthGate routes returning signed-in landlord directly to LandlordShell',
      (WidgetTester tester) async {
        final store = MockStore.seeded(initialUserId: 'user-landlord-1');
        addTearDown(store.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [mockStoreProvider.overrideWithValue(store)],
            child: const TenantTrailApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(LandlordShell), findsOneWidget);
      },
    );

    testWidgets(
      'AuthGate routes password recovery to ResetPasswordScreen and updates password',
      (WidgetTester tester) async {
        final store = MockStore.seeded();
        addTearDown(store.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [mockStoreProvider.overrideWithValue(store)],
            child: const TenantTrailApp(),
          ),
        );

        final element = tester.element(find.byType(AuthGate));
        final container = ProviderScope.containerOf(element);
        final mockRepo = container.read(authRepositoryProvider) as dynamic;
        mockRepo.triggerPasswordRecovery(MockStore.demoTenantEmail);
        await tester.pumpAndSettle();

        expect(find.text('Set New Password'), findsOneWidget);

        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), 'newsecret123');
        await tester.enterText(fields.at(1), 'mismatch123');
        await tester.ensureVisible(find.text('Update Password'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Update Password'));
        await tester.pump();
        expect(find.text('Passwords do not match.'), findsOneWidget);

        await tester.enterText(fields.at(1), 'newsecret123');
        await tester.ensureVisible(find.text('Update Password'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Update Password'));
        await tester.pumpAndSettle();

        expect(find.byType(AuthScreen), findsOneWidget);
        expect(
          store.passwordsByEmail[MockStore.demoTenantEmail],
          'newsecret123',
        );
      },
    );
  });
}
