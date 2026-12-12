import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/models/backend_exception.dart';
import '../../../backend/models/profile_models.dart';
import '../../../backend/models/user_profile.dart';
import '../../../backend/providers.dart';
import '../../../core/widgets/tenant_trail_branding.dart';
import 'widgets/manage_units_section.dart';

class LandlordProfileScreen extends ConsumerStatefulWidget {
  const LandlordProfileScreen({super.key, this.onLogout});

  final VoidCallback? onLogout;

  @override
  ConsumerState<LandlordProfileScreen> createState() =>
      _LandlordProfileScreenState();
}

class _LandlordProfileScreenState extends ConsumerState<LandlordProfileScreen> {
  static const Color _brandGreen = Color(0xFF236138);
  static const String _defaultBio =
      'Managing property portfolios with transparency and care.';

  bool _isLoading = true;
  UserProfile? _profile;
  bool _pushNotifications = true;
  List<LandlordManagedUnit> _managedUnits = const [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final profileRepo = ref.read(profileRepositoryProvider);
    try {
      final results = await Future.wait([
        profileRepo.getCurrentProfile(),
        profileRepo.getNotificationPrefs(),
        profileRepo.listLandlordManagedUnits(),
      ]);
      if (!mounted) return;
      final profile = results[0] as UserProfile?;
      final prefs = results[1] as NotificationPrefs;
      final units = results[2] as List<LandlordManagedUnit>;
      setState(() {
        _profile = profile;
        _pushNotifications = prefs.push;
        _managedUnits = units;
        _isLoading = false;
      });
    } on BackendException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnack(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  List<ManagedUnit> get _uiUnits {
    return _managedUnits.map((item) {
      return ManagedUnit(
        id: item.unit.id,
        unitAndProperty: item.displayTitle,
        tenantLabel: item.tenantLabel,
        status: item.isActive ? UnitStatus.active : UnitStatus.pending,
      );
    }).toList();
  }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    try {
      final updated = await ref
          .read(profileRepositoryProvider)
          .updateProfile(avatarUrl: picked.path);
      if (!mounted) return;
      setState(() => _profile = updated);
      ref.invalidate(currentUserProfileProvider);
      _showSnack('Profile photo updated.');
    } on BackendException catch (e) {
      _showSnack(e.message);
    }
  }

  void _openEditProfileSheet() {
    final nameController = TextEditingController(
      text: _profile?.fullName ?? '',
    );
    final bioController = TextEditingController(
      text: _profile?.bio ?? _defaultBio,
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(sheetContext).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Edit Profile',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Full Name',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bioController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Tagline / Bio',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () async {
                    final newName = nameController.text.trim();
                    final newBio = bioController.text.trim();
                    Navigator.pop(sheetContext);
                    if (newName.isEmpty) return;
                    try {
                      final updated = await ref
                          .read(profileRepositoryProvider)
                          .updateProfile(fullName: newName, bio: newBio);
                      if (!mounted) return;
                      setState(() => _profile = updated);
                      ref.invalidate(currentUserProfileProvider);
                      _showSnack('Profile updated.');
                    } on BackendException catch (e) {
                      _showSnack(e.message);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _brandGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Save Profile',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _openEditUnitSheet(ManagedUnit uiUnit) {
    final existing = _managedUnits.firstWhere(
      (m) => m.unit.id == uiUnit.id,
      orElse: () => _managedUnits.first,
    );
    final unitNumberController = TextEditingController(
      text: existing.unit.unitNumber,
    );
    final nicknameController = TextEditingController(
      text: existing.unit.nickname ?? '',
    );
    final addressController = TextEditingController(
      text: existing.unit.address,
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(sheetContext).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Edit Unit',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: unitNumberController,
                decoration: InputDecoration(
                  labelText: 'Unit Number (e.g., Unit 4B)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nicknameController,
                decoration: InputDecoration(
                  labelText: 'Property / Nickname (Optional)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: addressController,
                decoration: InputDecoration(
                  labelText: 'Address',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () async {
                    final unitNumber = unitNumberController.text.trim();
                    final address = addressController.text.trim();
                    final nickname = nicknameController.text.trim();
                    Navigator.pop(sheetContext);
                    if (unitNumber.isEmpty || address.isEmpty) return;
                    try {
                      await ref
                          .read(profileRepositoryProvider)
                          .updateUnit(
                            unitId: existing.unit.id,
                            unitNumber: unitNumber,
                            address: address,
                            nickname: nickname,
                          );
                      await _loadData();
                      _showSnack('Unit updated.');
                    } on BackendException catch (e) {
                      _showSnack(e.message);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _brandGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Save Changes',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _handleRemoveUnit(ManagedUnit uiUnit) async {
    final isOccupied = uiUnit.status == UnitStatus.active;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isOccupied ? 'Remove Tenant?' : 'Delete Unit?'),
        content: Text(
          isOccupied
              ? 'This will remove ${uiUnit.tenantLabel} from ${uiUnit.unitAndProperty}.'
              : 'This will permanently delete ${uiUnit.unitAndProperty}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              isOccupied ? 'Remove' : 'Delete',
              style: const TextStyle(color: Color(0xFFD9532F)),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(profileRepositoryProvider).removeTenantOrUnit(uiUnit.id);
      await _loadData();
      _showSnack(
        isOccupied
            ? 'Removed tenant from ${uiUnit.unitAndProperty}.'
            : 'Deleted ${uiUnit.unitAndProperty}.',
      );
    } on BackendException catch (e) {
      _showSnack(e.message);
    }
  }

  Future<void> _handleResendAction(ManagedUnit uiUnit) async {
    if (uiUnit.status == UnitStatus.active) {
      _showSnack('${uiUnit.unitAndProperty} is already occupied.');
      return;
    }
    final target = _managedUnits.firstWhere(
      (m) => m.unit.id == uiUnit.id,
      orElse: () => _managedUnits.first,
    );
    final invite = target.pendingInvite;
    if (invite == null) {
      _showSnack('No pending invite found for ${uiUnit.unitAndProperty}.');
      return;
    }
    try {
      final resent = await ref
          .read(inviteRepositoryProvider)
          .resendInvite(invite.id);
      await _loadData();
      _showSnack('Invite resent! New code: ${resent.code}');
    } on BackendException catch (e) {
      _showSnack(e.message);
    }
  }

  Future<void> _togglePush(bool val) async {
    final previous = _pushNotifications;
    setState(() => _pushNotifications = val);
    try {
      await ref
          .read(profileRepositoryProvider)
          .updateNotificationPrefs(push: val);
    } on BackendException catch (e) {
      if (!mounted) return;
      setState(() => _pushNotifications = previous);
      _showSnack(e.message);
    }
  }

  Future<void> _handleLogout() async {
    try {
      await ref.read(authRepositoryProvider).signOut();
      if (!mounted) return;
      widget.onLogout?.call();
    } on BackendException catch (e) {
      _showSnack(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayName = (_profile?.fullName.isNotEmpty ?? false)
        ? _profile!.fullName
        : 'Landlord';
    final displayBio = (_profile?.bio?.trim().isNotEmpty ?? false)
        ? _profile!.bio!.trim()
        : _defaultBio;

    const forestDark = Color(0xFF163B26);
    const forestMid = Color(0xFF1F5634);
    const forestSoft = Color(0xFFEAF3EC);
    const paper = Color(0xFFF6F5F0);
    const ink = Color(0xFF18221C);
    const secondary = Color(0xFF4E5D53);
    const line = Color(0xFFE2DFD5);

    final avatarPath = _profile?.avatarUrl?.trim();
    ImageProvider? avatarImage;
    if (avatarPath != null && avatarPath.isNotEmpty) {
      if (avatarPath.startsWith('http://') ||
          avatarPath.startsWith('https://')) {
        avatarImage = NetworkImage(avatarPath);
      } else {
        final f = File(avatarPath);
        if (f.existsSync()) avatarImage = FileImage(f);
      }
    }

    String initialsFor(String name) {
      final parts = name.trim().split(RegExp(r'\s+'));
      if (parts.isEmpty || parts.first.isEmpty) return 'L';
      if (parts.length == 1) return parts.first[0].toUpperCase();
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }

    return Scaffold(
      backgroundColor: paper,
      body: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [forestDark, forestMid],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 16, 12),
                child: Row(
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
                    TextButton.icon(
                      onPressed: _openEditProfileSheet,
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 16,
                        color: Colors.white,
                      ),
                      label: const Text(
                        'Edit',
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.14),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: forestDark),
                  )
                : RefreshIndicator(
                    color: forestDark,
                    onRefresh: _loadData,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 110),
                      child: Stack(
                        children: [
                          Container(
                            height: 92,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [forestDark, forestMid],
                              ),
                              borderRadius: BorderRadius.vertical(
                                bottom: Radius.circular(32),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.fromLTRB(
                                    24,
                                    28,
                                    24,
                                    24,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(color: line),
                                    boxShadow: [
                                      BoxShadow(
                                        color: forestDark.withValues(
                                          alpha: 0.08,
                                        ),
                                        blurRadius: 20,
                                        offset: const Offset(0, 8),
                                      ),
                                    ],
                                  ),
                              child: Column(
                                children: [
                                  GestureDetector(
                                    onTap: _pickAvatar,
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(3),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: forestMid
                                                  .withValues(alpha: 0.25),
                                              width: 2,
                                            ),
                                          ),
                                          child: CircleAvatar(
                                            radius: 42,
                                            backgroundColor: forestSoft,
                                            backgroundImage: avatarImage,
                                            child: avatarImage == null
                                                ? Text(
                                                    initialsFor(displayName),
                                                    style: const TextStyle(
                                                      fontFamily: 'Manrope',
                                                      fontSize: 28,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: forestDark,
                                                    ),
                                                  )
                                                : null,
                                          ),
                                        ),
                                        Positioned(
                                          right: -2,
                                          bottom: -2,
                                          child: Container(
                                            width: 30,
                                            height: 30,
                                            decoration: BoxDecoration(
                                              color: forestDark,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: Colors.white,
                                                width: 2.4,
                                              ),
                                            ),
                                            child: const Icon(
                                              Icons.camera_alt_rounded,
                                              size: 14,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    displayName,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontFamily: 'Manrope',
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.3,
                                      color: ink,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Landlord',
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: forestMid,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    displayBio,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontFamily: 'Manrope',
                                      fontSize: 14,
                                      height: 1.5,
                                      color: secondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                            if (_uiUnits.isEmpty) ...[
                              const Text(
                                'Manage Units',
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: line),
                                ),
                                child: const Text(
                                  'No units yet. Add a unit from your dashboard to manage tenants here.',
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 14.5,
                                    height: 1.45,
                                    color: secondary,
                                  ),
                                ),
                              ),
                            ] else
                              ManageUnitsSection(
                                units: _uiUnits,
                                onEditUnit: _openEditUnitSheet,
                                onRemoveUnit: _handleRemoveUnit,
                                onResendAction: _handleResendAction,
                              ),
                            const SizedBox(height: 24),
                            const Text(
                              'Notifications',
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: line),
                              ),
                              child: _NotificationTile(
                                icon: Icons.notifications_none_rounded,
                                title: 'Push Notifications',
                                subtitle: 'Maintenance alerts & updates',
                                value: _pushNotifications,
                                onChanged: _togglePush,
                              ),
                            ),
                            const SizedBox(height: 22),
                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: OutlinedButton.icon(
                                onPressed: _handleLogout,
                                icon: const Icon(
                                  Icons.logout_rounded,
                                  color: Color(0xFFC83E3B),
                                  size: 20,
                                ),
                                label: const Text(
                                  'Log out',
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFC83E3B),
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  side: const BorderSide(color: line),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _NotificationTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  static const Color _brandGreen = Color(0xFF236138);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF334155), size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeTrackColor: _brandGreen,
            activeThumbColor: Colors.white,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
