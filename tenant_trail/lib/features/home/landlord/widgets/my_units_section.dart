import 'package:material_ui/material_ui.dart';

enum UnitFilter { all, withOpenIssues, noOpenIssues }

enum TenancyStatus { occupied, pendingInvite, vacant, unknown }

class PropertyUnit {
  final String id;
  final String name;
  final String? unitNumber;
  final String? nickname;
  final String address;
  final String imagePath;
  final int? tenantCount;
  final int openIssues;
  final TenancyStatus tenancyStatus;

  const PropertyUnit({
    required this.id,
    required this.name,
    this.unitNumber,
    this.nickname,
    required this.address,
    required this.imagePath,
    required this.tenantCount,
    required this.openIssues,
    this.tenancyStatus = TenancyStatus.unknown,
  });
}

class MyUnitsSection extends StatelessWidget {
  final List<PropertyUnit> units;
  final VoidCallback onFilterPressed;
  final ValueChanged<PropertyUnit> onUnitPressed;
  final bool isFiltered;

  const MyUnitsSection({
    super.key,
    required this.units,
    required this.onFilterPressed,
    required this.onUnitPressed,
    this.isFiltered = false,
  });

  static const Color _forestDark = Color(0xFF163B26);
  static const Color _forestSoft = Color(0xFFEAF3EC);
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
            Expanded(
              child: Row(
                children: [
                  const Text(
                    'My Units',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '(${units.length})',
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _secondary,
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: onFilterPressed,
              icon: Icon(
                Icons.tune_rounded,
                size: 17,
                color: isFiltered ? _forestDark : _secondary,
              ),
              label: Text(
                isFiltered ? 'Filtered' : 'Filter',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: isFiltered ? _forestDark : _secondary,
                ),
              ),
              style: TextButton.styleFrom(
                backgroundColor: isFiltered ? _forestSoft : Colors.white,
                side: BorderSide(color: isFiltered ? _forestDark : _line),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (units.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _line),
            ),
            child: Center(
              child: Text(
                isFiltered
                    ? 'No units match the selected filter.'
                    : 'No units added yet.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 14.5,
                  color: _secondary,
                ),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: units.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final unit = units[index];
              return _UnitDirectoryCard(
                unit: unit,
                onTap: () => onUnitPressed(unit),
              );
            },
          ),
      ],
    );
  }
}

class _UnitDirectoryCard extends StatelessWidget {
  const _UnitDirectoryCard({required this.unit, required this.onTap});

  final PropertyUnit unit;
  final VoidCallback onTap;

  static const Color _forestMid = Color(0xFF1F5634);
  static const Color _ochre = Color(0xFFB87A00);
  static const Color _terracotta = Color(0xFFB84A27);
  static const Color _slate = Color(0xFF4F6B73);
  static const Color _ink = Color(0xFF18221C);
  static const Color _secondary = Color(0xFF4E5D53);
  static const Color _line = Color(0xFFE2DFD5);

  @override
  Widget build(BuildContext context) {
    final (statusLabel, statusColor, unitIcon) = switch (unit.tenancyStatus) {
      TenancyStatus.occupied => (
          'Active',
          _forestMid,
          Icons.home_work_outlined,
        ),
      TenancyStatus.pendingInvite => (
          'Pending Invite',
          _ochre,
          Icons.home_work_outlined,
        ),
      TenancyStatus.vacant => (
          'Vacant',
          _slate,
          Icons.meeting_room_outlined,
        ),
      TenancyStatus.unknown => (
          'Active',
          _forestMid,
          Icons.home_work_outlined,
        ),
    };

    final title = (unit.unitNumber?.trim().isNotEmpty ?? false)
        ? unit.unitNumber!.trim()
        : unit.name;
    final nickname = unit.nickname?.trim();

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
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
                  Container(width: 4, color: statusColor),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 14, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  unitIcon,
                                  size: 24,
                                  color: statusColor,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            nickname != null &&
                                                    nickname.isNotEmpty
                                                ? '$title · $nickname'
                                                : title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontFamily: 'Manrope',
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.2,
                                              color: _ink,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.location_on_outlined,
                                          size: 14,
                                          color: _secondary,
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            unit.address,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontFamily: 'Manrope',
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w500,
                                              color: _secondary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 22,
                                color: _secondary,
                              ),
                            ],
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Divider(height: 1, color: _line),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: statusColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    statusLabel,
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: statusColor,
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    unit.openIssues > 0
                                        ? Icons.error_outline_rounded
                                        : Icons.check_circle_outline_rounded,
                                    size: 16,
                                    color: unit.openIssues > 0
                                        ? _terracotta
                                        : _forestMid,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    unit.openIssues > 0
                                        ? '${unit.openIssues} Open ${unit.openIssues == 1 ? 'Issue' : 'Issues'}'
                                        : 'No Open Issues',
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: unit.openIssues > 0
                                          ? _terracotta
                                          : _forestMid,
                                    ),
                                  ),
                                ],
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
        ),
      ),
    );
  }
}
