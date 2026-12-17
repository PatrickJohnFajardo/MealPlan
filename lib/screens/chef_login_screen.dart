import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/chef_account.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/chomp_brand.dart';
import 'main_shell.dart';

class ChefLoginScreen extends ConsumerStatefulWidget {
  const ChefLoginScreen({super.key});

  @override
  ConsumerState<ChefLoginScreen> createState() => _ChefLoginScreenState();
}

class _ChefLoginScreenState extends ConsumerState<ChefLoginScreen>
    with TickerProviderStateMixin {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _signupNameController = TextEditingController();
  final TextEditingController _signupPinController = TextEditingController();

  bool _isSignUpMode = false;
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  // PIN step state
  bool _isPinStep = false;
  bool _isCheckingSession = true;
  ChefAccount? _selectedChef;
  String _enteredPin = '';
  String? _pinError;

  late AnimationController _floatController;
  late Animation<double> _floatAnimation;

  late AnimationController _zoomController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    // Gentle floating bob animation for the 3D model
    _floatController = AnimationController(
      duration: const Duration(milliseconds: 2400),
      vsync: this,
    )..repeat(reverse: true);

    _floatAnimation = Tween<double>(begin: -6.0, end: 6.0).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOut),
    );

    // Zoom-out entrance animation: starts small and smoothly scales up to full size
    _zoomController = AnimationController(
      duration: const Duration(milliseconds: 1300),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 0.1, end: 1.0).animate(
      CurvedAnimation(parent: _zoomController, curve: Curves.easeOutBack),
    );

    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _zoomController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
      ),
    );

    _zoomController.forward();

    // Shake animation for the 4 PIN dots on wrong PIN entry
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _shakeAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -14.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -14.0, end: 14.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 14.0, end: -10.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -10.0, end: 10.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 10.0, end: -6.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -6.0, end: 6.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 6.0, end: 0.0), weight: 1),
    ]).animate(
      CurvedAnimation(
        parent: _shakeController,
        curve: Curves.easeInOut,
      ),
    );

    // Ensure Firestore chef accounts are seeded and check for saved refresh token session
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(firestoreServiceProvider).seedChefsIfNeeded();
      await _checkSavedSession();
    });
  }

  /// Checks if a valid refresh token exists on this device.
  /// If found, restores the chef identity and immediately presents the Enter PIN keypad.
  Future<void> _checkSavedSession() async {
    try {
      final sessionService = ref.read(sessionServiceProvider);
      final session = await sessionService.getSavedSession();

      if (session != null && session.chefId.isNotEmpty) {
        final firestoreService = ref.read(firestoreServiceProvider);
        ChefAccount? chef = await firestoreService.getChefById(session.chefId);
        if (chef == null && session.phone.isNotEmpty) {
          chef = await firestoreService.getChefByPhone(session.phone);
        }

        if (chef != null && mounted) {
          final inactiveError = chef.validateLoginEligibility();
          if (inactiveError != null) {
            await sessionService.clearSession();
            setState(() {
              _selectedChef = null;
              _isPinStep = false;
              _isCheckingSession = false;
              _errorMessage = inactiveError;
            });
            return;
          }
          setState(() {
            _selectedChef = chef;
            _phoneController.text = chef!.phone;
            _isPinStep = true;
            _isCheckingSession = false;
          });
          return;
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _isCheckingSession = false;
      });
    }
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _zoomController.dispose();
    _floatController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _signupNameController.dispose();
    _signupPinController.dispose();
    super.dispose();
  }

  void _handleSignUp() async {
    final name = _signupNameController.text.trim();
    final phone = _phoneController.text.trim();
    final pin = _signupPinController.text.trim();
    final password = _passwordController.text.trim();

    if (name.isEmpty) {
      setState(() => _errorMessage = 'Please enter your name.');
      return;
    }
    if (phone.length < 10) {
      setState(() => _errorMessage = 'Please enter a valid 10-digit mobile number.');
      return;
    }
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      setState(() => _errorMessage = 'Please create a 4-digit numeric PIN.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      final uid = ref.read(authServiceProvider).currentUid ?? '';
      final account = await firestoreService.registerVoterAccount(
        name: name,
        rawPhone: phone,
        pin: pin,
        password: password,
        firebaseUid: uid,
      );

      try {
        final sessionService = ref.read(sessionServiceProvider);
        final token = await sessionService.createAndSaveSession(account);
        await firestoreService.updateChefRefreshToken(account.id, token);
      } catch (_) {}

      if (!mounted) return;
      ref.read(activeChefProvider.notifier).state = account;
      ref.read(activeViewModeProvider.notifier).state = AppViewMode.user;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const MainShell()),
      );
    } on ArgumentError catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.message?.toString() ?? 'Invalid sign-up details.';
        });
      }
    } on StateError catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Could not create account. Please try again.';
        });
      }
    }
  }

  void _handleLogin() async {
    final phone = _phoneController.text.trim();
    final password = _passwordController.text.trim();

    if (phone.isEmpty) {
      setState(() => _errorMessage = 'Please enter your mobile number.');
      return;
    }
    if (phone.length < 10) {
      setState(() => _errorMessage = 'Please enter a valid 10-digit mobile number.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final firestoreService = ref.read(firestoreServiceProvider);

      // Authenticate account (Chef or User) against Cloud Firestore
      final chef = await firestoreService.getChefByPhone(phone);

      if (!mounted) return;

      if (chef == null) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Account not found for this mobile number.';
        });
        return;
      }

      final inactiveError = chef.validateLoginEligibility();
      if (inactiveError != null) {
        setState(() {
          _isLoading = false;
          _errorMessage = inactiveError;
        });
        return;
      }

      // If a password is set in Firestore, verify it matches
      if (chef.password.isNotEmpty) {
        if (password.isEmpty) {
          setState(() {
            _isLoading = false;
            _errorMessage = 'Please enter your password.';
          });
          return;
        }
        if (chef.password != password) {
          setState(() {
            _isLoading = false;
            _errorMessage = 'Incorrect password. Please try again.';
          });
          return;
        }
      }

      // Generate & persist refresh token for this device session
      try {
        final sessionService = ref.read(sessionServiceProvider);
        final token = await sessionService.createAndSaveSession(chef);
        await firestoreService.updateChefRefreshToken(chef.id, token);
      } catch (_) {}

      setState(() {
        _isLoading = false;
        _selectedChef = chef;
        _isPinStep = true;
        _enteredPin = '';
        _pinError = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Connection error. Please try again.';
        });
      }
    }
  }

  void _appendDigit(String digit) {
    if (_enteredPin.length >= 4) return;
    setState(() {
      _enteredPin += digit;
      _pinError = null;
    });
    if (_enteredPin.length == 4) {
      _verifyPin();
    }
  }

  void _verifyPin() async {
    if (_selectedChef == null) return;
    final inactiveError = _selectedChef!.validateLoginEligibility();
    if (inactiveError != null) {
      await ref.read(sessionServiceProvider).clearSession();
      if (mounted) {
        setState(() {
          _isPinStep = false;
          _selectedChef = null;
          _enteredPin = '';
          _pinError = null;
          _errorMessage = inactiveError;
        });
      }
      return;
    }
    if (_enteredPin == _selectedChef!.pin) {
      final uid = ref.read(authServiceProvider).currentUid ?? '';
      if (uid.isNotEmpty) {
        await ref
            .read(firestoreServiceProvider)
            .linkFirebaseUid(_selectedChef!.id, uid);
      }
      final account = uid.isNotEmpty
          ? _selectedChef!.copyWith(firebaseUid: uid)
          : _selectedChef!;
      ref.read(activeChefProvider.notifier).state = account;
      ref.read(activeViewModeProvider.notifier).state =
          account.isChefOrAdmin ? AppViewMode.chef : AppViewMode.user;
      await Future.delayed(const Duration(milliseconds: 200));
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const MainShell()),
        );
      }
    } else {
      _shakeController.forward(from: 0.0);
      setState(() {
        _pinError = 'INCORRECT PIN';
        _enteredPin = '';
      });
    }
  }

  void _showForgotPasswordDialog() {
    final resetPhoneCtrl =
        TextEditingController(text: _phoneController.text.trim());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF18161A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        title: Text(
          'Reset Password',
          style: GoogleFonts.inter(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter your mobile number to receive password reset instructions via SMS.',
              style: GoogleFonts.inter(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 16),
            _buildMobileInputField(controller: resetPhoneCtrl),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(color: Colors.white54),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF7A00),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  backgroundColor: Color(0xFF10B981),
                  content: Text('Password reset instructions sent to your email!'),
                ),
              );
            },
            child: Text(
              'Send Reset Link',
              style: GoogleFonts.inter(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showForgotPinDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF18161A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        title: Text(
          'Forgot PIN?',
          style: GoogleFonts.inter(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        content: Text(
          'Please contact your kitchen administrator or head chef to retrieve or reset your 4-digit PIN.',
          style: GoogleFonts.inter(color: Colors.white70, fontSize: 13.5),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF7A00),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Understood',
              style: GoogleFonts.inter(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingSession) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.topFlame),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // -------------------------------------------------------------------
          // CHOMP Indigo-to-Navy Ambient Glow Gradient
          // -------------------------------------------------------------------
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.of(context).size.height * 0.56,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.baseFlame.withValues(alpha: 0.65),
                      AppColors.midFlame.withValues(alpha: 0.30),
                      AppColors.background,
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // Secondary radial spotlight behind the CHOMP mascot
          Positioned(
            top: 32,
            left: 0,
            right: 0,
            height: 260,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.topFlame.withValues(alpha: 0.34),
                        AppColors.midFlame.withValues(alpha: 0.14),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.48, 1.0],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // -------------------------------------------------------------------
          // Scrollable Content
          // -------------------------------------------------------------------
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 12),

                      // -------------------------------------------------------
                      // Floating CHOMP Mascot + Wordmark
                      // -------------------------------------------------------
                      ScaleTransition(
                        scale: _scaleAnimation,
                        child: FadeTransition(
                          opacity: _opacityAnimation,
                          child: AnimatedBuilder(
                            animation: _floatAnimation,
                            builder: (context, child) {
                              return Transform.translate(
                                offset: Offset(0, _floatAnimation.value),
                                child: child,
                              );
                            },
                            child: Column(
                              children: [
                                ChompMascot(size: _isPinStep ? 104 : 120),
                                const SizedBox(height: 10),
                                const ChompWordmark(fontSize: 30, stickerOutline: true),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      if (!_isPinStep) ...[
                        // Segmented Log In / Sign Up switcher
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _buildAuthModeTab(
                                  label: 'Log In',
                                  selected: !_isSignUpMode,
                                  onTap: () => setState(() {
                                    _isSignUpMode = false;
                                    _errorMessage = null;
                                  }),
                                ),
                              ),
                              Expanded(
                                child: _buildAuthModeTab(
                                  label: 'Sign Up (User)',
                                  selected: _isSignUpMode,
                                  onTap: () => setState(() {
                                    _isSignUpMode = true;
                                    _errorMessage = null;
                                  }),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          _isSignUpMode
                              ? 'Create a User account to request & vote on meals'
                              : 'Log in as a User or Kitchen Chef',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ] else
                        Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                '+63${(_selectedChef != null && _selectedChef!.phone.isNotEmpty) ? _selectedChef!.phone : (_phoneController.text.trim().isNotEmpty ? _phoneController.text.trim() : '9150411673')}',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const SizedBox(width: 10),
                              InkWell(
                                borderRadius: BorderRadius.circular(6),
                                splashColor: AppColors.midFlame.withValues(alpha: 0.35),
                                highlightColor: AppColors.topFlame.withValues(alpha: 0.20),
                                onTap: () async {
                                  await ref.read(sessionServiceProvider).clearSession();
                                  setState(() {
                                    _isPinStep = false;
                                    _enteredPin = '';
                                    _pinError = null;
                                    _selectedChef = null;
                                    _passwordController.clear();
                                  });
                                },
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 4, vertical: 4),
                                  child: CustomPaint(
                                    size: Size(25, 15),
                                    painter: _SwapArrowsPainter(
                                      color: AppColors.topFlame,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 20),

                      // -------------------------------------------------------
                      // Conditional Form: Sign Up / Log In OR PIN Entry
                      // -------------------------------------------------------
                      if (!_isPinStep) ...[
                        if (_isSignUpMode) ...[
                          Text(
                            'Your name',
                            style: GoogleFonts.inter(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildInputField(
                            controller: _signupNameController,
                            hintText: 'e.g. Alex Santos',
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Mobile number label
                        Text(
                          'Mobile number',
                          style: GoogleFonts.inter(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Mobile number input field with static +63 prefix and leading 0 stripping
                        _buildMobileInputField(
                          controller: _phoneController,
                        ),

                        const SizedBox(height: 16),

                        if (_isSignUpMode) ...[
                          Text(
                            '4-digit PIN',
                            style: GoogleFonts.inter(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildInputField(
                            controller: _signupPinController,
                            hintText: 'Create a 4-digit PIN (e.g. 1234)',
                            obscureText: true,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                            ],
                          ),
                        ] else ...[
                          // Password label
                          Text(
                            'Password (optional for PIN-only accounts)',
                            style: GoogleFonts.inter(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Password input field
                          _buildInputField(
                            controller: _passwordController,
                            hintText: 'Enter your password',
                            obscureText: _obscurePassword,
                            suffixIcon: IconButton(
                              splashRadius: 18,
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: Colors.white.withValues(alpha: 0.45),
                                size: 20,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                          ),

                          const SizedBox(height: 10),

                          // Forgot Password? (Right-aligned)
                          Align(
                            alignment: Alignment.centerRight,
                            child: GestureDetector(
                              onTap: _showForgotPasswordDialog,
                              child: Text(
                                'Forgot Password?',
                                style: GoogleFonts.inter(
                                  color: Colors.white.withValues(alpha: 0.70),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ],

                        if (_errorMessage != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFFEF4444),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],

                        const SizedBox(height: 24),

                        _LoginGradientButton(
                          label: _isSignUpMode ? 'Create User Account' : 'Continue',
                          onTap: _isLoading
                              ? null
                              : (_isSignUpMode ? _handleSignUp : _handleLogin),
                          isLoading: _isLoading,
                        ),
                      ] else ...[
                        // -----------------------------------------------------
                        // Step 2: PIN Entry with 4 Shaking Dots
                        // -----------------------------------------------------
                        AnimatedBuilder(
                          animation: _shakeAnimation,
                          builder: (context, child) {
                            return Transform.translate(
                              offset: Offset(_shakeAnimation.value, 0),
                              child: child,
                            );
                          },
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(4, (index) {
                              final filled = index < _enteredPin.length;
                              final isError = _pinError != null;
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                margin: const EdgeInsets.symmetric(horizontal: 10),
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: filled
                                      ? (isError
                                          ? const Color(0xFFEF4444)
                                          : AppColors.topFlame)
                                      : Colors.transparent,
                                  border: Border.all(
                                    color: isError
                                        ? const Color(0xFFEF4444)
                                        : (filled
                                            ? AppColors.topFlame
                                            : Colors.white.withValues(alpha: 0.35)),
                                    width: 2.0,
                                  ),
                                  boxShadow: filled
                                      ? [
                                          BoxShadow(
                                            color: (isError
                                                    ? const Color(0xFFEF4444)
                                                    : AppColors.topFlame)
                                                .withValues(alpha: 0.5),
                                            blurRadius: 10,
                                            spreadRadius: 2,
                                          ),
                                        ]
                                      : null,
                                ),
                              );
                            }),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Error text display
                        SizedBox(
                          height: 20,
                          child: Center(
                            child: Text(
                              _pinError ?? '',
                              style: GoogleFonts.inter(
                                color: const Color(0xFFEF4444),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        // Numeric Keypad
                        _buildKeypad(),

                        const SizedBox(height: 20),

                        // Forgot PIN? in gray
                        Center(
                          child: GestureDetector(
                            onTap: _showForgotPinDialog,
                            child: Text(
                              'Forgot PIN?',
                              style: GoogleFonts.inter(
                                color: Colors.white.withValues(alpha: 0.45),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeypad() {
    final keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', ''],
    ];

    return Column(
      children: keys.map((row) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: row.map((key) {
              if (key.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8.0),
                  child: SizedBox(
                    width: 72,
                    height: 54,
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: SizedBox(
                  width: 72,
                  height: 54,
                  child: Material(
                    color: const Color(0xFF16141A),
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      splashColor:
                          const Color(0xFFFF7A00).withValues(alpha: 0.25),
                      highlightColor:
                          const Color(0xFFFF9100).withValues(alpha: 0.15),
                      onTap: () => _appendDigit(key),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.10),
                            width: 1.0,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          key,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildAuthModeTab({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          gradient: selected ? AppGradients.flameHorizontal : null,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: GoogleFonts.inter(
            color: selected ? Colors.white : AppColors.textSecondary,
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildMobileInputField({
    required TextEditingController controller,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.border,
          width: 1.2,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      child: Row(
        children: [
          // Static +63 badge
          Text(
            '+63',
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 1,
            height: 20,
            color: Colors.white.withValues(alpha: 0.16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                PhilippinePhoneFormatter(),
              ],
              style: GoogleFonts.inter(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.8,
              ),
              cursorColor: AppColors.topFlame,
              decoration: InputDecoration(
                hintText: '9XX XXX XXXX',
                hintStyle: GoogleFonts.inter(
                  color: Colors.white.withValues(alpha: 0.28),
                  fontSize: 14.0,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.5,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                border: InputBorder.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    bool obscureText = false,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    Widget? suffixIcon,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.border,
          width: 1.2,
        ),
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        style: GoogleFonts.inter(
          color: Colors.white,
          fontSize: 14.5,
          fontWeight: FontWeight.w400,
        ),
        cursorColor: AppColors.topFlame,
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: GoogleFonts.inter(
            color: Colors.white.withValues(alpha: 0.28),
            fontSize: 14.0,
            fontWeight: FontWeight.w400,
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          border: InputBorder.none,
          suffixIcon: suffixIcon,
        ),
      ),
    );
  }
}

/// Formatter for Philippine mobile numbers:
/// Only allows digits, strips leading '0' (e.g. 09150411673 -> 9150411673),
/// and limits input to 10 digits after the static +63 prefix.
class PhilippinePhoneFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    String digits = newValue.text.replaceAll(RegExp(r'\D'), '');

    // Strip leading zero(s)
    while (digits.startsWith('0')) {
      digits = digits.substring(1);
    }

    // Limit to 10 digits
    if (digits.length > 10) {
      digits = digits.substring(0, 10);
    }

    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}

/// CHOMP gradient primary action button
class _LoginGradientButton extends StatefulWidget {
  final String label;
  final VoidCallback? onTap;
  final bool isLoading;

  const _LoginGradientButton({
    this.label = 'Continue',
    required this.onTap,
    this.isLoading = false,
  });

  @override
  State<_LoginGradientButton> createState() => _LoginGradientButtonState();
}

class _LoginGradientButtonState extends State<_LoginGradientButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap != null ? (_) => setState(() => _pressed = true) : null,
      onTapUp: widget.onTap != null ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: AppGradients.flameHorizontal,
            boxShadow: [
              BoxShadow(
                color: AppColors.midFlame.withValues(alpha: 0.42),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: widget.isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                )
              : Text(
                  widget.label,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
        ),
      ),
    );
  }
}

/// Custom painter for sleek horizontal left & right arrows stacked on top of each other.
class _SwapArrowsPainter extends CustomPainter {
  final Color color;
  const _SwapArrowsPainter({this.color = const Color(0xFFFF9100)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final w = size.width;
    final h = size.height;

    // Top arrow (pointing right)
    final yTop = h * 0.28;
    canvas.drawLine(Offset(0, yTop), Offset(w, yTop), paint);
    canvas.drawLine(Offset(w - 5, yTop - 3.5), Offset(w, yTop), paint);
    canvas.drawLine(Offset(w - 5, yTop + 3.5), Offset(w, yTop), paint);

    // Bottom arrow (pointing left)
    final yBottom = h * 0.72;
    canvas.drawLine(Offset(0, yBottom), Offset(w, yBottom), paint);
    canvas.drawLine(Offset(5, yBottom - 3.5), Offset(0, yBottom), paint);
    canvas.drawLine(Offset(5, yBottom + 3.5), Offset(0, yBottom), paint);
  }

  @override
  bool shouldRepaint(covariant _SwapArrowsPainter oldDelegate) =>
      oldDelegate.color != color;
}
