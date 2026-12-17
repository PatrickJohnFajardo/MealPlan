import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import '../models/chef_account.dart';
import '../providers/providers.dart';
import 'clock_in_screen.dart';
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
    super.dispose();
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
    if (password.isEmpty) {
      setState(() => _errorMessage = 'Please enter your password.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final firestoreService = ref.read(firestoreServiceProvider);

      // Authenticate Chef against Cloud Firestore
      final chef = await firestoreService.getChefByPhone(phone);

      if (!mounted) return;

      if (chef == null) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Chef account not found for this mobile number.';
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
      if (chef.password.isNotEmpty && chef.password != password) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Incorrect password. Please try again.';
        });
        return;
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
      ref.read(activeChefProvider.notifier).state = _selectedChef;
      await Future.delayed(const Duration(milliseconds: 200));
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const ClockInScreen()),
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
        backgroundColor: Color(0xFF070607),
        body: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF7A00)),
          ),
        ),
      );
    }

    // 3D model path: on web use copied web/models path; on mobile use asset path
    final modelSource = kIsWeb
        ? 'models/foodie_model.glb'
        : 'assets/images/438b5714-5600-4eef-b364-03f11e3a7fb8.glb';

    return Scaffold(
      backgroundColor: const Color(0xFF070607),
      body: Stack(
        children: [
          // -------------------------------------------------------------------
          // Rich Top Orange Ambient Glow Gradient (Matches Mockup)
          // -------------------------------------------------------------------
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.of(context).size.height * 0.58,
            child: IgnorePointer(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFFE65100), // Rich fiery amber at top edge
                      Color(0xFFBF360C),
                      Color(0xFF4E1D06),
                      Color(0xFF150A03),
                      Color(0xFF070607), // Smoothly blends into pitch-black
                    ],
                    stops: [0.0, 0.22, 0.50, 0.78, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // Secondary radial spotlight behind the 3D model
          Positioned(
            top: 40,
            left: 0,
            right: 0,
            height: 320,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFFFF6D00).withValues(alpha: 0.38),
                        const Color(0xFFFF9100).withValues(alpha: 0.16),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.45, 1.0],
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
                      const SizedBox(height: 16),

                      // -------------------------------------------------------
                      // Floating 3D Model: Zooms out from small to big,
                      // auto-rotates smoothly, gestures/swiping disabled,
                      // with pure ambient glow background (no glass pedestal)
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
                            child: Center(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                width: _isPinStep ? 180 : 230,
                                height: _isPinStep ? 180 : 230,
                                child: IgnorePointer(
                                  ignoring: true,
                                  child: ModelViewer(
                                    src: modelSource,
                                    alt: 'Foodie 3D Model',
                                    ar: false,
                                    autoRotate: true,
                                    autoRotateDelay: 0,
                                    rotationPerSecond: '24deg',
                                    cameraControls: false,
                                    disableZoom: true,
                                    backgroundColor: Colors.transparent,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // -------------------------------------------------------
                      // Title: "Sign in to Foodie" or Mobile Number on PIN step
                      // -------------------------------------------------------
                      // -------------------------------------------------------
                      // Title: "Sign in to Foodie" or Mobile Number on PIN step
                      // with Stacked Left/Right Swap Arrow button
                      // -------------------------------------------------------
                      if (!_isPinStep)
                        Text(
                          'Sign in to Foodie',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 27,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                          ),
                        )
                      else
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
                              // Swap button: Wider horizontal arrows with no glass block
                              InkWell(
                                borderRadius: BorderRadius.circular(6),
                                splashColor: const Color(0xFFFF7A00)
                                    .withValues(alpha: 0.35),
                                highlightColor: const Color(0xFFFF9100)
                                    .withValues(alpha: 0.20),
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
                                      color: Color(0xFFFF9100),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 24),

                      // -------------------------------------------------------
                      // Conditional Form: Mobile & Password OR PIN Entry
                      // -------------------------------------------------------
                      if (!_isPinStep) ...[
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

                        const SizedBox(height: 18),

                        // Password label
                        Text(
                          'Password',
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

                        const SizedBox(height: 26),

                        // Login Button (Vibrant Orange-to-Yellow Horizontal Gradient)
                        _LoginGradientButton(
                          onTap: _isLoading ? null : _handleLogin,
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
                                          : const Color(0xFFFF9100))
                                      : Colors.transparent,
                                  border: Border.all(
                                    color: isError
                                        ? const Color(0xFFEF4444)
                                        : (filled
                                            ? const Color(0xFFFF9100)
                                            : Colors.white.withValues(alpha: 0.35)),
                                    width: 2.0,
                                  ),
                                  boxShadow: filled
                                      ? [
                                          BoxShadow(
                                            color: (isError
                                                    ? const Color(0xFFEF4444)
                                                    : const Color(0xFFFF9100))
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

  Widget _buildMobileInputField({
    required TextEditingController controller,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF131215), // Deep dark input pill background
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF262429), // Subtle clean border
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
              cursorColor: const Color(0xFFFF7A00),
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
    Widget? suffixIcon,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF131215), // Deep dark input pill background
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF262429), // Subtle clean border
          width: 1.2,
        ),
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        style: GoogleFonts.inter(
          color: Colors.white,
          fontSize: 14.5,
          fontWeight: FontWeight.w400,
        ),
        cursorColor: const Color(0xFFFF7A00),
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

/// The signature vibrant orange-to-golden-amber gradient login button from the mockup
class _LoginGradientButton extends StatefulWidget {
  final VoidCallback? onTap;
  final bool isLoading;

  const _LoginGradientButton({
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
            // Horizontal gradient from coral-orange on the left to golden yellow on the right
            gradient: const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Color(0xFFFF5722), // Deep fiery coral orange
                Color(0xFFFF7A00), // Vibrant orange
                Color(0xFFFFAB00), // Amber
                Color(0xFFFFD54F), // Bright warm golden yellow
              ],
              stops: [0.0, 0.35, 0.70, 1.0],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF7A00).withValues(alpha: 0.35),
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
                    color: Color(0xFF121114),
                  ),
                )
              : Text(
                  'Login',
                  style: GoogleFonts.inter(
                    color: const Color(0xFF141216), // Dark crisp contrast
                    fontSize: 16.5,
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
