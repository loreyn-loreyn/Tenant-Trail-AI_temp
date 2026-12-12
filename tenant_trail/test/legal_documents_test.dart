import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tenant_trail/backend/data/mock/mock_store.dart';
import 'package:tenant_trail/backend/providers.dart';
import 'package:tenant_trail/features/auth/auth_screen.dart';
import 'package:tenant_trail/features/auth/choose_role_screen.dart';
import 'package:tenant_trail/features/auth/widgets/legal_documents.dart';
import 'package:tenant_trail/features/shell/tenant_shell.dart';

void main() {
  group('Terms of Service and Privacy Policy', () {
    testWidgets(
      'Sign Up requires accepting legal consent modal before ChooseRoleScreen',
      (WidgetTester tester) async {
        final store = MockStore.seeded();
        addTearDown(store.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [mockStoreProvider.overrideWithValue(store)],
            child: const MaterialApp(home: AuthScreen()),
          ),
        );

        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), 'Alex Rivera');
        await tester.enterText(fields.at(1), 'alex.legal@example.com');
        await tester.enterText(fields.at(2), 'secret123');
        await tester.ensureVisible(find.text('Continue'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        expect(find.text('Review & Accept'), findsOneWidget);
        expect(find.byType(ChooseRoleScreen), findsNothing);

        await tester.tap(find.text('Decline'));
        await tester.pumpAndSettle();
        expect(find.byType(AuthScreen), findsOneWidget);
        expect(store.currentUserId, isNull);

        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Privacy Policy').first);
        await tester.pumpAndSettle();
        expect(find.text('1. Information We Collect'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        await tester.tap(find.byType(Checkbox));
        await tester.pump();
        await tester.tap(find.text('Accept & Continue'));
        await tester.pumpAndSettle();

        expect(find.byType(ChooseRoleScreen), findsOneWidget);
        expect(store.currentProfile?.email, 'alex.legal@example.com');
      },
    );

    testWidgets(
      'Log In skips consent popup and exposes readable Terms & Privacy sheets',
      (WidgetTester tester) async {
        final store = MockStore.seeded();
        addTearDown(store.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [mockStoreProvider.overrideWithValue(store)],
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => showLegalDocumentSheet(
                        context,
                        LegalDocumentType.termsOfService,
                      ),
                      child: const Text('Open Terms'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Terms'));
        await tester.pumpAndSettle();
        expect(find.text('1. Acceptance of Terms'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [mockStoreProvider.overrideWithValue(store)],
            child: const MaterialApp(home: AuthScreen(initialIsSignUp: false)),
          ),
        );

        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), MockStore.demoTenantEmail);
        await tester.enterText(fields.at(1), MockStore.demoPassword);
        await tester.ensureVisible(find.text('Continue'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        expect(find.text('Review & Accept'), findsNothing);
        expect(find.byType(TenantShell), findsOneWidget);
      },
    );
  });
}
