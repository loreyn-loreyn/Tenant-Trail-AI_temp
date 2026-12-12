import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tenant_trail/dev/main_log_issue_preview.dart';
import 'package:tenant_trail/features/log_issue/log_issue.dart';

void main() {
  testWidgets('debug preview keeps landlord and tenant drafts separate', (
    tester,
  ) async {
    await tester.pumpWidget(const LogIssuePreviewApp());
    expect(find.text('Log Issue Preview'), findsOneWidget);

    Future<void> open(String role) async {
      await tester.tap(find.text(role));
      await tester.pumpAndSettle();
      expect(find.text('Create Maintenance Entry'), findsOneWidget);
    }

    Future<void> save(String description) async {
      await tester.enterText(find.byType(TextFormField), description);
      await tester.tap(find.text('Save draft'));
      await tester.pumpAndSettle();
      expect(find.text('Draft saved.'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }

    await open('Landlord');
    expect(find.byType(LandlordLogIssueScreen), findsOneWidget);
    expect(find.byType(TenantLogIssueScreen), findsNothing);
    expect(find.text('Select property or unit'), findsOneWidget);
    await save('Landlord draft');

    await open('Tenant');
    expect(find.byType(TenantLogIssueScreen), findsOneWidget);
    expect(find.byType(LandlordLogIssueScreen), findsNothing);
    expect(find.text('Select property or unit'), findsNothing);
    expect(find.text('Landlord draft'), findsNothing);
    await save('Tenant draft');

    await open('Tenant');
    expect(find.text('Tenant draft'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await open('Landlord');
    expect(find.text('Landlord draft'), findsOneWidget);
    expect(find.text('Tenant draft'), findsNothing);
  });
}
