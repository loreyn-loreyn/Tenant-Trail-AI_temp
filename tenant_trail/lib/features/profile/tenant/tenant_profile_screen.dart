import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/models/backend_exception.dart';
import '../../../backend/models/profile_models.dart';
import '../../../backend/models/user_profile.dart';
import '../../../backend/providers.dart';
import '../../../core/widgets/tenant_trail_branding.dart';
import '../../auth/tenant_signup_screen.dart';

class TenantProfileScreen extends ConsumerStatefulWidget {
  const TenantProfileScreen({super.key, this.onLogout});

  final VoidCallback? onLogout;

  @override
  ConsumerState<TenantProfileScreen> createState() =>
      _TenantProfileScreenState();
}

class _TenantProfileScreenState extends ConsumerState<TenantProfileScreen> {
  static const Color _brandGreen = Color(0xFF236138);

  bool _isLoading = true;
  UserProfile? _profile;
  TenantUnitDetails? _unitDetails;
  bool _pushNotifications = true;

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
        profileRepo.getTenantUnitDetails(),
      ]);
      if (!mounted) return;
      final profile = results[0] as UserProfile?;
      final prefs = results[1] as NotificationPrefs;
      final details = results[2] as TenantUnitDetails?;
      setState(() {
        _profile = profile;
        _pushNotifications = prefs.push;
        _unitDetails = details;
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

  String _initialsFor(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'T';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  ImageProvider? get _avatarImage {
    final path = _profile?.avatarUrl?.trim();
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
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () async {
                    final newName = nameController.text.trim();
                    Navigator.pop(sheetContext);
                    if (newName.isEmpty) return;
                    try {
                      final updated = await ref
                          .read(profileRepositoryProvider)
                          .updateProfile(fullName: newName);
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

  Future<void> _togglePush(bool v) async {
    final previous = _pushNotifications;
    setState(() => _pushNotifications = v);
    try {
      await ref
          .read(profileRepositoryProvider)
          .updateNotificationPrefs(push: v);
    } on BackendException catch (e) {
      if (!mounted) return;
      setState(() => _pushNotifications = previous);
      _showSnack(e.message);
    }
  }

  Future<void> _confirmLeaveUnit() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Leave Unit?'),
        content: const Text(
          'You will be disconnected from this unit and will need a new invite code to rejoin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Leave Unit',
              style: TextStyle(color: Color(0xFFD9532F)),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(profileRepositoryProvider).leaveCurrentUnit();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const TenantSignupScreen()),
        (route) => false,
      );
    } on BackendException catch (e) {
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
    final tenantName = (_profile?.fullName.isNotEmpty ?? false)
        ? _profile!.fullName
        : 'Tenant';
    final tenantEmail = _profile?.email ?? '';
    final unitText = _unitDetails?.unit.unitNumber ?? 'No Active Unit';
    final addressText = _unitDetails?.unit.address ?? 'Not assigned';
    final landlordName = (_unitDetails?.landlord.fullName.isNotEmpty ?? false)
        ? _unitDetails!.landlord.fullName
        : 'Not assigned';

    const forestDark = Color(0xFF163B26);
    const forestMid = Color(0xFF1F5634);
    const forestSoft = Color(0xFFEAF3EC);
    const paper = Color(0xFFF6F5F0);
    const ink = Color(0xFF18221C);
    const secondary = Color(0xFF4E5D53);
    const line = Color(0xFFE2DFD5);
    final imageProvider = _avatarImage;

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
                                            backgroundImage: imageProvider,
                                            child: imageProvider == null
                                                ? Text(
                                                    _initialsFor(tenantName),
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
                                    tenantName,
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
                                    'Tenant',
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: forestMid,
                                    ),
                                  ),
                                  if (tenantEmail.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      tenantEmail,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontFamily: 'Manrope',
                                        fontSize: 14,
                                        color: secondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                            const Text(
                              'My Unit',
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _unitCard(
                              unit: unitText,
                              address: addressText,
                              landlordName: landlordName,
                              hasActiveUnit: _unitDetails != null,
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
                            _notificationCard(),
                            const SizedBox(height: 22),
                            _logoutButton(),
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

  Widget _unitCard({
    required String unit,
    required String address,
    required String landlordName,
    required bool hasActiveUnit,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          _infoRow(Icons.apartment_rounded, 'Unit', unit),
          const Divider(height: 24, color: Color(0xFFF1F5F9)),
          _infoRow(Icons.location_on_outlined, 'Address', address),
          const Divider(height: 24, color: Color(0xFFF1F5F9)),
          Row(
            children: [
              const Icon(
                Icons.person_outline_rounded,
                size: 22,
                color: Color(0xFF334155),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Landlord',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      landlordName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  ],
                ),
              ),
              if (hasActiveUnit)
                TextButton(
                  onPressed: _confirmLeaveUnit,
                  child: const Text(
                    'Leave unit',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFD9532F),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 22, color: const Color(0xFF334155)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1E293B),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _notificationCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2DFD5)),
      ),
      child: _switchTile(
        icon: Icons.notifications_none_rounded,
        title: 'Push Notifications',
        subtitle: 'Repair updates & schedule changes',
        value: _pushNotifications,
        onChanged: _togglePush,
      ),
    );
  }

  Widget _switchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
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

  Widget _logoutButton() {
    return SizedBox(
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
          side: const BorderSide(color: Color(0xFFE2DFD5)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}
