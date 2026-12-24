import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'firebase_options.dart';
import 'providers/providers.dart';
import 'screens/chef_login_screen.dart';
import 'screens/clock_in_screen.dart';
import 'screens/main_shell.dart';
import 'services/update_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Authenticate anonymously immediately so all Firestore operations succeed
  try {
    if (FirebaseAuth.instance.currentUser == null) {
      await FirebaseAuth.instance.signInAnonymously();
    }
  } catch (_) {}

  // Force portrait orientation for a focused mobile experience.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  // Set system UI to match the dark theme.
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: AppColors.background,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  runApp(const ProviderScope(child: MealPlannerApp()));
}

class MealPlannerApp extends StatelessWidget {
  const MealPlannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CHOMP',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const ChefAppRoot(),
    );
  }
}

class ChefAppRoot extends ConsumerStatefulWidget {
  const ChefAppRoot({super.key});

  @override
  ConsumerState<ChefAppRoot> createState() => _ChefAppRootState();
}

class _ChefAppRootState extends ConsumerState<ChefAppRoot> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        UpdateService.checkForUpdate(context);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Also trigger authProvider to ensure Riverpod auth state is synced
    ref.watch(authProvider);

    final activeChef = ref.watch(activeChefProvider);
    if (activeChef == null) {
      return const ChefLoginScreen();
    }
    final viewMode = ref.watch(effectiveViewModeProvider);
    if (viewMode == AppViewMode.user ||
        activeChef.isAdmin ||
        activeChef.role == 'admin') {
      return const MainShell();
    }
    final clockInDone = ref.watch(clockInCompletedProvider);
    if (!clockInDone) {
      return const ClockInScreen();
    }
    return const MainShell();
  }
}
