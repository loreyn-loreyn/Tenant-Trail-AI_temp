import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_bottom_nav.dart';
import '../auth/auth_screen.dart';
import '../home/tenant/tenant_home_screen.dart';

import '../issue_details/open_issue_details.dart';
import '../log_issue/log_issue.dart';
import '../profile/tenant/tenant_profile_screen.dart';
import '../timeline/state/timeline_controller.dart';
import '../timeline/tenant_timeline_screen.dart';

import '../../backend/models/enums.dart';

class TenantShell extends StatefulWidget {
  const TenantShell({super.key});

  @override
  State<TenantShell> createState() => _TenantShellState();
}

class _TenantShellState extends State<TenantShell> {
  int _index = 0;

  void _refreshTimeline() {
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(timelineControllerProvider.notifier).refresh();
  }

  void _openRecentActivity() {
    setState(() => _index = 1);

    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(timelineControllerProvider.notifier).setStatus(null);
  }

  Future<void> _openLogIssue() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const TenantLogIssueScreen()));

    if (mounted) _refreshTimeline();
  }

  void _logout() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          TenantHomeScreen(onViewAllActivityPressed: _openRecentActivity),
          TenantTimelineScreen(
            onIssueTap: (issue) => openIssueDetails(
              context: context,
              issueId: issue.id,
              role: UserRole.tenant,
            ),
          ),
          TenantProfileScreen(onLogout: _logout),
        ],
      ),
      floatingActionButton: _index == 2
          ? null
          : LogIssueFab(onPressed: _openLogIssue),
      bottomNavigationBar: AppBottomNav(
        currentIndex: _index,
        onTabSelected: (i) {
          setState(() => _index = i);
          if (i == 1) _refreshTimeline();
        },
      ),
    );
  }
}
