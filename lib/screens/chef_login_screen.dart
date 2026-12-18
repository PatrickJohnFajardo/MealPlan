import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chef_account.dart';
import '../providers/notification_provider.dart';
import '../providers/providers.dart';
import '../widgets/login_flame_hero.dart';
import '../widgets/smooth_motion.dart';
import 'clock_in_screen.dart';

/// Google Auth login screen replacing the legacy mobile + PIN login flow.
class ChefLoginScreen extends ConsumerStatefulWidget {
  const ChefLoginScreen({super.key});

  @override
  ConsumerState<ChefLoginScreen> createState() => _ChefLoginScreenState();
}

class _ChefLoginScreenState extends ConsumerState<ChefLoginScreen> {
  static const _navy = Color(0xFF181A33);
  static const _periwinkle = Color(0xFF7C8BFF);
  static const _mutedText = Color(0xFF7A7F9A);
  static const _subtleBg = Color(0xFFF4F5FA);

  bool _isChefLogin = false;
  bool _isSigningIn = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(firestoreServiceProvider).seedChefsIfNeeded();
      await _checkExistingGoogleUser();
    });
  }

  /// If a non-anonymous Google user is already signed in, restore their session.
  Future<void> _checkExistingGoogleUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && !user.isAnonymous && mounted) {
      await _completeSignIn(user);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isSigningIn) return;
    setState(() {
      _isSigningIn = true;
      _errorMessage = null;
    });

    try {
      final googleProvider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});

      final UserCredential credential;
      if (kIsWeb) {
        credential = await FirebaseAuth.instance.signInWithPopup(googleProvider);
      } else {
        credential =
            await FirebaseAuth.instance.signInWithProvider(googleProvider);
      }

      final user = credential.user;
      if (user == null) {
        throw Exception('Google sign-in did not return a user.');
      }

      await _completeSignIn(user);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      // Ignore user-cancelled popup silently
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'cancelled-popup-request') {
        setState(() => _isSigningIn = false);
        return;
      }
      setState(() {
        _isSigningIn = false;
        _errorMessage = e.message ?? 'Google sign-in failed (${e.code}).';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSigningIn = false;
        _errorMessage = 'Could not sign in with Google: $e';
      });
    }
  }

  Future<void> _completeSignIn(User user) async {
    final displayName = (user.displayName?.trim().isNotEmpty == true)
        ? user.displayName!.trim()
        : (user.email?.split('@').first ?? 'Chef');

    final firestore = ref.read(firestoreServiceProvider);
    ChefAccount? existing = await firestore.getChefById(user.uid);
    final chosenRole = _isChefLogin ? 'chef' : 'voter';

    late final ChefAccount chef;
    if (existing != null) {
      chef = existing.isAdmin
          ? existing
          : existing.copyWith(
              role: chosenRole,
              firebaseUid: user.uid,
            );
      if (!existing.isAdmin && existing.role != chosenRole) {
        try {
          await firestore.saveChef(chef);
        } catch (_) {}
      }
    } else {
      chef = ChefAccount(
        id: user.uid,
        name: displayName,
        phone: user.phoneNumber ?? '',
        pin: '',
        isAdmin: false,
        isActive: true,
        role: chosenRole,
        firebaseUid: user.uid,
      );
      try {
        await firestore.saveChef(chef);
      } catch (_) {}
    }

    final inactiveError = chef.validateLoginEligibility();
    if (inactiveError != null) {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        setState(() {
          _isSigningIn = false;
          _errorMessage = inactiveError;
        });
      }
      return;
    }

    if (!mounted) return;
    setState(() => _isSigningIn = false);
    ref.invalidate(allDishesStreamProvider);
    ref.invalidate(todayAllMealPlansProvider);
    ref.invalidate(mealPlanHistoryProvider);
    ref.invalidate(notificationsStreamProvider);
    ref.read(activeViewModeProvider.notifier).state =
        _isChefLogin ? AppViewMode.chef : AppViewMode.user;
    ref.read(clockInCompletedProvider.notifier).state = !_isChefLogin;
    ref.read(activeChefProvider.notifier).state = chef;
  }

  Future<void> _showPhoneAuthSheet() async {
    bool isSignUp = !_isChefLogin;
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    bool busy = false;
    String? modalError;

    InputDecoration lightField(String hint, {String? prefixText}) =>
        InputDecoration(
          hintText: hint,
          prefixText: prefixText,
          prefixStyle: const TextStyle(
            color: _navy,
            fontWeight: FontWeight.w700,
            fontSize: 14.5,
          ),
          hintStyle: const TextStyle(color: _mutedText, fontSize: 14),
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFDCE0EE)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFDCE0EE)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _navy, width: 1.5),
          ),
        );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(22, 14, 22, 24 + bottomInset),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCE0EE),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Segmented pill: Sign Up (User) vs Phone Log In
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: _subtleBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setModalState(() {
                                isSignUp = true;
                                modalError = null;
                              }),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: isSignUp ? _navy : Colors.transparent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'User Sign Up',
                                  style: TextStyle(
                                    color:
                                        isSignUp ? Colors.white : _mutedText,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setModalState(() {
                                isSignUp = false;
                                modalError = null;
                              }),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: !isSignUp ? _navy : Colors.transparent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Phone Log In',
                                  style: TextStyle(
                                    color:
                                        !isSignUp ? Colors.white : _mutedText,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (isSignUp) ...[
                      const Text(
                        'Your Name',
                        style: TextStyle(
                          color: _navy,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: nameCtrl,
                        style: const TextStyle(color: _navy),
                        decoration: lightField('e.g. Alex Santos'),
                      ),
                      const SizedBox(height: 12),
                    ],
                    const Text(
                      'Mobile Number',
                      style: TextStyle(
                        color: _navy,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        PhilippinePhoneFormatter(),
                      ],
                      style: const TextStyle(color: _navy),
                      decoration:
                          lightField('9XX XXX XXXX', prefixText: '+63 '),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '4-Digit PIN',
                      style: TextStyle(
                        color: _navy,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: pinCtrl,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      style: const TextStyle(color: _navy),
                      decoration: lightField('Enter 4-digit PIN'),
                    ),
                    if (modalError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        modalError!,
                        style: const TextStyle(
                          color: Color(0xFFEF4444),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _navy,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: busy
                            ? null
                            : () async {
                                setModalState(() {
                                  busy = true;
                                  modalError = null;
                                });
                                try {
                                  final firestore =
                                      ref.read(firestoreServiceProvider);
                                  final uid = ref
                                          .read(authServiceProvider)
                                          .currentUid ??
                                      '';
                                  ChefAccount account;
                                  if (isSignUp) {
                                    account =
                                        await firestore.registerVoterAccount(
                                      name: nameCtrl.text,
                                      rawPhone: phoneCtrl.text,
                                      pin: pinCtrl.text,
                                      firebaseUid: uid,
                                    );
                                  } else {
                                    final found = await firestore
                                        .getChefByPhone(phoneCtrl.text.trim());
                                    if (found == null) {
                                      throw StateError(
                                        'Account not found. Try User Sign Up instead.',
                                      );
                                    }
                                    final err =
                                        found.validateLoginEligibility();
                                    if (err != null) {
                                      throw StateError(err);
                                    }
                                    if (found.pin != pinCtrl.text.trim()) {
                                      throw StateError('Incorrect 4-digit PIN.');
                                    }
                                    if (uid.isNotEmpty) {
                                      await firestore.linkFirebaseUid(
                                        found.id,
                                        uid,
                                      );
                                    }
                                    account = found;
                                  }

                                  if (!ctx.mounted) return;
                                  Navigator.of(ctx).pop();
                                  if (!mounted) return;
                                  ref
                                      .read(activeViewModeProvider.notifier)
                                      .state = account.isChefOrAdmin
                                      ? AppViewMode.chef
                                      : AppViewMode.user;
                                  ref
                                      .read(clockInCompletedProvider.notifier)
                                      .state = account.isVoter;
                                  ref.read(activeChefProvider.notifier).state =
                                      account;
                                } on ArgumentError catch (e) {
                                  setModalState(() {
                                    busy = false;
                                    modalError = e.message?.toString() ??
                                        'Please check your details.';
                                  });
                                } on StateError catch (e) {
                                  setModalState(() {
                                    busy = false;
                                    modalError = e.message;
                                  });
                                } catch (e) {
                                  setModalState(() {
                                    busy = false;
                                    modalError = 'Error: $e';
                                  });
                                }
                              },
                        child: busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                isSignUp ? 'Create User Account' : 'Log In',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // Top Curved Deep Navy Animated Hero
          LoginFlameHero(
            assetPath: 'assets/images/mascot_flame.png',
            height: (MediaQuery.of(context).size.height * 0.46).clamp(300.0, 400.0),
            mascotSize: 175,
            isLoading: _isSigningIn,
          ),

          // Bottom White Sign-In Area
          Expanded(
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 36, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Welcome back',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _navy,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _isChefLogin
                              ? 'Sign in to plan your meals, manage dishes,\nand track kitchen requests.'
                              : 'Vote on today\'s public poll, request dishes,\nand track when your meal is ready.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _mutedText,
                            fontSize: 14.5,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 22),

                        // Role Switch before login: User vs Chef
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: _subtleBg,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0xFFDCE0EE),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() {
                                    _isChefLogin = false;
                                    _errorMessage = null;
                                  }),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    curve: Curves.easeOutCubic,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: !_isChefLogin
                                          ? _navy
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.how_to_vote_rounded,
                                          size: 17,
                                          color: !_isChefLogin
                                              ? _periwinkle
                                              : _mutedText,
                                        ),
                                        const SizedBox(width: 7),
                                        Text(
                                          'User',
                                          style: TextStyle(
                                            color: !_isChefLogin
                                                ? Colors.white
                                                : _mutedText,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() {
                                    _isChefLogin = true;
                                    _errorMessage = null;
                                  }),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    curve: Curves.easeOutCubic,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _isChefLogin
                                          ? _navy
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.restaurant_rounded,
                                          size: 17,
                                          color: _isChefLogin
                                              ? _periwinkle
                                              : _mutedText,
                                        ),
                                        const SizedBox(width: 7),
                                        Text(
                                          'Chef',
                                          style: TextStyle(
                                            color: _isChefLogin
                                                ? Colors.white
                                                : _mutedText,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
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
                        const SizedBox(height: 18),

                        if (_errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFFCA5A5),
                              ),
                            ),
                            child: Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFFDC2626),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Continue with Google button
                        SmoothTapScale(
                          enabled: !_isSigningIn,
                          child: Material(
                            color: _navy,
                            borderRadius: BorderRadius.circular(20),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: _isSigningIn ? null : _handleGoogleSignIn,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      alignment: Alignment.center,
                                      child: const _GoogleGLogo(size: 22),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Text(
                                        _isChefLogin
                                            ? 'Continue with Google as Chef'
                                            : 'Continue with Google as User',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (_isSigningIn)
                                      const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: _periwinkle,
                                        ),
                                      )
                                    else
                                      const Icon(
                                        Icons.arrow_forward_rounded,
                                        color: _periwinkle,
                                        size: 22,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Secondary User Self Sign-Up / Phone + PIN button
                        SmoothTapScale(
                          child: SizedBox(
                            height: 52,
                            child: OutlinedButton.icon(
                              onPressed:
                                  _isSigningIn ? null : _showPhoneAuthSheet,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _navy,
                                side: const BorderSide(
                                  color: Color(0xFFDCE0EE),
                                  width: 1.4,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              icon: const Icon(
                                Icons.person_add_alt_1_rounded,
                                size: 19,
                                color: _periwinkle,
                              ),
                              label: Text(
                                _isChefLogin
                                    ? 'Chef Phone Login'
                                    : 'User Sign Up / Phone Login',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 18),

                        // Trust badge pill
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: _subtleBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.verified_user_rounded,
                                  color: _periwinkle,
                                  size: 16,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Fast, passwordless sign-in via Google',
                                  style: TextStyle(
                                    color: _navy,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 28),

                        const Text(
                          'By continuing, you agree to our Terms & Privacy Policy',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _mutedText,
                            fontSize: 12.5,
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
    );
  }
}

/// Crisp 4-color Google "G" mark drawn with CustomPainter (no external asset needed).
class _GoogleGLogo extends StatelessWidget {
  final double size;
  const _GoogleGLogo({this.size = 22});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GoogleGPainter(),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.2;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Red top-left arc
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.55, 1.85, false, paint);

    // Yellow bottom-left arc
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.3, 1.43, false, paint);

    // Green bottom-right arc
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.72, 1.58, false, paint);

    // Blue right arc
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.1, 0.85, false, paint);

    // Blue horizontal bar
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.5,
        size.height * 0.41,
        size.width * 0.48,
        stroke * 0.92,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Keeps a Philippine mobile number input normalized to 10 digits (9XX XXX XXXX).
class PhilippinePhoneFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final trimmed = digits.length > 10 ? digits.substring(0, 10) : digits;
    return TextEditingValue(
      text: trimmed,
      selection: TextSelection.collapsed(offset: trimmed.length),
    );
  }
}
