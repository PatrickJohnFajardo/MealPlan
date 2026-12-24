import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/invite_email_service.dart';
import '../models/chef_account.dart';
import '../providers/notification_provider.dart';
import '../providers/providers.dart';
import '../services/time_in_service.dart';
import '../theme/app_theme.dart';
import '../widgets/smooth_motion.dart';
import '../widgets/vote_button.dart';
import 'calendar_screen.dart';
import 'chef_login_screen.dart';
import 'clock_in_screen.dart';
import 'history_screen.dart';
import 'main_shell.dart';

/// Profile tab: shows the signed-in chef, admin chef management, and the log out action.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static const _navy = Color(0xFF181A33);
  static const _cardNavy = Color(0xFF222546);
  static const _pillNavy = Color(0xFF14162B);
  static const _navyBorder = Color(0xFF4A5399);
  static const _periwinkle = Color(0xFF7C8BFF);
  static const _periwinkleMuted = Color(0xFF8E95B8);
  static const _indigo = Color(0xFF463FD6);
  static const _sectionText = Color(0xFFB4BAE8);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chef = ref.watch(activeChefProvider);
    final notificationsEnabled = ref.watch(notificationsEnabledProvider);
    final isAdmin =
        chef != null && (chef.isAdmin || chef.role == 'admin');
    final isMember = chef != null &&
        !isAdmin &&
        (chef.role == 'voter' || chef.role == 'member');
    final name = chef == null ? 'Chef' : _titleCase(chef.name);
    final initials = name
        .split(' ')
        .where((p) => p.isNotEmpty)
        .map((p) => p[0])
        .take(2)
        .join()
        .toUpperCase();

    final todayShift = ref.watch(calendarShiftsProvider)[
        DateFormat('yyyy-MM-dd').format(DateTime.now())];
    final status = switch (todayShift) {
      CalendarShift.fullTime => 'Full Time · Active',
      CalendarShift.halfDay => 'Half Day · Active',
      _ => 'Active',
    };

    return Scaffold(
      backgroundColor: _navy,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 34).clamp(0.0, double.infinity),
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                  // Top bar: circular back button + centered Profile title
                  Row(
                    children: [
                      SmoothTapScale(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            } else {
                              ref.read(navIndexProvider.notifier).state = 0;
                            }
                          },
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: _navy,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _indigo,
                                width: 1.2,
                              ),
                            ),
                            child: const Icon(
                              Icons.arrow_back_rounded,
                              size: 20,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const Expanded(
                        child: Center(
                          child: Text(
                            'Profile',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 44),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // User profile card
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: _cardNavy,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            color: _periwinkle,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            initials,
                            style: const TextStyle(
                              color: _navy,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                status,
                                style: const TextStyle(
                                  color: _sectionText,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  Text(
                    (isMember || isAdmin) ? 'Alerts' : 'Attendance & Alerts',
                    style: const TextStyle(
                      color: _sectionText,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Combined Attendance & Alerts card
                  Material(
                    color: _cardNavy,
                    borderRadius: BorderRadius.circular(20),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        if (chef != null && !isMember && !isAdmin) ...[
                          _TimeInCard(chefId: chef.id, chefName: name),
                          Divider(
                            color: _navy.withValues(alpha: 0.75),
                            height: 1,
                            thickness: 1,
                          ),
                        ],
                        InkWell(
                          onTap: () {
                            ref
                                .read(notificationsEnabledProvider.notifier)
                                .setEnabled(!notificationsEnabled);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 16,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    border: Border.all(color: _indigo),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    notificationsEnabled
                                        ? Icons.notifications_active_outlined
                                        : Icons.notifications_none_rounded,
                                    color: Colors.white,
                                    size: 21,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Push Notifications',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Alert when a meal plan is locked',
                                        style: TextStyle(
                                          color: _periwinkleMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: notificationsEnabled,
                                  activeThumbColor: Colors.white,
                                  activeTrackColor: _indigo,
                                  inactiveThumbColor: Colors.white,
                                  inactiveTrackColor: _pillNavy,
                                  onChanged: (val) {
                                    ref
                                        .read(notificationsEnabledProvider
                                            .notifier)
                                        .setEnabled(val);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (chef != null && !isMember) ...[
                    const SizedBox(height: 24),
                    const Text(
                      'Activity & History',
                      style: TextStyle(
                        color: _sectionText,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _ActivitySection(chef: chef),
                  ],

                  if (isAdmin) ...[
                    const SizedBox(height: 12),
                    SmoothTapScale(
                      child: Material(
                        color: _cardNavy,
                        borderRadius: BorderRadius.circular(20),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () =>
                              _ManageChefsSheet.openInviteGmailDialog(
                                  context, ref),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 16,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: _indigo.withValues(alpha: 0.25),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.mail_outline_rounded,
                                    color: _periwinkle,
                                    size: 21,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Invite via Gmail',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Invite a Chef or Member by Gmail',
                                        style: TextStyle(
                                          color: _periwinkleMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: _periwinkleMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],

                  const Spacer(),
                  const SizedBox(height: 24),

                  // Bottom Log out button
                  SmoothTapScale(
                    child: Material(
                      color: _navy,
                      borderRadius: BorderRadius.circular(18),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () async {
                          await ref.read(sessionServiceProvider).clearSession();
                          try {
                            await FirebaseAuth.instance.signOut();
                          } catch (_) {}
                          ref.read(clockInCompletedProvider.notifier).state =
                              false;
                          ref.read(activeChefProvider.notifier).state = null;
                          ref.read(navIndexProvider.notifier).state = 0;
                          if (context.mounted) {
                            Navigator.of(context).popUntil((r) => r.isFirst);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: _navyBorder.withValues(alpha: 0.65),
                              width: 1.1,
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.logout_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Log out',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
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
        ),
      ),
          ),
        ),
      ),
    );
  }

  void _openManageChefsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black87,
      builder: (_) => const _ManageChefsSheet(),
    );
  }

  static String _titleCase(String s) {
    if (s.toUpperCase() == 'VIP SCALE' || s.toUpperCase() == 'CHEF 1') {
      return 'VIP Scale';
    }
    if (s.toUpperCase() == 'CHEF 2') return 'Jen';
    return s
        .toLowerCase()
        .split(' ')
        .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }
}

class _ManageChefsSheet extends ConsumerWidget {
  const _ManageChefsSheet();

  bool _canDeactivateChef(
    ChefAccount target,
    ChefAccount? activeChef,
    List<ChefAccount> allChefs,
  ) {
    if (target.id == 'chef_1') return false;
    if (activeChef != null && target.id == activeChef.id) return false;
    if (target.isAdmin) {
      final otherActiveAdmins = allChefs
          .where((c) =>
              c.id != target.id &&
              c.isActive &&
              (c.isAdmin || c.id == 'chef_1'))
          .length;
      if (otherActiveAdmins == 0) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chefsAsync = ref.watch(allChefsStreamProvider);
    final activeChef = ref.watch(activeChefProvider);
    final chefsList = chefsAsync.valueOrNull ?? ChefAccount.defaultChefs;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        border: Border(
          top: BorderSide(color: AppColors.border, width: 1.2),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4.5,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Manage Chefs',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Add new chefs, edit names/PINs, or deactivate accounts',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                    ),
                    onPressed: () =>
                        _ManageChefsSheet.openInviteGmailDialog(context, ref),
                    icon: const Icon(Icons.mail_outline_rounded, size: 17),
                    label: const Text('Invite Gmail'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: chefsList.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = chefsList[index];
                    final isTargetAdmin =
                        item.isAdmin || item.id == 'chef_1';
                    final isCurrentUser =
                        activeChef != null && activeChef.id == item.id;
                    final canToggleActive =
                        _canDeactivateChef(item, activeChef, chefsList);
                    final displayName = ProfileScreen._titleCase(item.name);
                    final phoneDisplay = item.email.isNotEmpty
                        ? '${item.email} · ${item.role == 'voter' ? 'Member' : (isTargetAdmin ? 'Admin' : 'Household Helper')}'
                        : (item.phone.isNotEmpty
                            ? '+63${ChefAccount.normalizePhone(item.phone)}'
                            : 'No phone');

                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: item.isActive
                                  ? AppColors.primary.withValues(alpha: 0.14)
                                  : Colors.white.withValues(alpha: 0.06),
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              isTargetAdmin
                                  ? Icons.shield_rounded
                                  : Icons.person_rounded,
                              size: 20,
                              color: item.isActive
                                  ? AppColors.primary
                                  : AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        displayName,
                                        style: TextStyle(
                                          color: item.isActive
                                              ? AppColors.textPrimary
                                              : AppColors.textMuted,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          decoration: item.isActive
                                              ? null
                                              : TextDecoration.lineThrough,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (isTargetAdmin) ...[
                                      const SizedBox(width: 6),
                                      const AppBadge(
                                        label: 'Admin',
                                        color: AppColors.primary,
                                      ),
                                    ],
                                    if (isCurrentUser) ...[
                                      const SizedBox(width: 6),
                                      const AppBadge(
                                        label: 'You',
                                        color: AppColors.success,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 2,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      phoneDisplay,
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    Text(
                                      item.isActive ? '• Active' : '• Inactive',
                                      style: TextStyle(
                                        color: item.isActive
                                            ? AppColors.success
                                            : AppColors.danger,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Tooltip(
                            message: !canToggleActive
                                ? 'Cannot deactivate admin or current account'
                                : (item.isActive
                                    ? 'Deactivate chef'
                                    : 'Reactivate chef'),
                            child: Switch.adaptive(
                              value: item.isActive,
                              activeTrackColor: AppColors.success,
                              activeThumbColor: Colors.white,
                              onChanged: canToggleActive
                                  ? (val) async {
                                      final updated =
                                          item.copyWith(isActive: val);
                                      await ref
                                          .read(firestoreServiceProvider)
                                          .saveChef(updated);
                                    }
                                  : null,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit chef',
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: AppColors.textSecondary,
                              size: 20,
                            ),
                            onPressed: () => _openChefDialog(
                              context,
                              ref,
                              existingChefs: chefsList,
                              editingChef: item,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              VoteButton(
                label: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                height: 44,
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> openInviteGmailDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final emailCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    String selectedRole = 'chef'; // 'admin' | 'chef' | 'voter'
    String? errorText;
    bool saving = false;

    const cardNavy = Color(0xFF1F2242);
    const indigo = Color(0xFF463FD6);
    const periwinkle = Color(0xFF889BFF);
    const periwinkleMuted = Color(0xFFB4BAE8);
    const borderIndigo = Color(0xFF3A3F73);

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: cardNavy,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: borderIndigo, width: 1),
          ),
          title: const Text(
            'Invite via Gmail',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Assign a role to a Gmail address. When they sign in with Google, they will automatically get this role.',
                  style: TextStyle(color: periwinkleMuted, fontSize: 12.5),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  style: const TextStyle(color: Colors.white),
                  cursorColor: periwinkle,
                  decoration: InputDecoration(
                    labelText: 'Gmail Address',
                    labelStyle: const TextStyle(color: periwinkleMuted),
                    floatingLabelStyle: const TextStyle(color: periwinkle),
                    hintText: 'name@gmail.com',
                    hintStyle:
                        TextStyle(color: periwinkleMuted.withValues(alpha: 0.5)),
                    prefixIcon: const Icon(Icons.mail_outline_rounded,
                        size: 18, color: periwinkle),
                    enabledBorder: const UnderlineInputBorder(
                      borderSide: BorderSide(color: borderIndigo),
                    ),
                    focusedBorder: const UnderlineInputBorder(
                      borderSide: BorderSide(color: periwinkle, width: 1.6),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  style: const TextStyle(color: Colors.white),
                  cursorColor: periwinkle,
                  decoration: InputDecoration(
                    labelText: 'Display Name (optional)',
                    labelStyle: const TextStyle(color: periwinkleMuted),
                    floatingLabelStyle: const TextStyle(color: periwinkle),
                    hintText: 'e.g. Ta Jaq',
                    hintStyle:
                        TextStyle(color: periwinkleMuted.withValues(alpha: 0.5)),
                    prefixIcon: const Icon(Icons.person_outline_rounded,
                        size: 18, color: periwinkle),
                    enabledBorder: const UnderlineInputBorder(
                      borderSide: BorderSide(color: borderIndigo),
                    ),
                    focusedBorder: const UnderlineInputBorder(
                      borderSide: BorderSide(color: periwinkle, width: 1.6),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Role',
                  style: TextStyle(
                    color: periwinkleMuted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  style: ButtonStyle(
                    backgroundColor: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.selected)) {
                        return indigo;
                      }
                      return const Color(0xFF181A33);
                    }),
                    foregroundColor: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.selected)) {
                        return Colors.white;
                      }
                      return periwinkleMuted;
                    }),
                    side: WidgetStateProperty.all(
                      const BorderSide(color: borderIndigo),
                    ),
                  ),
                  segments: const [
                    ButtonSegment(value: 'chef', label: Text('Chef')),
                    ButtonSegment(value: 'voter', label: Text('Member')),
                  ],
                  selected: {selectedRole},
                  onSelectionChanged: (s) =>
                      setDialogState(() => selectedRole = s.first),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorText!,
                    style: const TextStyle(
                      color: Color(0xFFFCA5A5),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: periwinkleMuted),
              onPressed: saving ? null : () => Navigator.of(dialogCtx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: indigo,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: saving
                  ? null
                  : () async {
                      var email = emailCtrl.text.trim().toLowerCase();
                      if (email.startsWith('mailto:')) {
                        email = email.substring('mailto:'.length).trim();
                      }
                      if (email.isEmpty || !email.contains('@')) {
                        setDialogState(
                            () => errorText = 'Enter a valid Gmail address.');
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        errorText = null;
                      });
                      try {
                        final displayName = nameCtrl.text.trim().isNotEmpty
                            ? nameCtrl.text.trim()
                            : email.split('@').first;
                        final account = ChefAccount(
                          id: 'invite_$email',
                          name: displayName,
                          email: email,
                          pin: '',
                          isAdmin: selectedRole == 'admin',
                          role: selectedRole,
                          isActive: true,
                        );
                        await ref
                            .read(firestoreServiceProvider)
                            .saveChef(account);

                        final roleName =
                            selectedRole == 'chef' ? 'Chef' : 'Member';
                        final emailError = await InviteEmailService.sendInvite(
                          email: email,
                          name: displayName,
                          roleName: roleName,
                        );

                        if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                emailError == null
                                    ? 'Invite email sent to $email ($roleName)!'
                                    : 'Saved $email as $roleName, but the email was not sent. $emailError',
                              ),
                              duration: const Duration(seconds: 12),
                              backgroundColor: emailError == null
                                  ? const Color(0xFF10B981)
                                  : AppColors.primary,
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() {
                          saving = false;
                          errorText = 'Could not save invite: $e';
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Send Invite'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openChefDialog(
    BuildContext context,
    WidgetRef ref, {
    required List<ChefAccount> existingChefs,
    ChefAccount? editingChef,
  }) async {
    final isEditing = editingChef != null;
    final activeChef = ref.read(activeChefProvider);
    final nameCtrl = TextEditingController(text: editingChef?.name ?? '');
    final phoneCtrl = TextEditingController(
      text: editingChef != null
          ? ChefAccount.normalizePhone(editingChef.phone)
          : '',
    );
    final pinCtrl = TextEditingController(text: editingChef?.pin ?? '');
    bool isActive = editingChef?.isActive ?? true;
    String? errorText;

    final canToggleActive = isEditing &&
        _canDeactivateChef(editingChef, activeChef, existingChefs);

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Dialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        isEditing ? 'Edit Chef' : 'Add New Chef',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isEditing
                            ? 'Update chef name, 4-digit PIN, or active status'
                            : 'Enter name, 10-digit mobile number, and 4-digit PIN',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Name Field
                      TextField(
                        controller: nameCtrl,
                        decoration: InputDecoration(
                          labelText: 'Chef Name *',
                          hintText: 'e.g. Ma\'am Jen',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Mobile Number Field (+63 prefix + PhilippinePhoneFormatter)
                      TextField(
                        controller: phoneCtrl,
                        enabled: !isEditing,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          PhilippinePhoneFormatter(),
                        ],
                        decoration: InputDecoration(
                          labelText: 'Mobile Number * (10 digits)',
                          prefixText: '+63 ',
                          hintText: '9XX XXX XXXX',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 4-Digit PIN Field
                      TextField(
                        controller: pinCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(4),
                        ],
                        decoration: InputDecoration(
                          labelText: '4-Digit PIN *',
                          hintText: '4 digits',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          isDense: true,
                        ),
                      ),

                      if (isEditing) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Account Active',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Switch.adaptive(
                                value: isActive,
                                activeTrackColor: AppColors.success,
                                activeThumbColor: Colors.white,
                                onChanged: canToggleActive
                                    ? (val) =>
                                        setModalState(() => isActive = val)
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ],

                      if (errorText != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          errorText!,
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],

                      const SizedBox(height: 22),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text('Cancel'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.md),
                              ),
                            ),
                            onPressed: () async {
                              final name = nameCtrl.text.trim();
                              final normalizedPhone =
                                  ChefAccount.normalizePhone(phoneCtrl.text);
                              final pin = pinCtrl.text.trim();

                              if (name.isEmpty) {
                                setModalState(() =>
                                    errorText = 'Please enter the chef\'s name.');
                                return;
                              }
                              if (normalizedPhone.length != 10) {
                                setModalState(() => errorText =
                                    'Please enter a valid 10-digit mobile number.');
                                return;
                              }
                              if (ChefAccount.isDuplicatePhone(
                                normalizedPhone,
                                existingChefs,
                                excludeChefId: editingChef?.id,
                              )) {
                                setModalState(() => errorText =
                                    'A chef account with this mobile number already exists.');
                                return;
                              }
                              if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
                                setModalState(() => errorText =
                                    'PIN must be exactly 4 digits.');
                                return;
                              }

                              final chefToSave = isEditing
                                  ? editingChef.copyWith(
                                      name: name,
                                      phone: normalizedPhone,
                                      pin: pin,
                                      isActive: isActive,
                                    )
                                  : ChefAccount(
                                      id: 'chef_${DateTime.now().millisecondsSinceEpoch}',
                                      name: name,
                                      phone: normalizedPhone,
                                      pin: pin,
                                      password: '',
                                      isAdmin: false,
                                      isActive: true,
                                    );

                              await ref
                                  .read(firestoreServiceProvider)
                                  .saveChef(chefToSave);

                              if (activeChef != null &&
                                  activeChef.id == chefToSave.id) {
                                ref.read(activeChefProvider.notifier).state =
                                    chefToSave;
                              }

                              if (ctx.mounted) {
                                Navigator.of(ctx).pop();
                              }
                            },
                            child: Text(isEditing ? 'Save Changes' : 'Add Chef'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TimeInCard extends StatefulWidget {
  final String chefId;
  final String chefName;

  const _TimeInCard({required this.chefId, required this.chefName});

  @override
  State<_TimeInCard> createState() => _TimeInCardState();
}

class _TimeInCardState extends State<_TimeInCard> {
  String? _todayTimeIn;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    TimeInService.todayTimeInNotifier.addListener(_onNotifierChanged);
    _loadTodayTimeIn();
  }

  @override
  void dispose() {
    TimeInService.todayTimeInNotifier.removeListener(_onNotifierChanged);
    super.dispose();
  }

  void _onNotifierChanged() {
    if (mounted) {
      setState(() => _todayTimeIn = TimeInService.todayTimeInNotifier.value);
    }
  }

  Future<void> _loadTodayTimeIn() async {
    final existing = await TimeInService.getTodayTimeIn(widget.chefId);
    if (mounted) {
      setState(() => _todayTimeIn = existing);
    }
  }

  Future<void> _handleTimeIn() async {
    if (_loading || _todayTimeIn != null) return;
    setState(() => _loading = true);

    final result = await TimeInService.submitTimeIn(
      chefId: widget.chefId,
      chefName: widget.chefName,
    );

    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.success) {
        _todayTimeIn = result.timeInFormatted;
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success ? Colors.green : Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final timedIn = _todayTimeIn != null;
    return SmoothTapScale(
      enabled: !timedIn && !_loading,
      child: InkWell(
        onTap: timedIn || _loading ? null : _handleTimeIn,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFF463FD6)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  timedIn
                      ? Icons.check_circle_outline_rounded
                      : Icons.schedule_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Daily Time In',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      timedIn
                          ? 'Timed in today at $_todayTimeIn'
                          : 'Tap to record your Time In to Google Sheets',
                      style: const TextStyle(
                        color: Color(0xFF8E95B8),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (_loading)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFF7C8BFF),
                  ),
                )
              else if (!timedIn)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF463FD6),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Time In',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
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

/// "Meal & Shift History" row plus this month's two stat tiles.
class _ActivitySection extends ConsumerWidget {
  final ChefAccount chef;

  const _ActivitySection({required this.chef});

  /// Dates (yyyy-MM-dd) this chef has timed in on this device.
  Future<List<String>> _timeInDates() async {
    final prefs = await SharedPreferences.getInstance();
    final prefix = 'time_in_${chef.id}_';
    return prefs
        .getKeys()
        .where((k) => k.startsWith(prefix))
        .map((k) => k.substring(prefix.length))
        .toList();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = (ref.watch(mealPlanHistoryProvider).valueOrNull ?? const [])
        .where((p) => p.chefName.toLowerCase() == chef.name.toLowerCase())
        .toList();
    final month = DateFormat('yyyy-MM').format(DateTime.now());

    return ValueListenableBuilder<String?>(
      // Rebuild after a new time-in.
      valueListenable: TimeInService.todayTimeInNotifier,
      builder: (context, _, __) => FutureBuilder<List<String>>(
        future: _timeInDates(),
        builder: (context, snapshot) {
          final dates = snapshot.data ?? const <String>[];
          final mealsThisMonth =
              plans.where((p) => p.date.startsWith(month)).length;
          final daysThisMonth =
              dates.where((d) => d.startsWith(month)).length;

          return Column(
            children: [
              Material(
                color: ProfileScreen._cardNavy,
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const HistoryScreen(),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 14),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            border: Border.all(color: ProfileScreen._indigo),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.history_rounded,
                              color: Colors.white, size: 21),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Meal & Shift History',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Past cooked meals & attendance logs',
                                style: TextStyle(
                                  color: ProfileScreen._periwinkleMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: ProfileScreen._pillNavy,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${plans.length + dates.length} logs',
                            style: const TextStyle(
                              color: ProfileScreen._sectionText,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded,
                            color: Colors.white),
                      ],
                    ),
                  ),
                ),
              ),
              if (!(chef.isAdmin || chef.role == 'admin')) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    _statTile('$mealsThisMonth', 'Meals cooked this month'),
                    const SizedBox(width: 10),
                    _statTile('$daysThisMonth', 'Days clocked in'),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _statTile(String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: ProfileScreen._cardNavy,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: ProfileScreen._periwinkleMuted,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
