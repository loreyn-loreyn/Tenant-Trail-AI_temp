import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

enum LegalDocumentType { termsOfService, privacyPolicy }

class _LegalSection {
  const _LegalSection({required this.heading, required this.body});

  final String heading;
  final String body;
}

class _LegalTheme {
  const _LegalTheme._();

  static const Color surface = Color(0xFFF6F5F0);
  static const Color cardFill = Color(0xFFFFFFFF);
  static const Color green = Color(0xFF163B26);
  static const Color darkGreen = Color(0xFF163B26);
  static const Color bodyText = Color(0xFF18221C);
  static const Color subtitleText = Color(0xFF4E5D53);
  static const Color border = Color(0xFFE2DFD5);
}

const List<_LegalSection> _termsSections = [
  _LegalSection(
    heading: '1. Acceptance of Terms',
    body:
        'By creating an account or using Tenant Trail, you agree to be bound by '
        'these Terms of Service and our Privacy Policy. If you do not agree to '
        'these terms, please do not register for or use the application.',
  ),
  _LegalSection(
    heading: '2. Account Roles & Eligibility',
    body:
        'Tenant Trail supports two account roles: Landlord and Tenant. You must '
        'provide accurate registration information, keep your login credentials '
        'secure, and choose the role that matches your actual relationship to '
        'the rental unit. Once selected, your account role is locked to protect '
        'unit access and maintenance records.',
  ),
  _LegalSection(
    heading: '3. Unit Invitations & Access',
    body:
        'Landlords are responsible for creating accurate unit details and '
        'sending 6-digit invite codes only to authorized tenants. Tenants may '
        'only redeem invite codes issued to their own email address. Unauthorized '
        'sharing or misuse of invite codes is prohibited.',
  ),
  _LegalSection(
    heading: '4. Maintenance Reports & Photo Evidence',
    body:
        'Users may submit maintenance issue reports, status updates, scheduling '
        'proposals, notes, and photo evidence related to their rental unit. You '
        'agree to upload only relevant, lawful content and never post abusive, '
        'fraudulent, or infringing material.',
  ),
  _LegalSection(
    heading: '5. Communication & Scheduling',
    body:
        'Tenant Trail provides a shared record ("trail") of maintenance '
        'requests, appointments, and resolutions between landlords and tenants. '
        'Tenant Trail is a documentation and coordination platform and is not a '
        'party to any lease agreement or repair contract.',
  ),
  _LegalSection(
    heading: '6. Service Availability & Updates',
    body:
        'We may update, improve, or temporarily suspend parts of the service '
        'for maintenance or security upgrades. Continued use of Tenant Trail '
        'after updates constitutes acceptance of the revised Terms.',
  ),
  _LegalSection(
    heading: '7. Termination',
    body:
        'You may stop using Tenant Trail at any time. We reserve the right to '
        'suspend or terminate accounts that violate these Terms or compromise '
        'the security of other users.',
  ),
];

const List<_LegalSection> _privacySections = [
  _LegalSection(
    heading: '1. Information We Collect',
    body:
        'When you use Tenant Trail, we collect the information you provide '
        'directly: your full name, email address, account role (Landlord or '
        'Tenant), optional profile avatar, rental unit details, maintenance '
        'issue descriptions, notes, schedules, and uploaded issue photos.',
  ),
  _LegalSection(
    heading: '2. How We Use Your Information',
    body:
        'We use your information strictly to authenticate your account, link '
        'tenants to their landlord\'s rental unit via invite codes, display '
        'maintenance timelines and status updates, store photo evidence '
        'securely, and deliver password-reset or notification preferences.',
  ),
  _LegalSection(
    heading: '3. Data Sharing & Unit Visibility',
    body:
        'Tenant Trail enforces strict row-level security. Tenants can only view '
        'units and maintenance issues belonging to their active unit membership. '
        'Landlords can only view units and issues they own. Draft issues are '
        'visible only to their author. We never sell your personal information '
        'to third parties.',
  ),
  _LegalSection(
    heading: '4. Storage & Security',
    body:
        'Account credentials, database records, and uploaded photos are stored '
        'using Supabase cloud infrastructure with access controls and private '
        'storage buckets for issue photos accessed via time-limited signed URLs.',
  ),
  _LegalSection(
    heading: '5. Third-Party Sign-In',
    body:
        'If you choose to sign in with Google, we receive your Google account\'s '
        'name, email address, and authentication token solely to verify your '
        'identity and create or access your Tenant Trail profile.',
  ),
  _LegalSection(
    heading: '6. Your Rights & Controls',
    body:
        'You may update your profile details and notification preferences inside '
        'the app, leave an assigned unit, or request deletion of your account '
        'and associated personal data by contacting the Tenant Trail team.',
  ),
  _LegalSection(
    heading: '7. Policy Updates',
    body:
        'We may update this Privacy Policy from time to time to reflect app '
        'improvements or legal requirements. Significant changes will be '
        'reflected by the updated effective date shown at the top of this policy.',
  ),
];

