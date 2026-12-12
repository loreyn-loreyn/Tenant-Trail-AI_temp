import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/tenant_trail_branding.dart';

class LandlordHeaderSection extends StatelessWidget {
  final String landlordName;
  final String? landlordFullName;
  final String? landlordAvatarUrl;
  final int totalUnits;
  final int openIssues;
  final VoidCallback onAddUnitPressed;
  final VoidCallback? onProfilePressed;

  const LandlordHeaderSection({
    super.key,
    this.landlordName = 'Sarah',
    this.landlordFullName,
    this.landlordAvatarUrl,
    required this.totalUnits,
    required this.openIssues,
    required this.onAddUnitPressed,
    this.onProfilePressed,
  });

  static const Color _forestDark = Color(0xFF163B26);
  static const Color _forestMid = Color(0xFF1F5634);
  static const Color _terracotta = Color(0xFFE07A5F);

  String get _initials {
    final source = (landlordFullName?.trim().isNotEmpty ?? false)
        ? landlordFullName!.trim()
        : landlordName.trim();
    final parts = source.split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'L';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  ImageProvider? get _avatarImage {
    final path = landlordAvatarUrl?.trim();
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return NetworkImage(path);
    }
    final file = File(path);
    if (file.existsSync()) {
      return FileImage(file);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final imageProvider = _avatarImage;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_forestDark, _forestMid],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const TenantTrailBranding(
                    logoSize: 36,
                    titleFontSize: 18,
                    horizontal: true,
                    showTitle: true,
                    showTagline: false,
                    lightOnDark: true,
                    logoSpacing: 10,
                  ),
                  GestureDetector(
                    onTap: onProfilePressed,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.4),
                          width: 1.5,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 19,
                        backgroundColor: Colors.white.withValues(alpha: 0.16),
                        backgroundImage: imageProvider,
                        child: imageProvider == null
                            ? Text(
                                _initials,
                                style: const TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              )
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              Text(
                'Welcome back',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.74),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Hello, $landlordName',
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  height: 1.15,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 20),

              Row(
                children: [
                  Expanded(
                    child: _KpiTile(
                      label: 'Total Units',
                      value: totalUnits.toString().padLeft(2, '0'),
                      icon: Icons.apartment_rounded,
                      accent: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _KpiTile(
                      label: 'Open Issues',
                      value: openIssues.toString().padLeft(2, '0'),
                      icon: Icons.build_circle_outlined,
                      accent: openIssues > 0 ? _terracotta : Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  onPressed: onAddUnitPressed,
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('Add New Unit'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: _forestDark,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accent.withValues(alpha: 0.9)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.78),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              height: 1.0,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}
