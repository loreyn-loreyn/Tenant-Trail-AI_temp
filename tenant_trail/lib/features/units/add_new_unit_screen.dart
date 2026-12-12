import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../backend/models/backend_exception.dart';
import '../../backend/models/invite.dart';
import '../../backend/providers.dart';
import '../home/landlord/landlord_home_provider.dart';

class AddNewUnitScreen extends ConsumerStatefulWidget {
  const AddNewUnitScreen({super.key});

  @override
  ConsumerState<AddNewUnitScreen> createState() => _AddNewUnitScreenState();
}

class _AddNewUnitScreenState extends ConsumerState<AddNewUnitScreen> {
  final _formKey = GlobalKey<FormState>();

  final _addressController = TextEditingController();
  final _unitNumberController = TextEditingController();
  final _nicknameController = TextEditingController();
  final _emailController = TextEditingController();

  bool _isSubmitting = false;
  String? _createdUnitId;

  static const _forestDark = Color(0xFF163B26);
  static const _forestMid = Color(0xFF1F5634);
  static const _forestSoft = Color(0xFFEAF3EC);
  static const _paper = Color(0xFFF6F5F0);
  static const _ink = Color(0xFF18221C);
  static const _secondary = Color(0xFF4E5D53);
  static const _muted = Color(0xFF7A877F);
  static const _line = Color(0xFFE2DFD5);
  static const _errorColor = Color(0xFFC83E3B);

  @override
  void dispose() {
    _addressController.dispose();
    _unitNumberController.dispose();
    _nicknameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _isSubmitting = true);

    final address = _addressController.text.trim();
    final unitNumber = _unitNumberController.text.trim();
    final nickname = _nicknameController.text.trim();
    final tenantEmail = _emailController.text.trim().toLowerCase();

    try {
      final unitRepository = ref.read(unitRepositoryProvider);
      final inviteRepository = ref.read(inviteRepositoryProvider);

      if (_createdUnitId == null) {
        final unit = await unitRepository.createUnit(
          address: address,
          unitNumber: unitNumber,
          nickname: nickname.isEmpty ? null : nickname,
        );
        _createdUnitId = unit.id;
        if (!mounted) return;
        ref.invalidate(landlordHomeProvider);
      }

      if (!mounted) return;

      final invite = await inviteRepository.createInvite(
        unitId: _createdUnitId!,
        tenantEmail: tenantEmail,
      );

      if (!mounted) return;
      ref.invalidate(landlordHomeProvider);

      await _showInviteDialog(invite);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on BackendException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _createdUnitId == null
                ? error.message
                : 'Unit created, but invitation failed. '
                    '${error.message} Please retry.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _createdUnitId == null
                ? 'Unable to create unit. Please try again.'
                : 'Unit created, but invitation failed. Please retry.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String _formatExpiry(DateTime timestamp) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final date = timestamp.toLocal();
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  Future<void> _showInviteDialog(Invite invite) async {
    final expiryDate = _formatExpiry(invite.expiresAt);
    bool isCopied = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return PopScope(
          canPop: false,
          child: StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                backgroundColor: Colors.white,
                surfaceTintColor: Colors.transparent,
                insetPadding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 24,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                contentPadding: const EdgeInsets.all(24),
                scrollable: true,
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: const BoxDecoration(
                        color: _forestSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 32,
                        color: _forestDark,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Unit Created',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Share this 6-digit code with your tenant so they can join this unit.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 14,
                        height: 1.5,
                        color: _secondary,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 18,
                      ),
                      decoration: BoxDecoration(
                        color: _paper,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _line),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'Invitation code',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: _secondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SelectableText(
                            invite.code,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 6,
                              color: _forestDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.mail_outline_rounded,
                          size: 15,
                          color: _secondary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            invite.tenantEmail,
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
                    const SizedBox(height: 4),
                    Text(
                      'Expires $expiryDate',
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 12.5,
                        color: _muted,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: invite.code),
                          );
                          setDialogState(() => isCopied = true);
                        },
                        icon: Icon(
                          isCopied
                              ? Icons.check_rounded
                              : Icons.copy_outlined,
                          size: 18,
                          color: _forestDark,
                        ),
                        label: Text(
                          isCopied ? 'Code Copied' : 'Copy Invite Code',
                          style: const TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: _forestDark,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: _line, width: 1.3),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        style: FilledButton.styleFrom(
                          backgroundColor: _forestDark,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Done',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _forestDark,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_forestDark, _forestMid],
            stops: [0.0, 0.4],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Add New Unit',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              height: 1.15,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Create a unit and generate a 6-digit invite code for your tenant.',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 14.5,
                              height: 1.4,
                              fontWeight: FontWeight.w500,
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
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 24, 22, 32),
                    child: SafeArea(
                      top: false,
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildField(
                              label: 'Property address',
                              hint: '123 Serenity Lane, Oak Creek',
                              controller: _addressController,
                              icon: Icons.location_on_outlined,
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                      ? 'Please enter the property address.'
                                      : null,
                            ),
                            const SizedBox(height: 16),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _buildField(
                                    label: 'Unit number',
                                    hint: 'Unit 4B',
                                    controller: _unitNumberController,
                                    validator: (v) =>
                                        (v == null || v.trim().isEmpty)
                                            ? 'Required'
                                            : null,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildField(
                                    label: 'Nickname (optional)',
                                    hint: 'Sunset Heights',
                                    controller: _nicknameController,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            _buildField(
                              label: 'Tenant email',
                              hint: 'tenant@example.com',
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              icon: Icons.mail_outline_rounded,
                              validator: (v) {
                                final text = v?.trim() ?? '';
                                if (text.isEmpty || !text.contains('@')) {
                                  return 'Please enter a valid tenant email.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 18),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: _forestSoft,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.vpn_key_outlined,
                                    size: 20,
                                    color: _forestDark,
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'A unique 6-digit invite code will be generated so only your designated tenant can join this unit.',
                                      style: TextStyle(
                                        fontFamily: 'Manrope',
                                        fontSize: 13.5,
                                        height: 1.45,
                                        fontWeight: FontWeight.w500,
                                        color: _secondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: FilledButton.icon(
                                onPressed: _isSubmitting ? null : _submit,
                                icon: _isSubmitting
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.vpn_key_rounded,
                                        size: 19,
                                      ),
                                label: Text(
                                  _isSubmitting
                                      ? 'Generating...'
                                      : 'Generate Invite Code',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: _forestDark,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor:
                                      _forestDark.withValues(alpha: 0.55),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  textStyle: const TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required String label,
    required String hint,
    required TextEditingController controller,
    TextInputType? keyboardType,
    IconData? icon,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Manrope',
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
            color: _ink,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          enabled: !_isSubmitting,
          keyboardType: keyboardType,
          validator: validator,
          style: const TextStyle(
            fontFamily: 'Manrope',
            fontWeight: FontWeight.w500,
            fontSize: 15.5,
            color: _ink,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontFamily: 'Manrope',
              fontSize: 15,
              color: _muted,
            ),
            filled: true,
            fillColor: Colors.white,
            suffixIcon: icon != null
                ? Icon(icon, size: 20, color: _muted)
                : null,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _line, width: 1.2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _forestMid, width: 1.6),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _errorColor, width: 1.2),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _errorColor, width: 1.6),
            ),
          ),
        ),
      ],
    );
  }
}