Future<void> showLegalDocumentSheet(
  BuildContext context,
  LegalDocumentType type,
) {
  final isTerms = type == LegalDocumentType.termsOfService;
  final title = isTerms ? 'Terms of Service' : 'Privacy Policy';
  final sections = isTerms ? _termsSections : _privacySections;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return DraggableScrollableSheet(
        initialChildSize: 0.82,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        expand: false,
        builder: (context, scrollController) {
          return Container(
            decoration: const BoxDecoration(
              color: _LegalTheme.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _LegalTheme.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 18, 16, 12),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: _LegalTheme.green.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            isTerms
                                ? Icons.description_outlined
                                : Icons.privacy_tip_outlined,
                            color: _LegalTheme.darkGreen,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  fontFamily: 'Manrope',
                                  fontWeight: FontWeight.w800,
                                  fontSize: 20,
                                  color: _LegalTheme.darkGreen,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Tenant Trail • Effective December 2026',
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontWeight: FontWeight.w500,
                                  fontSize: 11,
                                  color: _LegalTheme.subtitleText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(
                            Icons.close,
                            color: _LegalTheme.bodyText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: 1,
                    color: _LegalTheme.border.withValues(alpha: 0.5),
                  ),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                      itemCount: sections.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        final section = sections[index];
                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: _LegalTheme.cardFill.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _LegalTheme.border.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                section.heading,
                                style: const TextStyle(
                                  fontFamily: 'Manrope',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: _LegalTheme.darkGreen,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                section.body,
                                style: const TextStyle(
                                  fontFamily: 'Manrope',
                                  fontWeight: FontWeight.w400,
                                  fontSize: 13,
                                  height: 1.55,
                                  color: _LegalTheme.bodyText,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                    child: SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _LegalTheme.green,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(48),
                          ),
                        ),
                        child: const Text(
                          'Close',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

Future<bool> showSignUpLegalConsentDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => const _SignUpLegalConsentDialog(),
  );
  return result == true;
}

class _SignUpLegalConsentDialog extends StatefulWidget {
  const _SignUpLegalConsentDialog();

  @override
  State<_SignUpLegalConsentDialog> createState() =>
      _SignUpLegalConsentDialogState();
}

class _SignUpLegalConsentDialogState extends State<_SignUpLegalConsentDialog> {
  bool _accepted = false;
  late final TapGestureRecognizer _termsRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

  @override
  void initState() {
    super.initState();
    _termsRecognizer = TapGestureRecognizer()
      ..onTap = () =>
          showLegalDocumentSheet(context, LegalDocumentType.termsOfService);
    _privacyRecognizer = TapGestureRecognizer()
      ..onTap = () =>
          showLegalDocumentSheet(context, LegalDocumentType.privacyPolicy);
  }

  @override
  void dispose() {
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const forestDark = Color(0xFF163B26);
    const forestMid = Color(0xFF1F5634);
    const forestSoft = Color(0xFFEAF3EC);
    const paper = Color(0xFFF6F5F0);
    const ink = Color(0xFF18221C);
    const secondary = Color(0xFF4E5D53);
    const line = Color(0xFFE2DFD5);

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 26, 24, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Review & Accept',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w800,
                    fontSize: 22,
                    letterSpacing: -0.3,
                    color: ink,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'One quick step before setting up your account.',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                    color: secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Before creating your account and choosing your role, please review and accept our legal policies.',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w400,
                fontSize: 14,
                height: 1.5,
                color: secondary,
              ),
            ),
            const SizedBox(height: 18),
            Container(
              decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: line),
              ),
              child: Column(
                children: [
                  _PolicyListRow(
                    icon: Icons.description_outlined,
                    label: 'Terms of Service',
                    onTap: () => showLegalDocumentSheet(
                      context,
                      LegalDocumentType.termsOfService,
                    ),
                  ),
                  const Divider(height: 1, indent: 48, endIndent: 14, color: line),
                  _PolicyListRow(
                    icon: Icons.privacy_tip_outlined,
                    label: 'Privacy Policy',
                    onTap: () => showLegalDocumentSheet(
                      context,
                      LegalDocumentType.privacyPolicy,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: () => setState(() => _accepted = !_accepted),
              borderRadius: BorderRadius.circular(14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: _accepted ? forestSoft : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _accepted ? forestMid : line,
                    width: _accepted ? 1.5 : 1.2,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Checkbox(
                        value: _accepted,
                        onChanged: (value) =>
                            setState(() => _accepted = value ?? false),
                        activeColor: forestDark,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: RichText(
                        text: TextSpan(
                          style: const TextStyle(
                            fontFamily: 'Manrope',
                            fontWeight: FontWeight.w500,
                            fontSize: 13.5,
                            height: 1.45,
                            color: ink,
                          ),
                          children: [
                            const TextSpan(
                              text: 'I have read and agree to the ',
                            ),
                            TextSpan(
                              text: 'Terms of Service',
                              recognizer: _termsRecognizer,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: forestMid,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                            const TextSpan(text: ' and '),
                            TextSpan(
                              text: 'Privacy Policy',
                              recognizer: _privacyRecognizer,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: forestMid,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                            const TextSpan(text: '.'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _accepted
                    ? () => Navigator.pop(context, true)
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: forestDark,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: forestDark.withValues(alpha: 0.35),
                  disabledForegroundColor: Colors.white.withValues(alpha: 0.85),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Accept & Continue',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w700,
                    fontSize: 15.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text(
                  'Decline',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                    color: secondary,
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

class _PolicyListRow extends StatelessWidget {
  const _PolicyListRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 20, color: const Color(0xFF163B26)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                  color: Color(0xFF18221C),
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: Color(0xFF4E5D53),
            ),
          ],
        ),
      ),
    );
  }
}
