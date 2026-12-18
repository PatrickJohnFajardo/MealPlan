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

  /// If a non-anonymous Google user is already signed in (or just returned
  /// from a mobile web redirect), restore their session.
  Future<void> _checkExistingGoogleUser() async {
    if (kIsWeb) {
      try {
        final redirectResult = await FirebaseAuth.instance.getRedirectResult();
        if (redirectResult.user != null && mounted) {
          await _completeSignIn(redirectResult.user!);
          return;
        }
      } catch (_) {}
    }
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
        try {
          credential =
              await FirebaseAuth.instance.signInWithPopup(googleProvider);
        } on FirebaseAuthException catch (e) {
          // If the browser blocks popups (common on mobile Safari/Chrome),
          // seamlessly fall back to full-page redirect sign-in.
          if (e.code == 'popup-blocked' ||
              e.code == 'operation-not-supported-in-this-environment') {
            await FirebaseAuth.instance.signInWithRedirect(googleProvider);
            return;
          }
          rethrow;
        }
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

    final chef = existing ??
        ChefAccount(
          id: user.uid,
          name: displayName,
          phone: user.phoneNumber ?? '',
          pin: '',
          isAdmin: false,
          isActive: true,
        );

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
    ref.read(clockInCompletedProvider.notifier).state = false;
    ref.read(activeChefProvider.notifier).state = chef;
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
                        const SizedBox(height: 12),
                        const Text(
                          'Sign in to plan your meals, manage dishes,\nand track kitchen requests.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _mutedText,
                            fontSize: 15,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 32),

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
                                    const Expanded(
                                      child: Text(
                                        'Continue with Google',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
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

                        const SizedBox(height: 22),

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
