import 'package:material_ui/material_ui.dart';

import '../../../../backend/models/enums.dart';

class MaintenanceRequest {
  final String id;
  final String tenantName;
  final String unitAndProperty;
  final String priority;
  final Urgency? urgency;
  final String title;
  final String description;
  final String avatarInitials;

  const MaintenanceRequest({
    required this.id,
    required this.tenantName,
    required this.unitAndProperty,
    required this.priority,
    this.urgency,
    required this.title,
    required this.description,
    required this.avatarInitials,
  });
}

class PendingRequestsSection extends StatelessWidget {
  final List<MaintenanceRequest> requests;
  final Set<String> processingRequestIds;
  final VoidCallback onViewAllPressed;
  final ValueChanged<MaintenanceRequest> onApprove;
  final ValueChanged<MaintenanceRequest> onDecline;

  const PendingRequestsSection({
    super.key,
    required this.requests,
    this.processingRequestIds = const <String>{},
    required this.onViewAllPressed,
    required this.onApprove,
    required this.onDecline,
  });

  static const Color _forestMid = Color(0xFF1F5634);
  static const Color _ink = Color(0xFF18221C);
  static const Color _secondary = Color(0xFF4E5D53);
  static const Color _line = Color(0xFFE2DFD5);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Pending Requests',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: _ink,
                ),
              ),
            ),
            TextButton(
              onPressed: onViewAllPressed,
              style: TextButton.styleFrom(
                foregroundColor: _forestMid,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'View All',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (requests.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _line),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  color: _forestMid,
                  size: 28,
                ),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'All caught up',
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: _ink,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'No pending repair requests right now.',
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 13.5,
                          color: _secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: requests.length,
            separatorBuilder: (_, _) => const SizedBox(height: 14),
            itemBuilder: (context, index) {
              final req = requests[index];
              return _RequestCard(
                request: req,
                isProcessing: processingRequestIds.contains(req.id),
                onApprove: () => onApprove(req),
                onDecline: () => onDecline(req),
              );
            },
          ),
      ],
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.isProcessing,
    required this.onApprove,
    required this.onDecline,
  });

  final MaintenanceRequest request;
  final bool isProcessing;
  final VoidCallback onApprove;
  final VoidCallback onDecline;

  static const Color _forestDark = Color(0xFF163B26);
  static const Color _forestSoft = Color(0xFFEAF3EC);
  static const Color _ink = Color(0xFF18221C);
  static const Color _secondary = Color(0xFF4E5D53);
  static const Color _line = Color(0xFFE2DFD5);

  @override
  Widget build(BuildContext context) {
    final (accent, icon) = switch (request.urgency) {
      Urgency.high => (
          const Color(0xFFB84A27),
          Icons.keyboard_double_arrow_up_rounded,
        ),
      Urgency.mid => (const Color(0xFFB87A00), Icons.remove_rounded),
      Urgency.low => (
          const Color(0xFF4F6B73),
          Icons.keyboard_double_arrow_down_rounded,
        ),
      null => (const Color(0xFFB87A00), Icons.remove_rounded),
    };

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 19,
                            backgroundColor: _forestSoft,
                            child: Text(
                              request.avatarInitials,
                              style: const TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: _forestDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  request.tenantName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: _ink,
                                  ),
                                ),
                                Text(
                                  request.unitAndProperty,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: _secondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(icon, size: 17, color: accent),
                              const SizedBox(width: 3),
                              Text(
                                request.priority,
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        request.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          color: _ink,
                        ),
                      ),
                      if (request.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          request.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 14,
                            height: 1.4,
                            color: _secondary,
                          ),
                        ),
                      ],
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: _line),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 42,
                              child: OutlinedButton(
                                onPressed: isProcessing ? null : onDecline,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: _secondary,
                                  side: const BorderSide(color: _line),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text(
                                  'Decline',
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: SizedBox(
                              height: 42,
                              child: FilledButton(
                                onPressed: isProcessing ? null : onApprove,
                                style: FilledButton.styleFrom(
                                  backgroundColor: _forestDark,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: isProcessing
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text(
                                        'Approve',
                                        style: TextStyle(
                                          fontFamily: 'Manrope',
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
