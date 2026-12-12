import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:tenant_trail/features/log_issue/debug/log_issue_role_preview.dart';
import 'package:tenant_trail/features/log_issue/log_issue.dart';

void main() {
  runApp(const LogIssuePreviewApp());
}

Future<List<RentalProperty>> _loadPreviewProperties() async => const [];

class LogIssuePreviewApp extends StatelessWidget {
  const LogIssuePreviewApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Tenant Trail',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
    ),
    home: kDebugMode
        ? const LogIssueRolePreview(loadProperties: _loadPreviewProperties)
        : const LandlordLogIssueScreen(loadProperties: _loadPreviewProperties),
  );
}
