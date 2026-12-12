import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_bottom_nav.dart';
import '../auth/auth_screen.dart';
import '../home/landlord/landlord_home_screen.dart';

import '../issue_details/open_issue_details.dart';
import '../log_issue/log_issue.dart';
import '../profile/landlord/landlord_profile_screen.dart';
import '../timeline/landlord_timeline_screen.dart';
import '../timeline/state/timeline_controller.dart';
import '../../backend/models/enums.dart';

class LandlordShell extends StatefulWidget {
  const LandlordShell({super.key});

  @override
  State<LandlordShell> createState() => _LandlordShellState();
}

class _LandlordShellState extends State<LandlordShell> {
  int _index = 0;

  Future<List<RentalProperty>> _loadProperties() async => const [];

  void _refreshTimeline() {
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(timelineControllerProvider.notifier).refresh();
  }

  void _openPendingRequests() {
    setState(() => _index = 1);

    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(timelineControllerProvider.notifier).setStatus(IssueStatus.reported);
  }

  Future<void> _openLogIssue() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LandlordLogIssueScreen(loadProperties: _loadProperties),
      ),
    );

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
          LandlordHomeScreen(
            onProfilePressed: () => setState(() => _index = 2),
            onViewAllRequestsPressed: _openPendingRequests,
          ),
          LandlordTimelineScreen(
            onIssueTap: (issue) => openIssueDetails(
              context: context,
              issueId: issue.id,
              role: UserRole.landlord,
            ),
          ),
          LandlordProfileScreen(onLogout: _logout),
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
