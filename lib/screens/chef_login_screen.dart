import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/chef_account.dart';
import '../providers/notification_provider.dart';
import '../providers/providers.dart';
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
  static const _indigo = Color(0xFF463FD6);
  static const _mutedText = Color(0xFFB4BAE8);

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
      final UserCredential credential;
      if (kIsWeb) {
        final googleProvider = GoogleAuthProvider()
          ..setCustomParameters({'prompt': 'select_account'});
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
        // Android's own account picker. The browser-based flow can fail with
        // "missing initial state" on the way back to the app.
        final googleSignIn = GoogleSignIn();
        // Forget the last choice so the picker is shown every time.
        await googleSignIn.signOut();
        final account = await googleSignIn.signIn();
        if (account == null) {
          if (mounted) setState(() => _isSigningIn = false);
          return;
        }
        final auth = await account.authentication;
        credential = await FirebaseAuth.instance.signInWithCredential(
          GoogleAuthProvider.credential(
            idToken: auth.idToken,
            accessToken: auth.accessToken,
          ),
        );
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

  static const _vipAdminEmails = <String>{
    'jherichorapizc.vipscaleph@gmail.com',
    'iru.xfnite@gmail.com',
  };

  static const _householdHelperEmails = <String>{
    'lia.xfnite@gmail.com',
  };

  static const _memberEmails = <String>{
    'vipscaleblueprint@gmail.com',
  };

  Future<void> _completeSignIn(User user) async {
    final displayName = (user.displayName?.trim().isNotEmpty == true)
        ? user.displayName!.trim()
        : (user.email?.split('@').first ?? 'Chef');
    final emailLower = (user.email ?? '').trim().toLowerCase();
    final isVipEmail = _vipAdminEmails.contains(emailLower);
    final isHelperEmail = _householdHelperEmails.contains(emailLower);
    final isMemberEmail = _memberEmails.contains(emailLower);

    final firestore = ref.read(firestoreServiceProvider);
    ChefAccount? existing = await firestore.getChefById(user.uid);
    final invited = await firestore.getChefByEmail(emailLower);

    final defaultRole = isVipEmail
        ? 'admin'
        : isHelperEmail
            ? 'chef'
            : isMemberEmail
                ? 'voter'
                : (invited?.role ?? 'voter');
    final defaultIsAdmin =
        isVipEmail || (!isHelperEmail && !isMemberEmail && (invited?.isAdmin ?? false));

    final baseChef = existing ??
        ChefAccount(
          id: user.uid,
          name: (invited != null && invited.name.trim().isNotEmpty)
              ? invited.name.trim()
              : displayName,
          email: emailLower,
          phone: user.phoneNumber ?? '',
          pin: '',
          isAdmin: defaultIsAdmin,
          role: defaultRole,
          isActive: invited?.isActive ?? true,
          firebaseUid: user.uid,
        );

    final ChefAccount chef;
    if (isVipEmail) {
      chef = baseChef.copyWith(isAdmin: true, role: 'admin', email: emailLower);
    } else if (isHelperEmail) {
      chef = baseChef.copyWith(isAdmin: false, role: 'chef', email: emailLower);
    } else if (isMemberEmail) {
      chef = baseChef.copyWith(isAdmin: false, role: 'voter', email: emailLower);
    } else if (invited != null) {
      chef = baseChef.copyWith(
        isAdmin: invited.isAdmin,
        role: invited.role,
        email: emailLower,
      );
    } else {
      chef = baseChef.copyWith(email: emailLower);
    }

    // Persist new accounts or role updates to Firestore so RBAC rules apply
    final roleChanged = existing == null ||
        existing.role != chef.role ||
        existing.isAdmin != chef.isAdmin;
    if (roleChanged) {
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
    ref.read(clockInCompletedProvider.notifier).state = false;
    ref.read(activeChefProvider.notifier).state = chef;
  }

  @override
  Widget build(BuildContext context) {
    final heroHeight =
        (MediaQuery.sizeOf(context).height * 0.53).clamp(300.0, 500.0);

    return Scaffold(
      backgroundColor: _navy,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints:
                      BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        children: [
                          _LoginHero(
                            width: constraints.maxWidth,
                            height: heroHeight,
                          ),
                          _buildSignIn(),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(24, 32, 24, 24),
                        child: Text(
                          'By continuing, you agree to our Terms & Privacy Policy.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: _mutedText, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSignIn() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Welcome Back!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Sign in to plan meals, manage dishes,\nmoderate live polls, and track requests.',
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyle(
              color: _mutedText,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 52),
          if (_errorMessage != null) ...[
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFFFCA5A5),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
          ],
          SmoothTapScale(
            enabled: !_isSigningIn,
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _isSigningIn ? null : _handleGoogleSignIn,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const _GoogleGLogo(size: 22),
                      const SizedBox(width: 18),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Continue with Google',
                              style: TextStyle(
                                color: _navy,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Household',
                              style: TextStyle(
                                color: Color(0xFF5B5F7D),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_isSigningIn)
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: _indigo,
                          ),
                        )
                      else
                        const Icon(
                          Icons.arrow_forward_rounded,
                          color: _navy,
                          size: 22,
                        ),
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
}

/// Floating flame mascot with its sticker outline, embers and kitchen icons.
class _LoginHero extends StatefulWidget {
  final double width;
  final double height;

  const _LoginHero({required this.width, required this.height});

  @override
  State<_LoginHero> createState() => _LoginHeroState();
}

class _LoginHeroState extends State<_LoginHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3400),
  )..repeat();

  // Positions are fractions of the hero area.
  static const _icons = [
    (x: 0.19, y: 0.27, icon: Icons.soup_kitchen_outlined, phase: 0.0),
    (x: 0.82, y: 0.32, icon: Icons.restaurant_rounded, phase: 0.28),
    (x: 0.17, y: 0.57, icon: Icons.lunch_dining_outlined, phase: 0.55),
    (x: 0.83, y: 0.57, icon: Icons.ramen_dining_outlined, phase: 0.82),
  ];
  static const _embers = [
    (x: 0.39, y: 0.195, size: 14.0, flame: true, opacity: 1.0, phase: 0.0),
    (x: 0.78, y: 0.25, size: 12.0, flame: true, opacity: 0.55, phase: 0.22),
    (x: 0.33, y: 0.355, size: 8.0, flame: true, opacity: 0.55, phase: 0.45),
    (x: 0.62, y: 0.335, size: 5.0, flame: false, opacity: 1.0, phase: 0.65),
    (x: 0.21, y: 0.41, size: 5.0, flame: false, opacity: 1.0, phase: 0.80),
    (x: 0.82, y: 0.42, size: 8.0, flame: true, opacity: 0.55, phase: 0.35),
  ];

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  Widget _at(double x, double y, double size, Widget child) {
    return Positioned(
      left: widget.width * x - size / 2,
      top: widget.height * y - size / 2,
      child: child,
    );
  }

  Widget _mascot(double size) {
    Widget image([Color? tint]) => Image.asset(
          'assets/images/mascot_flame.png',
          width: size,
          height: size,
          color: tint,
          filterQuality: FilterQuality.high,
        );

    // RepaintBoundary caches the multi-layer sticker outline into a single GPU
    // texture so every animation frame is a silky-smooth 60fps transform.
    return RepaintBoundary(
      child: Transform.rotate(
        angle: 0.3,
        child: Stack(
          children: [
            for (var i = 0; i < 16; i++)
              Transform.translate(
                offset: Offset.fromDirection(i * math.pi / 8, size * 0.028),
                child: image(Colors.white),
              ),
            image(),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mascotSize = math.min(widget.width * 0.74, widget.height * 0.66);
    final cachedMascot = _mascot(mascotSize);

    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: AnimatedBuilder(
        animation: _float,
        builder: (context, child) {
          final t = _float.value * 2 * math.pi;
          final wave = math.sin(t);
          final bobY = wave * -7.0;
          final scaleX = 1.0 - (wave * 0.014);
          final scaleY = 1.0 + (wave * 0.020);

          return Stack(
            clipBehavior: Clip.none,
            children: [
              for (final e in _embers)
                _at(
                  e.x,
                  e.y,
                  e.size,
                  Transform.translate(
                    offset: Offset(
                      math.cos(t + e.phase * 2 * math.pi) * 2.0,
                      math.sin(t + e.phase * 2 * math.pi) * -5.0,
                    ),
                    child: Opacity(
                      opacity: (e.opacity *
                              (0.65 + 0.35 * math.sin(t + e.phase * 2 * math.pi)))
                          .clamp(0.15, 1.0),
                      child: e.flame
                          ? Icon(Icons.local_fire_department_rounded,
                              color: Colors.white, size: e.size)
                          : Icon(Icons.circle,
                              color: Colors.white, size: e.size),
                    ),
                  ),
                ),
              for (final i in _icons)
                _at(
                  i.x,
                  i.y,
                  22,
                  Transform.translate(
                    offset: Offset(
                      0,
                      math.sin(t + i.phase * 2 * math.pi) * -4.0,
                    ),
                    child: Icon(i.icon,
                        color: const Color(0xFFB4BAE8), size: 22),
                  ),
                ),
              _at(
                0.5,
                0.60,
                mascotSize,
                Transform.translate(
                  offset: Offset(0, bobY),
                  child: Transform.scale(
                    alignment: Alignment.bottomCenter,
                    scaleX: scaleX,
                    scaleY: scaleY,
                    child: child,
                  ),
                ),
              ),
            ],
          );
        },
        child: cachedMascot,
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
