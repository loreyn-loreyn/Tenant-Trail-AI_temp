import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../backend/models/backend_exception.dart';
import '../../backend/providers.dart';
import '../shell/tenant_shell.dart';
import 'auth_screen.dart';
import 'widgets/auth_progress_trail.dart';

class TenantSignupScreen extends ConsumerStatefulWidget {
  const TenantSignupScreen({super.key});

  @override
  ConsumerState<TenantSignupScreen> createState() => _TenantSignupScreenState();
}

class _TenantSignupScreenState extends ConsumerState<TenantSignupScreen> {
  final TextEditingController _codeController = TextEditingController();
  final FocusNode _codeFocusNode = FocusNode();

  String? _errorMessage;
  bool _isSubmitting = false;

  static const Color _forestDark = Color(0xFF163B26);
  static const Color _forestMid = Color(0xFF1F5634);
  static const Color _paper = Color(0xFFF6F5F0);
  static const Color _ink = Color(0xFF18221C);
  static const Color _secondary = Color(0xFF4E5D53);
  static const Color _line = Color(0xFFE2DFD5);
  static const Color _errorColor = Color(0xFFC83E3B);

  @override
  void initState() {
    super.initState();
    _codeFocusNode.addListener(_onCodeChanged);
    _codeController.addListener(_onCodeChanged);
  }

  void _onCodeChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _codeFocusNode.removeListener(_onCodeChanged);
    _codeController.removeListener(_onCodeChanged);
    _codeFocusNode.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _joinUnit() async {
    if (_isSubmitting) return;

    final code = _codeController.text.trim();

    if (code.length != 6) {
      setState(() {
        _errorMessage = 'Please enter a valid 6-digit code.';
      });
      _codeFocusNode.requestFocus();
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ref.read(inviteRepositoryProvider).redeemCode(code);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const TenantShell()),
        (route) => false,
      );
    } on BackendException catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not verify code. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showCodeHelp() {
    const helpText =
        'Ask your landlord for the 6-digit invitation '
        'code for your rental unit. You will need this '
        'code to join your unit on Tenant Trail.';

    showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text(
            "Don't have a code?",
            style: TextStyle(
              fontFamily: 'Manrope',
              fontWeight: FontWeight.w800,
              fontSize: 20,
              color: _ink,
            ),
          ),
          content: const Text(
            helpText,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 15,
              color: _secondary,
              height: 1.5,
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              style: FilledButton.styleFrom(
                backgroundColor: _forestDark,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Got it',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _handleBack() async {
    if (_isSubmitting) return;
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
      return;
    }
    await ref.read(authRepositoryProvider).signOut();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen(initialIsSignUp: false)),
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
                            'Join your unit',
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
                            'Enter the 6-digit invite code shared by your landlord.',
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
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Invitation code',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 12),
                          GestureDetector(
                            onTap: () => _codeFocusNode.requestFocus(),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Opacity(
                                  opacity: 0,
                                  child: SizedBox(
                                    height: 60,
                                    child: TextField(
                                      controller: _codeController,
                                      focusNode: _codeFocusNode,
                                      enabled: !_isSubmitting,
                                      textCapitalization:
                                          TextCapitalization.characters,
                                      maxLength: 6,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.allow(
                                          RegExp(r'[A-Za-z0-9]'),
                                        ),
                                        LengthLimitingTextInputFormatter(6),
                                      ],
                                      onChanged: (_) {
                                        if (_errorMessage != null) {
                                          setState(() => _errorMessage = null);
                                        }
                                      },
                                      onSubmitted: (_) => _joinUnit(),
                                      decoration: const InputDecoration(
                                        counterText: '',
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                                Row(
                                  children: List.generate(6, (index) {
                                    final text =
                                        _codeController.text.toUpperCase();
                                    final hasChar = index < text.length;
                                    final char = hasChar ? text[index] : '';
                                    final isFocused = _codeFocusNode.hasFocus &&
                                        (index == text.length ||
                                            (text.length == 6 && index == 5));
                                    return Expanded(
                                      child: Padding(
                                        padding: EdgeInsets.only(
                                          left: index == 0 ? 0 : 4,
                                          right: index == 5 ? 0 : 4,
                                        ),
                                        child: AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 150),
                                          height: 60,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            border: Border.all(
                                              color: isFocused
                                                  ? _forestDark
                                                  : hasChar
                                                      ? _forestMid
                                                      : _line,
                                              width: isFocused ? 2 : 1.3,
                                            ),
                                            boxShadow: isFocused
                                                ? [
                                                    BoxShadow(
                                                      color: _forestDark
                                                          .withValues(
                                                        alpha: 0.12,
                                                      ),
                                                      blurRadius: 8,
                                                      offset:
                                                          const Offset(0, 2),
                                                    ),
                                                  ]
                                                : null,
                                          ),
                                          child: Text(
                                            char,
                                            style: const TextStyle(
                                              fontFamily: 'Manrope',
                                              fontWeight: FontWeight.w800,
                                              fontSize: 24,
                                              color: _forestDark,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                              ],
                            ),
                          ),
                          if (_errorMessage != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: _errorColor.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: _errorColor,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 22),
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: FilledButton(
                              onPressed: _isSubmitting ? null : _joinUnit,
                              style: FilledButton.styleFrom(
                                backgroundColor: _forestDark,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor:
                                    _forestDark.withValues(alpha: 0.55),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: _isSubmitting
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text(
                                      'Join unit',
                                      style: TextStyle(
                                        fontFamily: 'Manrope',
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Center(
                            child: TextButton(
                              onPressed: _showCodeHelp,
                              child: const Text(
                                "Don't have a code?",
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                  color: _forestMid,
                                ),
                              ),
                            ),
                          ),
                          const Spacer(),
                          const Center(
                            child: AuthProgressTrail(currentStep: 3),
                          ),
                        ],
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
}
