import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../backend/models/backend_exception.dart';
import '../../backend/providers.dart';
import '../../core/widgets/tenant_trail_branding.dart';
import '../shell/landlord_shell.dart';
import '../shell/tenant_shell.dart';
import 'choose_role_screen.dart';
import 'tenant_signup_screen.dart';
import 'widgets/auth_progress_trail.dart';
import 'widgets/legal_documents.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.initialIsSignUp = true});

  final bool initialIsSignUp;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  late bool _isSignUp;
  bool _isPasswordVisible = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  late final TapGestureRecognizer _termsRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

  static const Color _forestDark = Color(0xFF163B26);
  static const Color _forestMid = Color(0xFF1F5634);
  static const Color _paper = Color(0xFFF6F5F0);
  static const Color _ink = Color(0xFF18221C);
  static const Color _secondary = Color(0xFF4E5D53);
  static const Color _muted = Color(0xFF7A877F);
  static const Color _line = Color(0xFFE2DFD5);
  static const Color _surfaceAlt = Color(0xFFEEECE4);
  static const Color _errorColor = Color(0xFFC83E3B);

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void initState() {
    super.initState();
    _isSignUp = widget.initialIsSignUp;
    _termsRecognizer = TapGestureRecognizer()
      ..onTap = () =>
          showLegalDocumentSheet(context, LegalDocumentType.termsOfService);
    _privacyRecognizer = TapGestureRecognizer()
      ..onTap = () =>
          showLegalDocumentSheet(context, LegalDocumentType.privacyPolicy);
  }

  String? _validateInputs() {
    final fullName = _fullNameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (_isSignUp && fullName.isEmpty) {
      return 'Please enter your full name.';
    }
    if (email.isEmpty || !_emailPattern.hasMatch(email)) {
      return 'Please enter a valid email address.';
    }
    if (password.isEmpty) {
      return 'Please enter your password.';
    }
    if (_isSignUp && password.length < 6) {
      return 'Password must be at least 6 characters long.';
    }
    return null;
  }

  Future<void> _continue() async {
    if (_isSubmitting) return;

    final validationError = _validateInputs();
    if (validationError != null) {
      setState(() => _errorMessage = validationError);
      return;
    }

    FocusScope.of(context).unfocus();

    if (_isSignUp) {
      final accepted = await showSignUpLegalConsentDialog(context);
      if (!accepted || !mounted) return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final authRepo = ref.read(authRepositoryProvider);

    try {
      if (_isSignUp) {
        await authRepo.signUpWithEmail(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          fullName: _fullNameController.text.trim(),
        );
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const ChooseRoleScreen()),
        );
      } else {
        await authRepo.signInWithEmail(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
        final destination = await resolveAuthDestination(authRepo);
        if (!mounted) return;
        _navigateToDestination(destination);
      }
    } on BackendException catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Something went wrong. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _navigateToDestination(AuthDestination destination) {
    final Widget nextScreen = switch (destination) {
      AuthDestination.chooseRole => const ChooseRoleScreen(),
      AuthDestination.landlordHome => const LandlordShell(),
      AuthDestination.tenantHome => const TenantShell(),
      AuthDestination.tenantJoinUnit => const TenantSignupScreen(),
      AuthDestination.welcome => const AuthScreen(initialIsSignUp: false),
    };

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => nextScreen),
      (route) => false,
    );
  }

  Future<void> _continueWithGoogle() async {
    if (_isSubmitting) return;

    FocusScope.of(context).unfocus();

    if (_isSignUp) {
      final accepted = await showSignUpLegalConsentDialog(context);
      if (!accepted || !mounted) return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final authRepo = ref.read(authRepositoryProvider);
    try {
      await authRepo.signInWithGoogle();
      final destination = await resolveAuthDestination(authRepo);
      if (!mounted) return;
      _navigateToDestination(destination);
    } on BackendException catch (error) {
      if (!mounted) return;
      if (error.code == 'GOOGLE_SIGN_IN_CANCELLED') return;
      setState(() => _errorMessage = error.message);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      const message = 'Could not sign in with Google. Please try again.';
      setState(() => _errorMessage = message);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text(message)));
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _handleForgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !_emailPattern.hasMatch(email)) {
      setState(() {
        _errorMessage =
            'Enter your email address above first to reset your password.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ref.read(authRepositoryProvider).resetPassword(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Password reset link sent to $email. Open the link on this device to set a new password.',
          ),
        ),
      );
    } on BackendException catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not send reset email. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _switchMode(bool isSignUp) {
    if (_isSubmitting) return;
    setState(() {
      _isSignUp = isSignUp;
      _errorMessage = null;
    });
  }

  @override
  void dispose() {
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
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
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const TenantTrailBranding(
                      logoSize: 46,
                      titleFontSize: 20,
                      horizontal: true,
                      showTitle: true,
                      showTagline: false,
                      enableHero: true,
                      lightOnDark: true,
                      logoSpacing: 12,
                    ),
                    const SizedBox(height: 22),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...previous, ?current],
                      ),
                      child: Column(
                        key: ValueKey(_isSignUp),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isSignUp ? 'Create your account' : 'Welcome back',
                            style: const TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 28,
                              height: 1.15,
                              letterSpacing: -0.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _isSignUp
                                ? 'Document and track repairs in one shared place.'
                                : 'Sign in to check your repair updates.',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 15,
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
                child: _RouteCardEntrance(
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
                            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildSegmentControl(),
                                const SizedBox(height: 24),
                                _buildFormFields(),
                                if (_errorMessage != null) ...[
                                  const SizedBox(height: 14),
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
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13.5,
                                        color: _errorColor,
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 24),
                                SizedBox(
                                  width: double.infinity,
                                  height: 54,
                                  child: FilledButton(
                                    onPressed: _isSubmitting ? null : _continue,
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
                                            'Continue',
                                            style: TextStyle(
                                              fontFamily: 'Manrope',
                                              fontWeight: FontWeight.w700,
                                              fontSize: 16,
                                            ),
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                _buildOrDivider(),
                                const SizedBox(height: 18),
                                _buildGoogleButton(),
                                const SizedBox(height: 20),
                                _buildTermsText(),
                              ],
                            ),
                          ),
                        ),
                        if (MediaQuery.viewInsetsOf(context).bottom == 0)
                          const SafeArea(
                            top: false,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(24, 10, 24, 24),
                              child: Center(
                                child: AuthProgressTrail(currentStep: 1),
                              ),
                            ),
                          ),
                      ],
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

  Widget _buildSegmentControl() {
    return Container(
      width: double.infinity,
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _surfaceAlt,
        borderRadius: BorderRadius.circular(99),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final halfWidth = constraints.maxWidth / 2;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                left: _isSignUp ? halfWidth : 0,
                top: 0,
                bottom: 0,
                width: halfWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.07),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  _buildSegmentButton('Log In', false),
                  _buildSegmentButton('Sign Up', true),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSegmentButton(String label, bool isSignUp) {
    final isSelected = _isSignUp == isSignUp;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _switchMode(isSignUp),
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 180),
            style: TextStyle(
              fontFamily: 'Manrope',
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              fontSize: 14.5,
              color: isSelected ? _forestDark : _secondary,
            ),
            child: Text(label),
          ),
        ),
      ),
    );
  }

  Widget _buildFormFields() {
    return Column(
      children: [
        if (_isSignUp) ...[
          _buildInputField(
            label: 'Full Name',
            hint: 'Alex Rivera',
            controller: _fullNameController,
            prefixIcon: Icons.person_outline_rounded,
            keyboardType: TextInputType.name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 16),
        ],
        _buildInputField(
          label: 'Email',
          hint: 'name@example.com',
          controller: _emailController,
          prefixIcon: Icons.mail_outline_rounded,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 16),
        _buildInputField(
          label: 'Password',
          hint: 'Enter your password',
          helperText: _isSignUp ? 'At least 6 characters' : null,
          controller: _passwordController,
          prefixIcon: Icons.lock_outline_rounded,
          obscureText: !_isPasswordVisible,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _continue(),
          labelTrailing: !_isSignUp
              ? GestureDetector(
                  onTap: _isSubmitting ? null : _handleForgotPassword,
                  child: const Text(
                    'Forgot password?',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: _forestMid,
                    ),
                  ),
                )
              : null,
          suffixIcon: IconButton(
            onPressed: () {
              setState(() {
                _isPasswordVisible = !_isPasswordVisible;
              });
            },
            icon: Icon(
              _isPasswordVisible
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              color: _secondary,
              size: 21,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInputField({
    required String label,
    required String hint,
    required TextEditingController controller,
    IconData? prefixIcon,
    Widget? labelTrailing,
    String? helperText,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    TextInputAction? textInputAction,
    ValueChanged<String>? onSubmitted,
    bool obscureText = false,
    Widget? suffixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
            ?labelTrailing,
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          enabled: !_isSubmitting,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          textInputAction: textInputAction,
          obscureText: obscureText,
          onSubmitted: onSubmitted,
          onChanged: (_) {
            if (_errorMessage != null) {
              setState(() => _errorMessage = null);
            }
          },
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
              fontWeight: FontWeight.w400,
              fontSize: 15.5,
              color: _muted,
            ),
            filled: true,
            fillColor: Colors.white,
            prefixIcon: prefixIcon != null
                ? Icon(prefixIcon, size: 20, color: _muted)
                : null,
            prefixIconConstraints: const BoxConstraints(
              minWidth: 44,
              minHeight: 44,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            suffixIcon: suffixIcon,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _line, width: 1.2),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: _line.withValues(alpha: 0.6),
                width: 1.2,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _forestMid, width: 1.6),
            ),
          ),
        ),
        if (helperText != null) ...[
          const SizedBox(height: 5),
          Text(
            helperText,
            style: const TextStyle(
              fontFamily: 'Manrope',
              fontWeight: FontWeight.w500,
              fontSize: 12,
              color: _muted,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildOrDivider() {
    return const Row(
      children: [
        Expanded(child: Divider(color: _line, thickness: 1)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'or',
            style: TextStyle(
              fontFamily: 'Manrope',
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: _muted,
            ),
          ),
        ),
        Expanded(child: Divider(color: _line, thickness: 1)),
      ],
    );
  }

  Widget _buildGoogleButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton(
        onPressed: _isSubmitting ? null : _continueWithGoogle,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: _ink,
          side: const BorderSide(color: _line, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset('assets/images/google_logo.png', width: 20, height: 20),
            const SizedBox(width: 10),
            const Flexible(
              child: Text(
                'Continue with Google',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: _ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTermsText() {
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: RichText(
          maxLines: 1,
          textAlign: TextAlign.center,
          text: TextSpan(
            style: const TextStyle(
              fontFamily: 'Manrope',
              fontWeight: FontWeight.w400,
              fontSize: 12,
              height: 1.4,
              color: _secondary,
            ),
            children: [
              const TextSpan(text: 'By continuing, you agree to our '),
              TextSpan(
                text: 'Terms of Service',
                recognizer: _termsRecognizer,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: _forestMid,
                  decoration: TextDecoration.underline,
                ),
              ),
              const TextSpan(text: ' and '),
              TextSpan(
                text: 'Privacy Policy',
                recognizer: _privacyRecognizer,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: _forestMid,
                  decoration: TextDecoration.underline,
                ),
              ),
              const TextSpan(text: '.'),
            ],
          ),
        ),
      ),
    );
  }
}

class _RouteCardEntrance extends StatefulWidget {
  const _RouteCardEntrance({required this.child});

  final Widget child;

  @override
  State<_RouteCardEntrance> createState() => _RouteCardEntranceState();
}

class _RouteCardEntranceState extends State<_RouteCardEntrance> {
  Animation<double>? _parentAnimation;
  CurvedAnimation? _curvedAnimation;
  Animation<Offset>? _slideAnimation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final routeAnimation = ModalRoute.of(context)?.animation;
    if (routeAnimation != _parentAnimation) {
      _curvedAnimation?.dispose();
      _parentAnimation = routeAnimation;
      if (routeAnimation != null) {
        _curvedAnimation = CurvedAnimation(
          parent: routeAnimation,
          curve: const Interval(0.22, 1.0, curve: Curves.easeOutCubic),
          reverseCurve: Curves.easeInCubic,
        );
        _slideAnimation = Tween<Offset>(
          begin: const Offset(0, 0.06),
          end: Offset.zero,
        ).animate(_curvedAnimation!);
      } else {
        _curvedAnimation = null;
        _slideAnimation = null;
      }
    }
  }

  @override
  void dispose() {
    _curvedAnimation?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = _curvedAnimation;
    final slide = _slideAnimation;
    if (fade == null || slide == null) {
      return widget.child;
    }
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(position: slide, child: widget.child),
    );
  }
}
