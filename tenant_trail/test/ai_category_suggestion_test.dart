import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tenant_trail/backend/data/mock/mock_issue_repository.dart';
import 'package:tenant_trail/backend/data/mock/mock_store.dart';
import 'package:tenant_trail/backend/models/enums.dart';
import 'package:tenant_trail/backend/providers.dart';
import 'package:tenant_trail/features/auth/auth_screen.dart';
import 'package:tenant_trail/features/issue_details/issue_details_screen.dart';
import 'package:tenant_trail/features/log_issue/widgets/log_issue_form.dart';

void main() {
  testWidgets('AI requires confirmation and leaves uncertain reports manual', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LogIssueForm()));

    final description = find.byType(TextFormField);
    final suggest = find.text('Suggest category with AI');
    Future<void> respondToSuggestion(String label) async {
      await tester.runAsync(() async {
        await tester.tap(find.text(label));
      });
      await tester.pumpAndSettle();
    }

    Future<void> requestSuggestion(String text) async {
      await tester.enterText(description, text);
      await tester.pump();
      await tester.ensureVisible(suggest);
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(suggest);
        await rootBundle.loadString('assets/ai/repair_category_model.json');
      });
      await tester.pumpAndSettle();
    }

    const electricalReport = 'The wall outlet sparks and smells burnt.';
    await requestSuggestion(electricalReport);
    expect(find.text('AI category suggestion'), findsOneWidget);
    expect(find.text('Electrical'), findsOneWidget);
    await respondToSuggestion('Cancel');
    expect(find.text('Select a category'), findsOneWidget);

    await requestSuggestion(electricalReport);
    await respondToSuggestion('Apply category');
    expect(find.text('Electrical'), findsOneWidget);

    await requestSuggestion('broken doorknob');
    expect(find.text('Structural Damage'), findsOneWidget);
    await respondToSuggestion('Cancel');

    await requestSuggestion('water keeps pooling the sink');
    expect(find.text('Plumbing'), findsOneWidget);
    await respondToSuggestion('Cancel');

    await requestSuggestion('Need help ASAP.');
    expect(
      find.text('No AI suggestion. Choose a category manually.'),
      findsOneWidget,
    );
    expect(find.text('Electrical'), findsOneWidget);
  });

  testWidgets(
    'the authentication screen exposes no repair AI actions',
    (tester) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: AuthScreen())),
      );
      expect(find.text('Try repair AI'), findsNothing);
      expect(find.text('Suggest category with AI'), findsNothing);
    },
  );

  testWidgets(
    'a possible duplicate opens the existing report and its summary',
    (tester) async {
      final store = MockStore.seeded(initialRole: UserRole.tenant);
      addTearDown(store.dispose);
      final repository = MockIssueRepository(store);
      final unitId = (await repository.getTenantUnitId())!;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [mockStoreProvider.overrideWithValue(store)],
          child: MaterialApp(
            home: LogIssueForm(
              issueRepository: repository,
              reporterRole: UserRole.tenant,
              location: (propertyId: '', unitId: unitId),
            ),
          ),
        ),
      );
      await tester.enterText(
        find.byType(TextFormField),
        'Water is leaking steadily under the kitchen sink.',
      );
      await tester.pump();
      final check = find.text('Check similar reports');
      await tester.ensureVisible(check);
      await tester.pump();
      await tester.tap(check);
      await tester.pumpAndSettle();
      expect(find.text('Possible duplicate reports'), findsOneWidget);

      await tester.tap(find.text('Plumbing: Kitchen sink pipe burst'));
      await tester.pumpAndSettle();
      expect(find.byType(IssueDetailsScreen), findsOneWidget);
      await tester.tap(find.text('Summary'));
      await tester.pumpAndSettle();
      expect(find.text('Repair summary'), findsOneWidget);
      expect(find.text('Status: Reported'), findsOneWidget);
    },
  );
}
