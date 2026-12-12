import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../backend/models/backend_exception.dart';
import '../../backend/models/enums.dart';
import '../../backend/providers.dart';
import '../home/landlord/landlord_home_provider.dart';
import '../home/tenant/tenant_home_provider.dart';
import 'auth_screen.dart';
import 'landlord_signup_screen.dart';
import 'tenant_signup_screen.dart';
import 'widgets/auth_progress_trail.dart';

class ChooseRoleScreen extends ConsumerStatefulWidget {
  const ChooseRoleScreen({super.key});

  @override
  ConsumerState<ChooseRoleScreen> createState() => _ChooseRoleScreenState();
}

class _ChooseRoleScreenState extends ConsumerState<ChooseRoleScreen> {
  static const Color _forestDark = Color(0xFF163B26);
  static const Color _forestMid = Color(0xFF1F5634);
  static const Color _forestSoft = Color(0xFFEAF3EC);
  static const Color _paper = Color(0xFFF6F5F0);
  static const Color _ink = Color(0xFF18221C);
  static const Color _secondary = Color(0xFF4E5D53);
  static const Color _line = Color(0xFFE2DFD5);

  bool _isSaving = false;

  Future<void> _selectRole(UserRole role) async {
    if (_isSaving) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Continue as ${role.label}?',
          style: const TextStyle(
            fontFamily: 'Manrope',
            fontWeight: FontWeight.w800,
            fontSize: 20,
            color: _ink,
          ),
        ),
        content: const Text(
          'Your account role is permanent and cannot be changed later.',
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 15,
            color: _secondary,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Cancel',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w600,
                fontSize: 15,
                color: _secondary,
              ),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: _forestDark,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Confirm ${role.label}',
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isSaving = true);
    try {
      await ref.read(authRepositoryProvider).setRole(role);
      if (!mounted) return;
      ref.invalidate(currentUserProfileProvider);
      ref.invalidate(landlordHomeProvider);
      ref.invalidate(tenantHomeProvider);
      final Widget nextScreen = role == UserRole.landlord
          ? const LandlordSignupScreen()
          : const TenantSignupScreen();
      Navigator.push(context, MaterialPageRoute(builder: (_) => nextScreen));
    } on BackendException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save your role. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _handleBack() async {
    if (_isSaving) return;
    await ref.read(authRepositoryProvider).signOut();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const AuthScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _forestDark,
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_forestDark, _forestMid],
                stops: [0.0, 0.42],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 24, 26),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconButton(
                          onPressed: _handleBack,
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.only(left: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Choose your role',
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontWeight: FontWeight.w800,
                                  fontSize: 28,
                                  height: 1.15,
                                  letterSpacing: -0.5,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                "Select how you'll be using Tenant Trail.",
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontWeight: FontWeight.w500,
                                  fontSize: 15,
                                  height: 1.4,
                                  color: Colors.white.withValues(alpha: 0.78),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        color: _paper,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(32),
                        ),
                      ),
                      child: Column(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(22, 24, 22, 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildRoleCard(
                                    title: 'Landlord',
                                    description:
                                        'Manage rental units and coordinate repairs with your tenants.',
                                    highlights: const [
                                      'Create units & send 6-digit invite codes',
                                      'Schedule, track & resolve repair reports',
                                    ],
                                    icon: Icons.apartment_rounded,
                                    onTap: () => _selectRole(UserRole.landlord),
                                  ),
                                  const SizedBox(height: 16),
                                  _buildRoleCard(
                                    title: 'Tenant',
                                    description:
                                        'Document maintenance concerns and track every repair update.',
                                    highlights: const [
                                      'Join your unit with an invite code',
                                      'Report issues with photos & schedules',
                                    ],
                                    icon: Icons.vpn_key_rounded,
                                    onTap: () => _selectRole(UserRole.tenant),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SafeArea(
                            top: false,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(24, 10, 24, 24),
                              child: Center(
                                child: AuthProgressTrail(currentStep: 2),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_isSaving)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.2),
                child: const Center(
                  child: CircularProgressIndicator(color: _forestDark),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRoleCard({
    required String title,
    required String description,
    required List<String> highlights,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: _isSaving ? null : onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _line, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: _forestSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, size: 26, color: _forestDark),
                  ),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: _paper,
                      shape: BoxShape.circle,
                      border: Border.all(color: _line),
                    ),
                    child: const Icon(
                      Icons.arrow_forward_rounded,
                      size: 17,
                      color: _forestDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w800,
                  fontSize: 21,
                  letterSpacing: -0.3,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                  height: 1.4,
                  color: _secondary,
                ),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < highlights.length; i++) ...[
                if (i > 0) const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: _forestMid,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        highlights[i],
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                          color: _ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
